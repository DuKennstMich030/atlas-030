import 'dart:math' as math;
import 'dart:ui' show Offset;

import '../core/companion/companion_data.dart';
import 'atlas_pin.dart';

/// Three-stage map spoiler shield, from vague to fully revealed.
enum AtlasSpoilerLevel {
  searchCircle('Such-Kreis'),
  hint('Hinweis'),
  exact('Exakter Pin & Safe-Code');

  const AtlasSpoilerLevel(this.labelDe);

  final String labelDe;

  AtlasSpoilerLevel get next =>
      values[(index + 1) % values.length];

  static AtlasSpoilerLevel fromIndex(Object? value) =>
      value is int && value >= 0 && value < values.length
          ? values[value]
          : AtlasSpoilerLevel.hint;
}

/// Normalized radius of the search circle that replaces a shielded pin.
const atlasSearchCircleRadius = .035;

// Numeric codes introduced by a colon ("Safe: 2975") or the word "Code".
final _labelledCode = RegExp(
  r'(\bcode\s*:|:\s*|\bcode\s+)(\s*)(\d{3,8})\b',
  caseSensitive: false,
);

List<String> atlasExtractSecretCodes(String text) => [
      for (final match in _labelledCode.allMatches(text)) match.group(3)!,
    ];

/// Replaces every code in [text] with bullets of the same length.
String atlasMaskSecretCodes(String text, {String safeCode = ''}) {
  var masked = text.replaceAllMapped(
    _labelledCode,
    (match) => '${match.group(1)}${match.group(2)}${'•' * match.group(3)!.length}',
  );
  final code = safeCode.trim();
  if (code.isNotEmpty) {
    masked = masked.replaceAll(
      RegExp(RegExp.escape(code)),
      '•' * code.length,
    );
  }
  return masked;
}

extension AtlasPinSpoiler on AtlasPin {
  /// Landmarks are public knowledge; everything else can be shielded.
  bool get isSpoilerSensitive => category != 'landmark';

  /// The explicit `safeCode`, otherwise the codes named in the tip.
  String get revealedSafeCode =>
      safeCode.isNotEmpty ? safeCode : atlasExtractSecretCodes(tip).join(' · ');

  bool isShieldedAt(AtlasSpoilerLevel level, {required bool completed}) =>
      level == AtlasSpoilerLevel.searchCircle &&
      !completed &&
      isSpoilerSensitive;

  /// The tip text that may be shown at [level].
  String tipAt(AtlasSpoilerLevel level, {required bool completed}) {
    if (level == AtlasSpoilerLevel.exact || completed) {
      return tip;
    }
    if (spoilerHint.isNotEmpty) {
      return atlasMaskSecretCodes(spoilerHint, safeCode: safeCode);
    }
    if (level == AtlasSpoilerLevel.searchCircle && isSpoilerSensitive) {
      return '';
    }
    return atlasMaskSecretCodes(tip, safeCode: safeCode);
  }

  /// Stable, id-seeded circle center that contains the pin but does not
  /// reveal its exact position.
  Offset get searchCircleCenter {
    final seed = fnv1a32('atlas030::search::$id');
    final angle = (seed & 0xFFFF) / 0xFFFF * math.pi * 2;
    final distance = atlasSearchCircleRadius * (.25 + (seed >> 16 & 0xFF) / 0xFF * .45);
    return Offset(
      (x + math.cos(angle) * distance).clamp(0.0, 1.0).toDouble(),
      (y + math.sin(angle) * distance).clamp(0.0, 1.0).toDouble(),
    );
  }
}
