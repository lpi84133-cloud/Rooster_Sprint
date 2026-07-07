/// Central place for every bundled asset path.
class AppAssets {
  AppAssets._();

  static const String _dir = 'assets';

  // Backgrounds.
  static const String bgMountain =
      '$_dir/background_01_mountain_path_1_11zon.webp';
  static const String bgTemple =
      '$_dir/background_02_temple_courtyard_2_11zon.webp';
  static const String bgVolcano =
      '$_dir/background_03_volcano_peak_3_11zon.webp';

  static const List<String> backgrounds = [bgMountain, bgTemple, bgVolcano];

  // Game items.
  static const String coin = '$_dir/collectible_gold_coin_asset_9_11zon.webp';
  static const String crow = '$_dir/enemy_shadow_crow_asset_1_11zon.webp';
  static const String trap = '$_dir/enemy_spike_trap_asset_2_11zon.webp';
  static const String guardian =
      '$_dir/enemy_stone_guardian_asset_3_11zon.webp';
  static const String column =
      '$_dir/obstacle_falling_column_asset_6_11zon.webp';
  static const String gong = '$_dir/powerup_lucky_gong_asset_7_11zon.webp';
  static const String feather =
      '$_dir/powerup_phoenix_feather_asset_8_11zon.webp';

  // Characters / branding.
  static const String hero = '$_dir/hero_fire_rooster_asset_5_11zon.webp';
  static const String logo = '$_dir/Game_Name_4_11zon.webp';
  static const String icon = '$_dir/Icon.png';

  // System screens.
  static const String verticalLoading = '$_dir/Vertical_Loading_Screen.webp';
  static const String horizontalLoading =
      '$_dir/Horizontal_Loading_Screen.webp';
  static const String verticalNotifications =
      '$_dir/Vertical_Notifications_Screen_GREY.webp';
  static const String horizontalNotifications =
      '$_dir/Horizontal_Notifications_Screen_GREY.webp';
  static const String verticalNoWifi =
      '$_dir/Vertical_Nowifi_Screen_GREY.webp';
  static const String horizontalNoWifi =
      '$_dir/Horizontal_Nowifi_Screen_GREY.webp';
}
