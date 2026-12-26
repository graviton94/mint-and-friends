// 졸업 정원 '이번 주 주제': 월요일마다 하나. 어울리는 장식 [FieldThemes.need]개를 놓으면 완성이고
// 선물은 주마다 한 번. 다이아 · 광고 · 무작위 뽑기 · 연속 출석은 쓰지 않는다. 못 한 주는 그냥 지나간다.
import 'meta.dart';

class FieldTheme {
  const FieldTheme(this.id, this.bg, this.hero, this.mates, this.pieces);

  /// 이름은 `fieldTheme.<id>`.
  final String id;

  /// 카드 그림: 배경 (`areas/<bg>_bg`) · 가운데 장식 · 양옆 장식. 누구나 본 첫 네 정원 것만.
  final String bg;
  final String hero;
  final List<String> mates;

  /// 어울리는 장식 id. 첫 네 정원에서 일곱 개 이상 (시험이 지킨다).
  final Set<String> pieces;

  String get nameKey => 'fieldTheme.$id';
  bool fits(String decorId) => pieces.contains(decorId);
}

class FieldThemes {
  /// 완성에 필요한 어울리는 장식 수 (자리 10개 중 절반: 나머지는 하고 싶은 대로).
  static const int need = 5;

  static const Reward reward = Reward(energy: 40);

