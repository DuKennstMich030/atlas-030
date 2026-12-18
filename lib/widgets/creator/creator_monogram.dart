import 'package:material_ui/material_ui.dart';

import '../../config/app_config.dart';
import '../../theme/atlas_theme.dart';
import '../common/atlas_artwork_view.dart';
import 'share_card_canvas.dart';

/// Round 2027 `M` monogram of the Creator Card. While the PNG is missing or
/// decoding, the vector ATLAS emblem is shown instead, so the card always
/// renders the same deterministic fallback.
class CreatorMonogram extends StatelessWidget {
  const CreatorMonogram({
    super.key = monogramKey,
    this.size = 64,
    this.assetPath = AppConfig.creatorMonogram2027,
  });

  static const monogramKey = ValueKey('creator-monogram');
  static const fallbackKey = ValueKey('creator-monogram-fallback');

  final double size;
  final String assetPath;

  static Widget _fallback(BuildContext context) => const DecoratedBox(
        key: fallbackKey,
        decoration: BoxDecoration(color: AtlasColors.background),
        child: Padding(
          padding: EdgeInsets.all(8),
          child: CustomPaint(
            painter: AtlasEmblemPainter(accent: AtlasColors.accent),
            size: Size.infinite,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Semantics(
        image: true,
        label: 'Creator-Monogramm',
        child: RepaintBoundary(
          child: Container(
            width: size,
            height: size,
            padding: const EdgeInsets.all(2),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AtlasColors.accent,
            ),
            child: ClipOval(
              child: AtlasArtworkView(
                assetPath: assetPath,
                cacheWidth: (size * 3).round(),
                fallbackBuilder: _fallback,
              ),
            ),
          ),
        ),
      );
}
