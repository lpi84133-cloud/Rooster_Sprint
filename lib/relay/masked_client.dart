import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;

import '../env/rooster_core.dart';
import '../env/sealed_bytes.dart';

// ============================================================
// MASKED CLIENT — http client wearing a real device user-agent
// ============================================================
// Every outbound request (gate POST, GCD retry, push image download) and
// the WebView all share one user-agent string that mimics the device's
// Chrome / Safari.  The default Dart UA would be an obvious static tell.
//
// The Chrome & WebKit version fragments are decoded from sealed_bytes.
// ============================================================

class MaskedClient extends http.BaseClient {
  final http.Client _delegate = http.Client();
  String _ua = 'Mozilla/5.0';

  String get userAgent => _ua;

  /// Reads device metadata and assembles the UA once.  Call from main()
  /// before constructing any bridge that talks HTTP.
  ///
  /// Two project-specific tokens are appended to the tail — `appid/…` and
  /// `appname/…` — so the partner backend can attribute the traffic without
  /// digging through the payload body.  Their format matches the tokens the
  /// partner site expects (see gray_part_pitfalls.md §"Custom UA tail").
  Future<void> prime() async {
    final String chrome = _fallback(unlockChromeVersion(), '149.0.7812.87');
    final String webkit = _fallback(unlockWebkitVersion(), '537.36');
    final String tail = 'appid/${RoosterCore.packageId} '
        'appname/${_slug(RoosterCore.displayName)}';

    try {
      final DeviceInfoPlugin plugin = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final AndroidDeviceInfo a = await plugin.androidInfo;
        final String tag = a.display.isNotEmpty ? a.display : a.id;
        _ua = 'Mozilla/5.0 (Linux; Android ${a.version.release}; '
            '${a.brand} ${a.model} Build/$tag) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Chrome/$chrome Mobile Safari/$webkit '
            '$tail';
      } else if (Platform.isIOS) {
        final IosDeviceInfo i = await plugin.iosInfo;
        final String os = i.systemVersion.replaceAll('.', '_');
        _ua = 'Mozilla/5.0 (iPhone; CPU iPhone OS $os like Mac OS X) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Version/${i.systemVersion} Mobile/15E148 Safari/$webkit '
            '$tail';
      }
    } catch (_) {
      _ua = 'Mozilla/5.0 (Linux; Android 13; Pixel 7 Build/TQ3A) '
          'AppleWebKit/$webkit (KHTML, like Gecko) '
          'Chrome/$chrome Mobile Safari/$webkit '
          '$tail';
    }
  }

  /// Strips whitespace from the display name so `appname/…` stays a single
  /// UA token (partners parse it with a space delimiter).
  static String _slug(String value) => value.replaceAll(RegExp(r'\s+'), '');

  static String _fallback(String value, String fallback) =>
      value.isNotEmpty ? value : fallback;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent('User-Agent', () => _ua);
    return _delegate.send(request);
  }

  @override
  void close() => _delegate.close();
}

/// Shared HTTP client used by every relay in the app.
final MaskedClient roosterNet = MaskedClient();
