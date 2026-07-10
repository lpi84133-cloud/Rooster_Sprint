// ignore_for_file: avoid_print
// ============================================================
// SEAL SECRETS — pack plaintext into XOR-encoded byte lists
// ============================================================
// Mirrors lib/cipher/xor_veil.dart byte-for-byte.  Run with:
//   dart run tool/seal_secrets.dart
// then paste the printed arrays into lib/env/sealed_bytes.dart.
//
// ⚠️ Never port this transform to PowerShell — 32-bit overflow corrupts
// bytes.  Always execute via `dart run` (native 64-bit ints).
//
// The seed and ring length MUST equal those in xor_veil.dart.
// ============================================================

const String seedGrain = 'Rk7q!bZ9pMxTe';
const int ringLength = 33;

List<int> forgeRing() {
  int hash = 0x811C9DC5;
  for (final int c in seedGrain.codeUnits) {
    hash = (hash ^ c) & 0xFFFFFFFF;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  int state = hash == 0 ? 0x9E3779B9 : hash;
  final List<int> ring = List<int>.filled(ringLength, 0);
  for (int i = 0; i < ringLength; i++) {
    state ^= (state << 13) & 0xFFFFFFFF;
    state ^= state >> 17;
    state ^= (state << 5) & 0xFFFFFFFF;
    state &= 0xFFFFFFFF;
    ring[i] = (state >> 16) & 0xFF;
  }
  return ring;
}

final List<int> ring = forgeRing();

List<int> pack(String plain) {
  final List<int> bytes = plain.codeUnits;
  final List<int> out = List<int>.filled(bytes.length, 0);
  for (int i = 0; i < bytes.length; i++) {
    out[i] = (bytes[i] ^ ring[i % ringLength] ^ (i & 0xFF)) & 0xFF;
  }
  return out;
}

void emit(String label, String plain) {
  if (plain.isEmpty) {
    print('// $label — (empty)');
    print('const <int>[]; // $label\n');
    return;
  }
  final List<int> packed = pack(plain);
  print('// $label  <= "$plain"');
  print('const <int>[${packed.join(', ')}], // $label\n');
}

void main() {
  const String configEndpoint = 'https://roostersprint.com/config.php';
  const String gcdBase = 'https://gcdsdk.appsflyer.com/install_data/v4.0/';
  // Fresh Chrome build unique to Rooster Sprint (149.0.<7500-7900>.<10-250>).
  const String chromeVersion = '149.0.7812.87';
  const String webkitVersion = '537.36';
  const String attributionKey = '6f4owQZtc4SSevHjYfjt9m';
  const String messagingProject = '153128731260';

  print('=== Rooster Sprint sealed_bytes ===\n');
  emit('configEndpoint', configEndpoint);
  emit('gcdBase', gcdBase);
  emit('chromeVersion', chromeVersion);
  emit('webkitVersion', webkitVersion);
  emit('attributionKey', attributionKey);
  emit('messagingProject', messagingProject);
}
