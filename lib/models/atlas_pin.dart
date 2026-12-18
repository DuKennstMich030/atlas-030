class AtlasPin {
  const AtlasPin({
    required this.id,
    required this.title,
    required this.district,
    required this.category,
    required this.x,
    required this.y,
    required this.chapterMin,
    required this.missable,
    required this.tip,
    this.reward = '',
    this.spoilerHint = '',
    this.safeCode = '',
  });

  final String id;
  final String title;
  final String district;
  final String category;
  final double x;
  final double y;
  final int chapterMin;
  final bool missable;
  final String tip;
  final String reward;

  /// Optional vague hint shown while the spoiler shield hides the full tip.
  final String spoilerHint;

  /// Optional explicit code; only revealed at the exact spoiler level.
  final String safeCode;

  String get categoryLabel => atlasPinCategoryLabel(category);

  // v1 packs may encode a more specific type in the reward prefix.
  String get subtype {
    final prefix = reward.split(RegExp(r'\s+[·/]')).first.trim().toLowerCase();
    return switch (prefix) {
      'fahrzeug' => 'vehicle',
      'waffe' => 'weapon',
      'charakter' => 'character',
      'fraktion' => 'faction',
      'geheimnis' || 'easter egg' => 'secret',
      'tierwelt' => 'wildlife',
      'radio' => 'radio',
      'fremde & freaks' => 'stranger',
      _ => category.toLowerCase(),
    };
  }

  String get section => switch (subtype) {
        'landmark' => 'Bezirke & Hotspots',
        'safe' => 'Tresore',
        'stash' || 'safehouse' => 'Unterschlüpfe',
        'vehicle' || 'weapon' => 'Fahrzeuge & Waffen',
        'character' => 'Charaktere',
        'faction' => 'Fraktionen',
        'stranger' || 'strangers' => 'Fremde & Freaks',
        'secret' || 'easter_egg' => 'Easter Eggs',
        'wildlife' => 'Wildtiere',
        'radio' => 'Radio',
        'shop' || 'business' || 'property' => 'Läden & Immobilien',
        'collectible' => 'Sammelobjekte',
        'intel' => 'Hinweise',
        _ => categoryLabel,
      };

  factory AtlasPin.fromJson(Map<String, Object?> json) => AtlasPin(
        id: _string(json, 'id'),
        title: _string(json, 'title'),
        district: _string(json, 'district'),
        category: _string(json, 'category'),
        x: _number(json, 'x'),
        y: _number(json, 'y'),
        chapterMin: _integer(json, 'chapterMin'),
        missable: _boolean(json, 'missable'),
        tip: _string(json, 'tip'),
        reward: json.containsKey('reward') ? _string(json, 'reward') : '',
        spoilerHint: _optional(json, 'spoilerHint'),
        safeCode: _optional(json, 'safeCode'),
      );

  static String _optional(Map<String, Object?> json, String key) {
    final value = json[key];
    return value is String ? value.trim() : '';
  }

  static String _string(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Pin "$key" must be a non-empty string.');
    }

    return value;
  }

  static double _number(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! num || !value.isFinite || value < 0 || value > 1) {
      throw FormatException('Pin "$key" must be a normalized number from 0 to 1.');
    }
    return value.toDouble();
  }

  static int _integer(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! int || value < 1 || value > 5) {
      throw FormatException('Pin "$key" must be an integer from 1 to 5.');
    }
    return value;
  }

  static bool _boolean(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! bool) throw FormatException('Pin "$key" must be a boolean.');
    return value;
  }
}

String atlasPinCategoryLabel(String category) => switch (category) {
      'safe' => 'Tresor',
      'collectible' => 'Sammelobjekt',
      'intel' => 'Hinweis',
      'landmark' => 'Sehenswürdigkeit',
      'stash' => 'Versteck',
      _ => category,
    };