  /// 이 순서로 한 주씩 돈다. 이웃한 주제는 겹치는 장식이 적게 (지난주 정원 그대로 완성되지 않게).
  static const List<FieldTheme> all = [
    FieldTheme(
      'night',
      'starry_hill',
      'moon_statue',
      ['lantern', 'telescope'],
      {
        'lantern', 'telescope', 'campfire', 'moon_statue', 'fireworks', //
        'ferris_wheel', 'camp_tent',
        'lighthouse', 'snow_lantern', 'acorn_lamp', 'stone_lantern', //
        'paper_lanterns', 'candy_lamp', 'onsen_lantern',
        'ev_onsen_lantern', 'ev_cocoa_lamp', 'ev_bloom_lamp', //
        'ev_rain_horn', 'ev_meteor_dome', 'ev_meteor_firefly',
        'ev_meteor_globe', 'ev_moon_brazier', 'ev_camp_lamps', //
        'ev_snowfest_fireplace', 'ev_beach_shipbell',
      },
    ),
    FieldTheme(
      'farm',
      'greenhouse',
      'veggie_patch',
      ['watering_can', 'sunflower_field'],
      {
        'veggie_patch', 'watering_can', 'sunflower_field', 'glasshouse', //
        'mushroom_bed', 'bird_feeder', 'hut', 'cactus',
        'apple_crates', 'beehive', 'apple_tree', 'cider_press', 'scarecrow', //
        'wheelbarrow', 'berry_bush', 'tea_bushes', 'yuzu_basket',
        'ev_onsen_yuzu', 'ev_bloom_buds', 'ev_bloom_honey', //
        'ev_rain_barrel', 'ev_leafy_potting', 'ev_leafy_seedbox',
        'ev_leafy_sprinkler', 'ev_leafy_peas', 'ev_leafy_basket', //
        'ev_moon_jars', 'ev_moon_persimmon', 'ev_harvest_wagon',
        'ev_harvest_pumpkins', 'ev_harvest_hay', 'ev_harvest_jam',
      },
    ),
    FieldTheme(
      'water',
      'pond',
      'fountain',
      ['water_lily', 'rowboat'],
      {
        'fountain', 'stepping_stones', 'water_lily', 'fishing_spot', //
        'rowboat', 'reeds', 'wooden_bridge',
        'shell_fountain', 'surf_rack', 'lighthouse', 'leaf_well', //
        'cloud_fountain', 'bamboo_fountain', 'choco_fountain',
        'hot_spring_pool', 'ev_onsen_pool', //
        'ev_rain_stage', 'ev_rain_barrel', 'ev_leafy_sprinkler', //
        'ev_rainbow_puddle', 'ev_beach_pool', 'ev_beach_tidepool',
        'ev_beach_bottle', 'ev_harvest_bobbing',
      },
    ),
    FieldTheme(
      'fun',
      'starry_hill',
      'ferris_wheel',
      ['carousel', 'little_castle'],
      {
        'ferris_wheel', 'carousel', 'little_castle', 'fireworks', //
        'tent', 'rowboat', 'fountain',
        'swing', 'sled', 'ice_rink', 'kite_pole', 'rainbow_arch', //
        'balloon_cart', 'donut_swing', 'ice_cream_cart', 'cupcakes',
        'lollipop', 'macaron_tower', 'sandcastle', 'ev_bloom_pinwheel', //
        'ev_rain_xylo', 'ev_rainbow_balloon', 'ev_rainbow_slide', //
        'ev_rainbow_bubbles', 'ev_beach_pool', 'ev_beach_chest',
        'ev_harvest_bobbing', 'ev_harvest_bunting', 'ev_snowfest_train', //
        'ev_snowfest_gifts',
      },
    ),
    FieldTheme(
      'green',
      'greenhouse',
      'big_tree',
      ['bamboo', 'sunflower_field'],
      {
        'big_tree', 'veggie_patch', 'water_lily', 'reeds', 'cactus', //
        'mushroom_bed', 'sunflower_field', 'bamboo', 'glasshouse',
        'winter_tree', 'apple_tree', 'giant_mushroom', 'berry_bush', //
        'mossy_log', 'fairy_ring', 'bonsai', 'tea_bushes',
        'ev_onsen_bamboo', 'ev_onsen_camellia', 'ev_bloom_tree', //
        'ev_bloom_buds', 'ev_rain_boots', 'ev_rain_bells',
        'ev_leafy_fern', 'ev_leafy_topiary', 'ev_leafy_seedbox', //
        'ev_leafy_peas', 'ev_rainbow_hydrangea', 'ev_moon_pampas',
        'ev_moon_persimmon', 'ev_snowfest_wreath', 'ev_meteor_wishtree',
      },
    ),
    FieldTheme(
      'camp',
      'pond',
      'campfire',
      ['camp_tent', 'log_chair'],
      {
        'tent', 'camp_tent', 'campfire', 'log_chair', 'lantern', //
        'telescope', 'fishing_spot',
        'deck_chair', 'surf_rack', 'igloo', 'sled', 'cocoa_stand', //
        'acorn_lamp', 'mossy_log', 'stump_table', 'ev_cocoa_marsh', //
        'ev_bloom_mat', 'ev_rain_umbrella', 'ev_beach_hammock', //
        'ev_meteor_blanket', 'ev_meteor_firefly', 'ev_camp_camper',
        'ev_camp_stove', 'ev_camp_sweetpotato', 'ev_camp_backpack', //
        'ev_camp_lamps', 'ev_camp_quilt', 'ev_camp_firewood',
      },
    ),
    FieldTheme(
      'tale',
      'starry_hill',
      'little_castle',
      ['carousel', 'mushroom_bed'],
      {
        'little_castle', 'carousel', 'mushroom_bed', 'moon_statue', //
        'big_tree', 'hut', 'fountain',
        'snowman', 'igloo', 'giant_mushroom', 'fairy_ring', //
        'mushroom_stools', 'leaf_well', 'acorn_lamp', 'cloud_sheep',
        'rainbow_arch', 'gingerbread_house', 'macaron_tower', 'lollipop',
        'ev_onsen_snowbunny', 'ev_cocoa_snowman', 'ev_bloom_arch', //
        'ev_rain_frog', 'ev_leafy_topiary', 'ev_rainbow_harp',
        'ev_rainbow_steps', 'ev_beach_bottle', 'ev_beach_chest', //
        'ev_meteor_wishtree', 'ev_harvest_trophy', 'ev_camp_camper',
        'ev_snowfest_arch', 'ev_snowfest_icestar',
      },
    ),
    FieldTheme(
      'rest',
      'yard',
      'bench',
      ['tea_table', 'tent'],
      {
        'bench', 'log_chair', 'tea_table', 'tent', 'camp_tent', //
        'rowboat', 'wind_chime',
        'parasol', 'deck_chair', 'swing', 'stump_table', //
        'mushroom_stools', 'cloud_bench', 'bamboo_bench', 'tea_set',
        'hot_spring_pool', 'steam_rocks', 'donut_swing', 'pie_table',
        'ev_onsen_bench', 'ev_onsen_pool', 'ev_cocoa_bench', //
        'ev_bloom_mat', 'ev_rainbow_cushions', 'ev_beach_juicebar',
        'ev_beach_hammock', 'ev_beach_melon', 'ev_meteor_blanket', //
        'ev_moon_pavilion', 'ev_harvest_hay', 'ev_camp_quilt',
      },
    ),
    FieldTheme(
      'sky',
      'starry_hill',
      'telescope',
      ['fireworks', 'moon_statue'],
      {
        'telescope', 'moon_statue', 'fireworks', 'ferris_wheel', //
        'big_tree', 'bird_feeder', 'sunflower_field',
        'lighthouse', 'seagull_post', 'weather_vane', 'cloud_bench', //
        'cloud_sheep', 'sundial', 'cloud_fountain', 'kite_pole',
        'rainbow_arch', 'balloon_cart', 'ev_bloom_pinwheel', //
        'ev_rainbow_balloon', 'ev_rainbow_steps', 'ev_rainbow_puddle', //
        'ev_meteor_dome', 'ev_meteor_globe', 'ev_meteor_orrery',
        'ev_meteor_starstone', 'ev_moon_screen', 'ev_snowfest_icestar',
      },
    ),
    FieldTheme(
      'wood',
      'pond',
      'wooden_bridge',
      ['bench', 'log_chair'],
      {
        'bench', 'hut', 'log_chair', 'wooden_bridge', 'rowboat', //
        'fishing_spot', 'bird_feeder', 'tea_table',
        'sled', 'apple_crates', 'cider_press', 'wheelbarrow', 'swing', //
        'mossy_log', 'stump_table', 'seagull_post', 'bamboo_bench',
        'wash_buckets', 'milk_cart', 'ev_onsen_bench', //
        'ev_leafy_ladder', 'ev_leafy_potting', 'ev_leafy_basket', //
        'ev_moon_mortar', 'ev_moon_pavilion', 'ev_harvest_wagon',
        'ev_camp_firewood', 'ev_meteor_books', 'ev_camp_leaves',
      },
    ),
    FieldTheme(
      'warm',
      'greenhouse',
      'campfire',
      ['lantern', 'glasshouse'],
      {
        'campfire', 'lantern', 'hut', 'glasshouse', 'tea_table', //
        'camp_tent', 'sunflower_field',
        'chimney_cottage', 'cocoa_stand', 'pie_table', 'tea_set', //
        'gingerbread_house', 'onsen_lantern', 'steam_rocks',
        'hot_spring_pool', 'bathhouse_hut', 'milk_cart',
        'ev_onsen_pool', 'ev_onsen_tea', 'ev_cocoa_stand', //
        'ev_cocoa_table', 'ev_bloom_tea', 'ev_bloom_lamp',
        'ev_moon_brazier', 'ev_harvest_oven', 'ev_camp_stove', //
        'ev_camp_sweetpotato', 'ev_camp_leaves', 'ev_snowfest_fireplace',
        'ev_snowfest_punch', 'ev_harvest_jam',
      },
    ),
    FieldTheme(
      'guest',
      'yard',
      'mailbox',
      ['bench', 'wind_chime'],
      {
        'mailbox', 'bench', 'tea_table', 'wind_chime', 'fountain', //
        'stepping_stones', 'wooden_bridge',
        'parasol', 'cocoa_stand', 'pie_table', 'mushroom_stools', //
        'tea_set', 'paper_lanterns', 'parasols', 'cupcakes',
        'ice_cream_cart', 'rainbow_arch', 'milk_cart',
        'ev_onsen_tea', 'ev_cocoa_table', 'ev_cocoa_cookies', //
        'ev_cocoa_heart',
        'ev_bloom_tea', 'ev_bloom_arch', 'ev_rain_umbrella',
        'ev_rain_xylo', 'ev_beach_juicebar', 'ev_beach_melon', //
        'ev_moon_songpyeon', 'ev_moon_screen', 'ev_harvest_bunting',
        'ev_harvest_oven', 'ev_snowfest_punch', 'ev_snowfest_gifts', //
        'ev_snowfest_wreath', 'ev_snowfest_bells',
      },
    ),
  ];

  static FieldTheme? byId(String id) =>
      all.where((t) => t.id == id).firstOrNull;

  /// [week] 주의 주제: 가진 장식([owned])으로 완성할 수 있는 것만 차례대로 돈다.
  /// (네 번째 정원을 덜 꾸미고 재단장한 유저도 못 할 주제를 받지 않고, 두 주 연속 같지 않다)
  static FieldTheme? of(int week, Set<String> owned) {
    final can = [
      for (final t in all)
        if (t.pieces.where(owned.contains).length >= need) t,
    ];
    return can.isEmpty ? null : can[week % can.length];
  }
}
