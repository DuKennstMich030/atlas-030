class AtlasCode {
  const AtlasCode({
    required this.id,
    required this.title,
    required this.code,
    required this.district,
    required this.chapterMin,
    required this.hint,
  });

  final String id;
  final String title;
  final String code;
  final String district;
  final int chapterMin;
  final String hint;

  factory AtlasCode.fromJson(Map<String, Object?> json) => AtlasCode(
        id: _string(json, 'id'),
        title: _string(json, 'title'),
        code: _string(json, 'code'),
        district: _string(json, 'district'),
        chapterMin: _chapter(json, 'chapterMin'),
        hint: _string(json, 'hint'),
      );

  static String _string(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Code "$key" must be a non-empty string.');
    }
    return value;
  }

  static int _chapter(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! int || value < 1 || value > 5) {
      throw FormatException('Code "$key" must be an integer from 1 to 5.');
    }
    return value;
  }
}
