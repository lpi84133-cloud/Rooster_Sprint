/// Which experience the shell locked onto for this install.
///
/// - [web]    → previously routed to the WebView (returning gray user).
/// - [native] → previously routed to the game (organic / white user).
/// - [unset]  → first launch, no verdict yet.
enum RunMode {
  web,
  native,
  unset;

  static RunMode decode(String? raw) {
    switch (raw) {
      case 'web':
        return RunMode.web;
      case 'native':
        return RunMode.native;
      default:
        return RunMode.unset;
    }
  }

  String encode() => name;
}
