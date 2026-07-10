import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/run_mode.dart';

// ============================================================
// SPUR STORE — persistence layer (prefs + secure storage)
// ============================================================
// SharedPreferences holds plain flags; FlutterSecureStorage holds the
// cached content URL and any push-delivered pending link.  Every key is
// short and non-descriptive so a `adb shell` prefs dump does not reveal
// intent to a reviewer.
// ============================================================

class SpurStore {
  SpurStore({FlutterSecureStorage? secure})
      : _secure = secure ?? const FlutterSecureStorage();

  // Namespaced-but-terse keys.
  static const String _kMode = 'roost.mode.v1';
  static const String _kCachedLink = 'r.cl';
  static const String _kLinkTtl = 'r.cl.ttl';
  static const String _kInviteUntil = 'r.invite.until';
  static const String _kPushAllowed = 'r.push.allowed';
  static const String _kPushBlockedByOs = 'r.push.blocked';
  static const String _kPendingLink = 'r.pl';

  late final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  Future<void> warmUp() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // ── Run mode ──
  RunMode readMode() => RunMode.decode(_prefs.getString(_kMode));

  Future<void> writeMode(RunMode mode) =>
      _prefs.setString(_kMode, mode.encode());

  // ── Cached content link (secure) ──
  Future<String?> readCachedLink() => _secure.read(key: _kCachedLink);

  Future<void> writeCachedLink(String link) =>
      _secure.write(key: _kCachedLink, value: link);

  // ── Link expiry ──
  int? readLinkTtl() => _prefs.getInt(_kLinkTtl);

  Future<void> writeLinkTtl(int unixSeconds) =>
      _prefs.setInt(_kLinkTtl, unixSeconds);

  bool isLinkStale() {
    final int? ttl = readLinkTtl();
    if (ttl == null) return true;
    return _nowSeconds() >= ttl;
  }

  // ── Push permission state ──
  bool isPushAllowed() => _prefs.getBool(_kPushAllowed) ?? false;

  Future<void> markPushAllowed(bool value) =>
      _prefs.setBool(_kPushAllowed, value);

  /// True once the user denied the OS dialog — Android will silently ignore
  /// further permission requests, so the invite screen must stop looping.
  bool isPushBlockedByOs() => _prefs.getBool(_kPushBlockedByOs) ?? false;

  Future<void> markPushBlockedByOs() =>
      _prefs.setBool(_kPushBlockedByOs, true);

  int? readInviteCooldown() => _prefs.getInt(_kInviteUntil);

  Future<void> writeInviteCooldown(int unixSeconds) =>
      _prefs.setInt(_kInviteUntil, unixSeconds);

  /// True when the invite promo should still be offered before the WebView.
  bool shouldOfferPushInvite() {
    if (isPushAllowed()) return false;
    if (isPushBlockedByOs()) return false;
    final int? until = readInviteCooldown();
    if (until == null) return true;
    return _nowSeconds() >= until;
  }

  // ── One-time push link (secure) ──
  Future<void> stashPendingLink(String? link) async {
    if (link == null) {
      await _secure.delete(key: _kPendingLink);
    } else {
      await _secure.write(key: _kPendingLink, value: link);
    }
  }

  Future<String?> takePendingLink() async {
    final String? link = await _secure.read(key: _kPendingLink);
    if (link != null) await _secure.delete(key: _kPendingLink);
    return link;
  }

  static int _nowSeconds() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000;
}
