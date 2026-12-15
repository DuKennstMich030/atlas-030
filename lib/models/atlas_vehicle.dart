class AtlasVehicle {
  const AtlasVehicle({
    required this.id,
    required this.name,
    required this.category,
    required this.speed,
    required this.acceleration,
    required this.handling,
    required this.topSpeedKmh,
    required this.chapterMin,
  });

  final String id;
  final String name;
  final String category;
  final double speed;
  final double acceleration;
  final double handling;
  final double topSpeedKmh;
  final int chapterMin;

  factory AtlasVehicle.fromJson(Map<String, Object?> json) => AtlasVehicle(
        id: _string(json, 'id'),
        name: _string(json, 'name'),
        category: _string(json, 'category'),
        speed: _number(json, 'speed'),
        acceleration: _number(json, 'acceleration'),
        handling: _number(json, 'handling'),
        topSpeedKmh: _number(json, 'topSpeedKmh', maximum: 340),
        chapterMin: _chapter(json, 'chapterMin'),
      );

  static String _string(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Vehicle "$key" must be a non-empty string.');
    }
    return value;
  }

  static double _number(
    Map<String, Object?> json,
    String key, {
    double maximum = 100,
  }) {
    final value = json[key];
    if (value is! num || !value.isFinite || value < 0 || value > maximum) {
      throw FormatException('Vehicle "$key" is outside its supported range.');
    }
    return value.toDouble();
  }

  static int _chapter(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! int || value < 1 || value > 5) {
      throw FormatException('Vehicle "$key" must be an integer from 1 to 5.');
    }
    return value;
  }
}
