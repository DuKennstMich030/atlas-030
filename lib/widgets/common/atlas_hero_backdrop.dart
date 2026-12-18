import 'package:material_ui/material_ui.dart';

import '../../config/app_config.dart';
import '../../theme/atlas_theme.dart';
import 'atlas_artwork_view.dart';

/// 2027 key art with dark gradient scrims, shared by the Codex header and
/// onboarding. Candidates are tried newest first; a missing file falls
/// through to the next and finally to a gradient, so no asset is required.
class AtlasHeroBackdrop extends StatelessWidget {
  const AtlasHeroBackdrop({
    super.key,
    this.assets = AppConfig.heroArtworkChain,
    this.scrimColors = defaultScrim,
    this.cacheWidth = 900,
  });

  static const defaultScrim = [
    AtlasColors.scrim,
    Colors.transparent,
    AtlasColors.background,
  ];

  /// Denser scrim for full-screen backdrops behind body text.
  static const readableScrim = [
    AtlasColors.scrim,
    Color(0xA6070709),
    Color(0xF2070709),
  ];

  final List<String> assets;
  final List<Color> scrimColors;
  final int cacheWidth;

  static Widget _gradient(BuildContext context) => const DecoratedBox(
        key: ValueKey('hero-fallback'),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AtlasColors.background, AtlasColors.surfaceRaised],
          ),
        ),
      );

  Widget _artwork(int index) {
    if (index >= assets.length) return const Builder(builder: _gradient);
    return AtlasArtworkView(
      assetPath: assets[index],
      cacheWidth: cacheWidth,
      fallbackBuilder: (_) => _artwork(index + 1),
    );
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(child: _artwork(0)),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: scrimColors,
              ),
            ),
          ),
        ],
      );
}
