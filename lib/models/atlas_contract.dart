class AtlasContract {
  const AtlasContract({
    required this.id,
    required this.title,
    required this.district,
    required this.xp,
    required this.chapterMin,
  });

  final String id;
  final String title;
  final String district;
  final int xp;
  final int chapterMin;

  factory AtlasContract.fromJson(Map<String, Object?> json) => AtlasContract(
        id: _string(json, 'id'),
        title: _string(json, 'title'),
        district: _string(json, 'district'),
        xp: _integer(json, 'xp'),
        chapterMin: _integer(json, 'chapterMin'),
      );

  static String _string(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Contract "$key" must be a non-empty string.');
    }
    return value;
  }

  static int _integer(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! int || value < 1 || (key == 'chapterMin' && value > 5)) {
      throw FormatException('Contract "$key" has an invalid integer value.');
    }
    return value;
  }
}
