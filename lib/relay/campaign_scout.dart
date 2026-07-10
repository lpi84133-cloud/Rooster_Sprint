import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';

import '../env/rooster_core.dart';
import '../env/sealed_bytes.dart';
import 'masked_client.dart';

// ============================================================
// CAMPAIGN SCOUT — AppsFlyer install attribution + deep links
// ============================================================
// Collects the install conversion payload, deep-link click event and
// app-open attribution, then folds them into the config gate body.
//
// Organic false-positive guard: AppsFlyer occasionally reports
// af_status == "Organic" on the first conversion callback for a genuinely
// paid install.  When that happens we wait `organicRecheckDelay` seconds
// and re-query the GCD endpoint for the real attribution.
//
// When no AppsFlyer dev key is configured yet the scout short-circuits —
// the install-data future completes immediately with an empty map so the
// gate does not stall the loading screen for 30s waiting.
// ============================================================

class CampaignScout {
  AppsflyerSdk? _sdk;

  Map<String, dynamic>? _installData;
  Map<String, dynamic>? _deepLinkData;
  Map<String, dynamic>? _appOpenData;

  final Completer<Map<String, dynamic>> _installReady =
      Completer<Map<String, dynamic>>();
  final Completer<void> _deepLinkReady = Completer<void>();

  bool _ignited = false;

  /// Initializes the SDK and wires callbacks.  Safe to call more than once.
  Future<void> ignite() async {
    if (_ignited) return;
    _ignited = true;

    final String devKey = RoosterCore.attributionKey;
    if (devKey.isEmpty) {
      _completeInstall(<String, dynamic>{});
      _completeDeepLink();
      return;
    }

    final AppsFlyerOptions options = AppsFlyerOptions(
      afDevKey: devKey,
      appId: RoosterCore.storeNumericId,
      showDebug: kDebugMode,
      timeToWaitForATTUserAuthorization: 10,
    );

    final AppsflyerSdk sdk = AppsflyerSdk(options);
    _sdk = sdk;

    sdk.onInstallConversionData((dynamic res) async {
      final Map<String, dynamic> payload = _unwrap(res);
      final String? status = payload['af_status']?.toString();
      if (status == 'Organic') {
        await Future<void>.delayed(
          Duration(seconds: RoosterCore.organicRecheckDelay),
        );
        final Map<String, dynamic>? recheck = await _gcdRecheck();
        _installData = recheck ?? payload;
      } else {
        _installData = payload;
      }
      _completeInstall(_installData ?? <String, dynamic>{});
    });

    sdk.onAppOpenAttribution((dynamic res) {
      _appOpenData = _unwrap(res);
    });

    sdk.onDeepLinking((DeepLinkResult result) {
      final Map<String, dynamic>? click = result.deepLink?.clickEvent;
      if (click != null) {
        _deepLinkData = Map<String, dynamic>.from(click);
      }
      _completeDeepLink();
    });

    try {
      await sdk.initSdk(
        registerConversionDataCallback: true,
        registerOnAppOpenAttributionCallback: true,
        registerOnDeepLinkingCallback: true,
      );
    } catch (_) {
      _completeInstall(<String, dynamic>{});
      _completeDeepLink();
    }
  }

  /// Waits up to [seconds] for the install conversion payload.
  Future<Map<String, dynamic>> awaitInstallData({int seconds = 30}) {
    return _installReady.future.timeout(
      Duration(seconds: seconds),
      onTimeout: () => <String, dynamic>{},
    );
  }

  /// Waits up to 5s for the deep-link callback (returns even if none arrives).
  Future<void> awaitDeepLink() {
    return _deepLinkReady.future
        .timeout(const Duration(seconds: 5), onTimeout: () {});
  }

  Future<String?> uid() async {
    if (_sdk == null) return null;
    try {
      return await _sdk!.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  /// Builds the merged gate request body.
  ///
  /// Contract (see `.cursor/rules/android_gray_guide.md` §"Config Request
  /// Contract" §3 + §5):
  ///
  ///   • `af_id`         — send only when AppsFlyer returned a real UID.
  ///                       Never send `""` or `null` — the backend keys
  ///                       install records on it and an empty string
  ///                       causes the classic
  ///                       `400 Application install not found`.
  ///   • `push_token`    — send only when FCM produced a real token.
  ///   • `firebase_project_id` — send **only in the same body as
  ///                       `push_token`**.  Sending it without a token
  ///                       is what triggers the 400 above (unpaired key).
  ///
  /// Any other omitted key is the SDK's business — we forward whatever
  /// `onInstallConversionData` / deep-link click event / app-open
  /// attribution delivered, verbatim, via `body.addAll(...)`.  This is
  /// where `af_sub1..N` / `deep_link_sub*` / `sub_id_*` land, so a blank
  /// `sub_id_7 =` in the backend log means AppsFlyer did not receive
  /// that parameter from the OneLink — set it on the AppsFlyer dashboard
  /// side, not here.
  Future<Map<String, dynamic>> assembleGateBody({
    required String locale,
    String? pushToken,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{};

    if (_installData != null) body.addAll(_installData!);
    _deepLinkData
        ?.forEach((String k, dynamic v) => body.putIfAbsent(k, () => v));
    _appOpenData
        ?.forEach((String k, dynamic v) => body.putIfAbsent(k, () => v));

    final String? afId = await uid();
    if (afId != null && afId.isNotEmpty) {
      body['af_id'] = afId;
    }
    body['bundle_id'] = RoosterCore.packageId;
    body['os'] = Platform.isAndroid ? 'Android' : 'iOS';
    body['store_id'] = RoosterCore.marketId;
    body['locale'] = locale;

    if (pushToken != null && pushToken.isNotEmpty) {
      body['push_token'] = pushToken;
      final String project = RoosterCore.messagingProject;
      if (project.isNotEmpty) {
        body['firebase_project_id'] = project;
      }
    }

    if (kDebugMode) {
      debugPrint('[CampaignScout] gate body: ${jsonEncode(body)}');
    }
    return body;
  }

  Future<Map<String, dynamic>?> _gcdRecheck() async {
    try {
      final String? deviceId = await uid();
      if (deviceId == null) return null;
      final String appId = Platform.isIOS
          ? RoosterCore.storeNumericId
          : RoosterCore.packageId;
      final String url = unlockGcdUrl(appId, deviceId);
      if (url.isEmpty) return null;

      final dynamic response = await roosterNet.get(
        Uri.parse(url),
        headers: <String, String>{
          'authorization': 'Bearer ${RoosterCore.attributionKey}',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  void _completeInstall(Map<String, dynamic> data) {
    if (!_installReady.isCompleted) _installReady.complete(data);
  }

  void _completeDeepLink() {
    if (!_deepLinkReady.isCompleted) _deepLinkReady.complete();
  }

  static Map<String, dynamic> _unwrap(dynamic res) {
    if (res is! Map) return <String, dynamic>{};
    final dynamic inner = res['payload'] ?? res['data'] ?? res;
    if (inner is Map) {
      return inner.map(
        (dynamic k, dynamic v) => MapEntry<String, dynamic>(k.toString(), v),
      );
    }
    return <String, dynamic>{};
  }
}
