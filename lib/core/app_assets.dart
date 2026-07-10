/// Central place for every bundled asset path.
///
/// Gray-flow artwork lives under a project-unique `roost_deck` subfolder
/// (see .cursor/rules/custom_screens.md → [FINGERPRINT]).  Renaming this
/// folder is the single fingerprint knob for the addon pack; the game
/// artwork stays under `assets/` because those file names are already
/// game-specific and unique per project.
class AppAssets {
  AppAssets._();

  static const String _game = 'assets';
  static const String _deck = 'assets/roost_deck';

  // ── Game backgrounds ──
  static const String bgMountain =
      '$_game/background_01_mountain_path_1_11zon.webp';
  static const String bgTemple =
      '$_game/background_02_temple_courtyard_2_11zon.webp';
  static const String bgVolcano =
      '$_game/background_03_volcano_peak_3_11zon.webp';

  static const List<String> backgrounds = [bgMountain, bgTemple, bgVolcano];

  // ── Game items ──
  static const String coin = '$_game/collectible_gold_coin_asset_9_11zon.webp';
  static const String crow = '$_game/enemy_shadow_crow_asset_1_11zon.webp';
  static const String trap = '$_game/enemy_spike_trap_asset_2_11zon.webp';
  static const String guardian =
      '$_game/enemy_stone_guardian_asset_3_11zon.webp';
  static const String column =
      '$_game/obstacle_falling_column_asset_6_11zon.webp';
  static const String gong = '$_game/powerup_lucky_gong_asset_7_11zon.webp';
  static const String feather =
      '$_game/powerup_phoenix_feather_asset_8_11zon.webp';

  // ── Characters / branding ──
  static const String hero = '$_game/hero_fire_rooster_asset_5_11zon.webp';
  static const String logo = '$_game/Game_Name_4_11zon.webp';
  static const String icon = '$_game/icon2.png';

  // ── Addon deck (gray-flow screens) ──
  static const String verticalLoading = '$_deck/Vertical_Loading_Screen.webp';
  static const String horizontalLoading =
      '$_deck/Horizontal_Loading_Screen.webp';
  static const String verticalNotifications =
      '$_deck/Vertical_Notifications_Screen_GREY.webp';
  static const String horizontalNotifications =
      '$_deck/Horizontal_Notifications_Screen_GREY.webp';
  static const String verticalNoWifi = '$_deck/Vertical_Nowifi_Screen_GREY.webp';
  static const String horizontalNoWifi =
      '$_deck/Horizontal_Nowifi_Screen_GREY.webp';

  /// Every image the loading screen precaches so the first game frame is
  /// warm.  Deck art is warmed first because the gray flow can route
  /// straight into it.
  static const List<String> allGameArt = <String>[
    bgMountain,
    bgTemple,
    bgVolcano,
    coin,
    crow,
    trap,
    guardian,
    column,
    gong,
    feather,
    hero,
    logo,
    icon,
  ];
}
