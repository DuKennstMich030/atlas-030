import 'atlas_schema.dart';

/// Schema v2 alias: a code entry shown in the Codex.
typedef CodexEntry = AtlasCode;

class AtlasCode {
  const AtlasCode({
    required this.id,
    required this.title,
    required this.code,
    required this.district,
    required this.chapterMin,
    required this.hint,
    this.codeType,
    this.interiorGroupId,
    this.searchAliases = const [],
  });

  final String id;
  final String title;

  /// Always a string so leading zeros such as `"0104"` are preserved.
  final String code;
  final String district;
  final int chapterMin;
  final String hint;
  final AtlasCodeType? codeType;
  final String? interiorGroupId;
  final List<String> searchAliases;

  factory AtlasCode.fromJson(Map<String, Object?> json) {
    final typeRaw = json['codeType'];
    final type = AtlasCodeType.fromJson(typeRaw);
    if (typeRaw != null && type == null) {
      throw const FormatException('Code "codeType" is unknown.');
    }
    final aliases = json['searchAliases'];
    if (aliases != null &&
        (aliases is! List || aliases.any((alias) => alias is! String))) {
      throw const FormatException('Code "searchAliases" must be a string list.');
    }
    final group = json['interiorGroupId'];
    return AtlasCode(
      id: _string(json, 'id'),
      title: _string(json, 'title'),
      code: _string(json, 'code'),
      district: _string(json, 'district'),
      chapterMin: _chapter(json, 'chapterMin'),
      hint: _string(json, 'hint'),
      codeType: type,
      interiorGroupId: group is String && group.trim().isNotEmpty ? group.trim() : null,
      searchAliases: List.unmodifiable((aliases as List?)?.cast<String>() ?? const []),
    );
  }

  Map<String, Object> toJson() => {
        'id': id,
        'title': title,
        'district': district,
        'code': code,
        'chapterMin': chapterMin,
        'hint': hint,
        if (codeType case final type?) 'codeType': type.json,
        if (interiorGroupId case final group?) 'interiorGroupId': group,
        if (searchAliases.isNotEmpty) 'searchAliases': searchAliases,
      };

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
