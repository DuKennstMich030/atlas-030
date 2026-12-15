class AtlasGear {
  const AtlasGear({
    required this.id,
    required this.name,
    required this.category,
    required this.power,
    required this.control,
    required this.mobility,
    required this.chapterMin,
    required this.note,
  });

  final String id;
  final String name;
  final String category;
  final double power;
  final double control;
  final double mobility;
  final int chapterMin;
  final String note;

  factory AtlasGear.fromJson(Map<String, Object?> json) => AtlasGear(
        id: _string(json, 'id'),
        name: _string(json, 'name'),
        category: _string(json, 'category'),
        power: _number(json, 'power'),
        control: _number(json, 'control'),
        mobility: _number(json, 'mobility'),
        chapterMin: _chapter(json, 'chapterMin'),
        note: _string(json, 'note'),
      );

  static String _string(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Gear "$key" must be a non-empty string.');
    }
    return value;
  }

  static double _number(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! num || !value.isFinite || value < 0 || value > 100) {
      throw FormatException('Gear "$key" must be a number from 0 to 100.');
    }
    return value.toDouble();
  }

  static int _chapter(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! int || value < 1 || value > 5) {
      throw FormatException('Gear "$key" must be an integer from 1 to 5.');
    }
    return value;
  }
}
