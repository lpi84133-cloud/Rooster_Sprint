import '../cipher/xor_veil.dart';

// ============================================================
// SEALED BYTES — XOR-encoded credentials
// ============================================================
// Every array below was produced by `dart run tool/seal_secrets.dart`
// against the seed / ring length declared in lib/cipher/xor_veil.dart.
// Plaintext is never a string literal in this file — that would defeat
// the whole point of the transform.
//
// Regenerate the arrays whenever ANY of the following changes:
//   • lib/cipher/xor_veil.dart → `_seedGrain` or `_ringLength`
//   • The manager rotates the config endpoint / dev key / project id
//   • You bump the forged Chrome UA fragment
// ============================================================

// configEndpoint  <= "https://roostersprint.com/config.php"
const List<int> _cfgEndpoint = <int>[
  123, 101, 25, 84, 121, 148, 2, 111, 42, 182, 29, 229, 113, 204, 180, 6,
  185, 147, 95, 144, 17, 187, 23, 116, 249, 68, 110, 250, 140, 11, 75, 51,
  156, 66, 90, 60,
];

// gcdBase  <= "https://gcdsdk.appsflyer.com/install_data/v4.0/"
const List<int> _gcdBase = <int>[
  123, 101, 25, 84, 121, 148, 2, 111, 63, 186, 22, 229, 97, 194, 232, 20,
  185, 145, 69, 152, 9, 236, 17, 105, 186, 8, 98, 248, 205, 4, 76, 39,
  198, 83, 94, 32, 92, 79, 236, 120, 14, 86, 140, 103, 159, 20, 165,
];

// chromeVersion  <= "149.0.7812.87"
const List<int> _uaChrome = <int>[
  34, 37, 84, 10, 58, 128, 26, 120, 105, 235, 92, 174, 50,
];

// webkitVersion  <= "537.36"
const List<int> _uaWebkit = <int>[
  38, 34, 90, 10, 57, 152,
];

// attributionKey  <= "6f4owQZtc4SSevHjYfjt9m"
const List<int> _afDevKey = <int>[
  37, 119, 89, 75, 125, 255, 119, 52, 59, 237, 33, 197, 96, 223, 142, 31,
  144, 135, 92, 138, 92, 248,
];

// messagingProject  <= "153128731260"
const List<int> _fcmProject = <int>[
  34, 36, 94, 21, 56, 150, 26, 115, 105, 235, 68, 166,
];

/// Full POST endpoint that decides web (gray) vs native (game).
String unlockConfigEndpoint() => unveil(_cfgEndpoint);

/// AppsFlyer Dev Key.
String unlockAttributionKey() => unveil(_afDevKey);

/// Firebase project number / sender id.
String unlockMessagingProject() => unveil(_fcmProject);

/// Chrome version fragment used to forge the User-Agent.
String unlockChromeVersion() => unveil(_uaChrome);

/// WebKit version fragment used to forge the User-Agent.
String unlockWebkitVersion() => unveil(_uaWebkit);

/// GCD (Get Conversion Data) URL for the organic-retry attribution refresh.
String unlockGcdUrl(String appId, String deviceId) {
  final String base = unveil(_gcdBase);
  if (base.isEmpty) return '';
  return '$base$appId?devkey=${unlockAttributionKey()}&device_id=$deviceId';
}
