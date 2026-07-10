import 'sealed_bytes.dart';

// ============================================================
// ROOSTER CORE — read-only facade over the project's environment
// ============================================================
// One typed accessor per configuration knob; every consumer imports this
// file rather than reaching into `sealed_bytes.dart` directly.  Swapping
// the transport (XOR ring today, KTX-signed blob tomorrow) becomes a
// single-file change.
// ============================================================

class RoosterCore {
  RoosterCore._();

  // ── Public store identity ──
  /// Human-readable app name.  Must match `android:label` in the manifest
  /// AND the Play Console listing exactly.
  static const String displayName = 'Rooster Sprint';

  /// Android application id / iOS bundle id — must match `applicationId`
  /// in android/app/build.gradle.kts and the Firebase `package_name`.
  static const String packageId = 'com.roostsprint.roostersprint';

  /// Store URL slug used by AppsFlyer.  For Android it equals [packageId].
  static const String marketId = packageId;

  /// iOS numeric store id — kept as a stub because iOS is not shipped
  /// (Play-only build).  AppsFlyer accepts an empty value here.
  static const String storeNumericId = '';

  // ── Sealed secrets (decoded lazily by the callers) ──
  static String get gateEndpoint => unlockConfigEndpoint();
  static String get attributionKey => unlockAttributionKey();
  static String get messagingProject => unlockMessagingProject();

  // ── Cadence knobs ──
  /// Seconds AppsFlyer waits before it retries GCD on an Organic verdict
  /// (organic-false-positive guard — see attribution notes).
  static const int organicRecheckDelay = 6;

  /// Seconds the push-invite promo hides itself for after a Skip / deny.
  static const int pushInviteCooldown = 3 * 24 * 60 * 60;
}
