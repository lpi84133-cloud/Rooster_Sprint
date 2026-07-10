/// Parsed reply from the config gate.
///
/// Wire format: `{ ok, url, expires, message }`.  Field names are
/// renamed here for clarity while the JSON keys stay verbatim so the
/// backend contract is preserved.
class HeraldReply {
  const HeraldReply({
    required this.allowed,
    this.link,
    this.note,
    this.ttl,
  });

  /// Backend `ok` — true means route to the WebView with [link].
  final bool allowed;

  /// Backend `url` — content URL to display.
  final String? link;

  /// Backend `message` — diagnostic note (e.g. "organic", "empty").
  final String? note;

  /// Backend `expires` — unix seconds after which [link] should refresh.
  final int? ttl;

  factory HeraldReply.fromMap(Map<String, dynamic> map) {
    return HeraldReply(
      allowed: map['ok'] as bool? ?? false,
      link: map['url'] as String?,
      note: map['message'] as String?,
      ttl: map['expires'] as int?,
    );
  }

  factory HeraldReply.failure(String note) =>
      HeraldReply(allowed: false, note: note);

  bool get hasLink => link != null && link!.isNotEmpty;
}
