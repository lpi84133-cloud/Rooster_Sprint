import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../relay/alarm_relay.dart';
import '../relay/masked_client.dart';
import '../relay/pulse_sensor.dart';
import '../relay/spur_store.dart';
import 'no_signal_view.dart';

// ============================================================
// CONTENT CURTAIN — immersive full-screen WebView (gray content)
// ============================================================
// Hosts the content link with: forged device UA, both orientations,
// immersive system UI, external-scheme hand-off, redirect-loop recovery,
// live connectivity guard, warm push link loading, native file uploads,
// third-party cookies, media autoplay and safe-area / keyboard JS fixes.
//
// The MethodChannel id `roost/pick` is intentionally project-unique; the
// Android side lives in MainActivity.kt.
// ============================================================

class ContentCurtain extends StatefulWidget {
  const ContentCurtain({
    super.key,
    required this.link,
    required this.store,
    required this.alarmRelay,
    required this.pulseSensor,
  });

  final String link;
  final SpurStore store;
  final AlarmRelay alarmRelay;
  final PulseSensor pulseSensor;

  @override
  State<ContentCurtain> createState() => _ContentCurtainState();
}

class _ContentCurtainState extends State<ContentCurtain>
    with WidgetsBindingObserver {
  late final WebViewController _web;
  bool _spinner = true;
  bool _offlineShown = false;
  String? _lastMainFrame;
  int _redirectRetries = 0;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  static const MethodChannel _pickChannel = MethodChannel('roost/pick');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _enterImmersive();
    _buildController();

    widget.alarmRelay.onLink = (String link) {
      if (mounted) _web.loadRequest(Uri.parse(link));
    };

    _connSub = widget.pulseSensor.changes.listen(
      (List<ConnectivityResult> r) {
        if (r.isNotEmpty &&
            r.every((ConnectivityResult e) => e == ConnectivityResult.none)) {
          // Show the offline screen immediately on a drop — do not wait for
          // a DNS probe (it can hang forever while offline).
          _openOffline();
        }
      },
    );
  }

  void _enterImmersive() {
    // Immersive sticky hides both bars in both orientations.  Keyboard is
    // handled purely by the JS scrollIntoView fix; the window itself does
    // not need to resize.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _enterImmersive();
  }

  void _buildController() {
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(roosterNet.userAgent)
      ..setBackgroundColor(Colors.black)
      ..enableZoom(false)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          if (mounted) setState(() => _spinner = true);
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _spinner = false);
          _redirectRetries = 0;
          _killSafeArea();
          _fixKeyboardScroll();
        },
        onWebResourceError: (WebResourceError err) {
          if (err.isForMainFrame != true) return;
          final String d = err.description.toLowerCase();
          final bool loop = d.contains('too_many_redirects') ||
              d.contains('too many redirects') ||
              err.errorCode == -1007 ||
              err.errorCode == -9;
          if (loop && _lastMainFrame != null && _redirectRetries < 3) {
            _redirectRetries++;
            _web.loadRequest(Uri.parse(_lastMainFrame!));
            return;
          }
          _guardOffline();
        },
        onNavigationRequest: (NavigationRequest req) {
          final Uri? uri = Uri.tryParse(req.url);
          if (uri == null) return NavigationDecision.prevent;
          const Set<String> inApp = <String>{
            'http',
            'https',
            'about',
            'data',
            'blob',
          };
          if (inApp.contains(uri.scheme)) {
            if (req.isMainFrame) _lastMainFrame = req.url;
            return NavigationDecision.navigate;
          }
          _openExternally(uri);
          return NavigationDecision.prevent;
        },
      ));

    _tuneAndroid();
    _web.loadRequest(Uri.parse(widget.link));
  }

  void _tuneAndroid() {
    if (!Platform.isAndroid) return;
    if (_web.platform is! AndroidWebViewController) return;
    final AndroidWebViewController a =
        _web.platform as AndroidWebViewController;

    // Inline autoplay video (no full-screen takeover, no tap-to-start).
    a.setMediaPlaybackRequiresUserGesture(false);

    // Grant Widevine / MIDI-sysex / camera / mic prompts silently — partner
    // sites request them only when a user opts into a form field.
    a.setOnPlatformPermissionRequest(
      (PlatformWebViewPermissionRequest req) => req.grant(),
    );

    // Wire <input type="file"> to the native chooser exposed by
    // MainActivity.kt over the `roost/pick` MethodChannel.  We do NOT
    // depend on file_picker (Kotlin-only 10.x collides with Flutter KGP).
    a.setOnShowFileSelector(_pickFiles);

    // Third-party cookies for OAuth / payment redirects back to partner.
    final AndroidWebViewCookieManager cookies = AndroidWebViewCookieManager(
      AndroidWebViewCookieManagerCreationParams
          .fromPlatformWebViewCookieManagerCreationParams(
        const PlatformWebViewCookieManagerCreationParams(),
      ),
    );
    cookies.setAcceptThirdPartyCookies(a, true);
  }

  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    if (kDebugMode) {
      debugPrint('[ContentCurtain] file selector requested: '
          'mode=${params.mode} accept=${params.acceptTypes}');
    }
    try {
      final List<Object?>? picked = await _pickChannel
          .invokeMethod<List<Object?>>('pick', <String, Object>{
        'multiple': params.mode == FileSelectorMode.openMultiple,
        'mimeTypes': params.acceptTypes
            .where((String t) => t.trim().isNotEmpty)
            .toList(),
      });
      if (picked == null) {
        if (kDebugMode) debugPrint('[ContentCurtain] picker returned null');
        return const <String>[];
      }
      final List<String> uris = picked.whereType<String>().toList();
      if (kDebugMode) debugPrint('[ContentCurtain] picker → $uris');
      return uris;
    } catch (e, st) {
      if (kDebugMode) debugPrint('[ContentCurtain] pick failed: $e\n$st');
      return const <String>[];
    }
  }

  Future<void> _openExternally(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _guardOffline() async {
    if (_offlineShown) return;
    final bool online = await widget.pulseSensor.isReachable();
    if (online) return;
    _openOffline();
  }

  void _openOffline() {
    if (_offlineShown || !mounted) return;
    _offlineShown = true;
    final String current = _lastMainFrame ?? widget.link;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => NoSignalView(
          onRetryBuild: (_) => ContentCurtain(
            link: current,
            store: widget.store,
            alarmRelay: widget.alarmRelay,
            pulseSensor: widget.pulseSensor,
          ),
        ),
      ),
    );
  }

  void _fixKeyboardScroll() {
    _web.runJavaScript(r'''
(function(){
  if (window.__rsKbFix) return; window.__rsKbFix = true;
  function isField(el){return el&&(el.tagName==='INPUT'||el.tagName==='TEXTAREA'||el.isContentEditable);}
  function bring(){
    var el=document.activeElement; if(!isField(el))return;
    var vp=window.visualViewport;
    if(vp){
      var r=el.getBoundingClientRect(); var bottom=vp.offsetTop+vp.height;
      if(r.bottom>bottom-20||r.top<vp.offsetTop){el.scrollIntoView({behavior:'auto',block:'nearest'});}
    } else { el.scrollIntoView({behavior:'auto',block:'nearest'}); }
  }
  document.addEventListener('focusin',function(e){ if(isField(e.target)) setTimeout(bring,350); });
  if(window.visualViewport){
    var prev=window.visualViewport.height;
    window.visualViewport.addEventListener('resize',function(){
      var h=window.visualViewport.height; if(h<prev) setTimeout(bring,120); prev=h;
    });
  }
})();
''');
  }

  void _killSafeArea() {
    // ── SAFE-AREA PATCH ────────────────────────────────────────────
    // Scope is intentionally narrow.  Two things happen:
    //   1. Zero the CSS variables that sites use as `env(safe-area-inset-*)`
    //      → prevents blank strips above/beside the content.
    //   2. Zero padding-TOP ONLY on well-known wrapper headers
    //      (.app-header, .gameview-mobile-header, .header, .top-bar)
    //      so their notch-safe pad disappears.
    //
    // ⚠️ We NEVER touch:
    //     • padding-left / padding-right on ANY element — that eats the
    //       site's own gutter and slams columns to the edge.
    //     • margin-* on html / body / #app / #root / #__nuxt / #__layout —
    //       destroys layout on sites that use body padding for spacing.
    // ─────────────────────────────────────────────────────────────
    _web.runJavaScript(r'''
(function(){
  if(window.__rsSa) return; window.__rsSa=true;
  var ID='__rs_sa';
  var CSS=':root{'
    +'--safe-area-inset-top:0px!important;'
    +'--safe-area-inset-right:0px!important;'
    +'--safe-area-inset-bottom:0px!important;'
    +'--safe-area-inset-left:0px!important;'
    +'--sat:0px!important;--sar:0px!important;--sab:0px!important;--sal:0px!important;'
    +'}'
    +'.app-header,.gameview-mobile-header,.header,.top-bar,'
    +'header[role="banner"],.site-header{padding-top:0!important;margin-top:0!important;}';
  function kbOpen(){ if(!window.visualViewport)return false; return window.visualViewport.height<window.innerHeight*0.75; }
  function apply(){
    if(kbOpen())return;
    var head=document.head||document.documentElement; if(!head)return;
    var m=document.querySelector('meta[name="viewport"]');
    if(m && !/viewport-fit\s*=\s*contain/i.test(m.getAttribute('content')||'')){
      var c=(m.getAttribute('content')||'').replace(/,?\s*viewport-fit\s*=\s*\w+/ig,'').trim();
      m.setAttribute('content', c+(c?', ':'')+'viewport-fit=contain');
    }
    var s=document.getElementById(ID);
    if(!s){ s=document.createElement('style'); s.id=ID; head.appendChild(s); }
    if(s.textContent!==CSS) s.textContent=CSS;
  }
  apply();
  ['pushState','replaceState'].forEach(function(fn){
    var o=history[fn]; history[fn]=function(){var r=o.apply(this,arguments); setTimeout(apply,80); setTimeout(apply,400); return r;};
  });
  window.addEventListener('popstate',function(){setTimeout(apply,80);});
  setInterval(apply,2500);
})();
''');
  }

  Future<void> _back() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connSub?.cancel();
    widget.alarmRelay.onLink = null;
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final bool landscape = mq.orientation == Orientation.landscape;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) async {
        if (!didPop) await _back();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Camera-cutout safe zone in BOTH orientations (top in portrait,
            // sides in landscape).  System bars are hidden so only the
            // display-cutout inset remains.  No bottom inset — keyboard is
            // handled by the JS scroll fix.
            SafeArea(
              bottom: false,
              child: WebViewWidget(controller: _web),
            ),
            if (_spinner && !landscape)
              const ColoredBox(
                color: Color(0x80000000),
                child: Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Color(0xFFF9C24B),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
