class AtlasChapter {
  const AtlasChapter({
    required this.id,
    required this.code,
    required this.title,
    required this.summary,
    required this.accentHex,
  });

  final int id;
  final String code;
  final String title;
  final String summary;
  final String accentHex;

  factory AtlasChapter.fromJson(Map<String, Object?> json) => AtlasChapter(
        id: _chapterId(json),
        code: _string(json, 'code'),
        title: _string(json, 'title'),
        summary: _string(json, 'summary'),
        accentHex: _string(json, 'accentHex'),
      );

  static int _chapterId(Map<String, Object?> json) {
    final value = json['id'];
    if (value is! int || value < 1 || value > 5) {
      throw const FormatException('Chapter id must be an integer from 1 to 5.');
    }
    return value;
  }

  static String _string(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Chapter "$key" must be a non-empty string.');
    }
    return value;
  }
}
