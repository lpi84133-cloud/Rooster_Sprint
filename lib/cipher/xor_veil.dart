import 'dart:typed_data';

// ============================================================
// XOR VEIL — keystream string hider (Rooster Sprint edition)
// ============================================================
// Sensitive strings (config endpoint, attribution key, Firebase project
// number, forged user-agent fragments) ship as XOR-encoded byte lists,
// never as plaintext literals in the compiled binary.
//
// Scheme:
//   1. `_seedGrain` feeds an FNV-1a 32-bit hash.
//   2. That hash seeds an xorshift32 generator producing an
//      `_ringLength`-byte keystream (high byte of each state).
//   3. Each byte = plain ^ ring[i % len] ^ (i & 0xFF) — the positional
//      XOR makes identical plaintext bytes encode differently by offset.
//
// [FINGERPRINT] `_seedGrain` and `_ringLength` are project-unique. Sharing
// them with any other build would let a static scanner cluster the two
// binaries.  If you fork this project, regenerate BOTH values.
// ============================================================

/// Opaque per-project seed (13 chars, no dictionary words).
const String _seedGrain = 'Rk7q!bZ9pMxTe';

/// Ring length — deliberately co-prime with 24 (the ancestor template's
/// length) so the two keystreams never share a prefix.
const int _ringLength = 33;

Uint8List _forgeRing() {
  int hash = 0x811C9DC5;
  for (final int c in _seedGrain.codeUnits) {
    hash = (hash ^ c) & 0xFFFFFFFF;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  int state = hash == 0 ? 0x9E3779B9 : hash;
  final Uint8List ring = Uint8List(_ringLength);
  for (int i = 0; i < _ringLength; i++) {
    state ^= (state << 13) & 0xFFFFFFFF;
    state ^= state >> 17;
    state ^= (state << 5) & 0xFFFFFFFF;
    state &= 0xFFFFFFFF;
    ring[i] = (state >> 16) & 0xFF;
  }
  return ring;
}

final Uint8List _ring = _forgeRing();

/// Symmetric encode / decode.  Empty input yields "" so the app boots even
/// with placeholder byte arrays (falls back to the game).
String unveil(List<int> packed) {
  if (packed.isEmpty) return '';
  final Uint8List out = Uint8List(packed.length);
  for (int i = 0; i < packed.length; i++) {
    out[i] = (packed[i] ^ _ring[i % _ringLength] ^ (i & 0xFF)) & 0xFF;
  }
  return String.fromCharCodes(out);
}
