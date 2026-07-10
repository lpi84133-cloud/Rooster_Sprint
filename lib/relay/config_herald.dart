import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../env/rooster_core.dart';
import '../model/herald_reply.dart';
import 'masked_client.dart';
import 'spur_store.dart';

// ============================================================
// CONFIG HERALD — posts the attribution body, reads the verdict
// ============================================================
// POSTs the merged AppsFlyer + device body to the gate.  An allowed
// verdict is cached (link + ttl) so returning launches can fall back
// to it if the network later fails.  Missing endpoint / any error →
// failure verdict → shell routes to the native game.
// ============================================================

class ConfigHerald {
  ConfigHerald(this._store);

  final SpurStore _store;

  Future<HeraldReply> query(Map<String, dynamic> body) async {
    final String endpoint = RoosterCore.gateEndpoint;
    if (endpoint.isEmpty) {
      return HeraldReply.failure('no-endpoint');
    }

    try {
      if (kDebugMode) {
        debugPrint('[ConfigHerald] POST → $endpoint '
            'body=${jsonEncode(body)}');
      }
      final dynamic response = await roosterNet
          .post(
            Uri.parse(endpoint),
            headers: <String, String>{'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      if (kDebugMode) {
        debugPrint('[ConfigHerald] ← ${response.statusCode} '
            'body=${response.body}');
      }

      if (response.statusCode != 200) {
        return HeraldReply.failure('http-${response.statusCode}');
      }

      final Map<String, dynamic> map =
          jsonDecode(response.body) as Map<String, dynamic>;
      final HeraldReply reply = HeraldReply.fromMap(map);

      if (reply.allowed && reply.hasLink) {
        await _store.writeCachedLink(reply.link!);
        if (reply.ttl != null) {
          await _store.writeLinkTtl(reply.ttl!);
        }
      }
      return reply;
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('[ConfigHerald] exception: $e\n$st');
      }
      return HeraldReply.failure(e.toString());
    }
  }

  Future<String?> cachedLink() => _store.readCachedLink();
}
