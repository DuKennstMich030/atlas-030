import 'package:flutter/widgets.dart';

/// Two-stage artwork: an optional bundled HD asset, otherwise a vector
/// fallback. The fallback is also shown while the asset is still decoding,
/// so a missing `.webp` never produces an empty frame or an error box.
class AtlasArtworkView extends StatelessWidget {
  const AtlasArtworkView({
    super.key,
    required this.assetPath,
    required this.fallbackBuilder,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    this.opacity = 1.0,
    this.borderRadius,
  });

  final String assetPath;
  final WidgetBuilder fallbackBuilder;
  final BoxFit fit;
  final int? cacheWidth;
  final double opacity;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    Widget result = Image.asset(
      assetPath,
      fit: fit,
      cacheWidth: cacheWidth,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) =>
          frame == null ? fallbackBuilder(context) : child,
      errorBuilder: (context, error, stackTrace) => fallbackBuilder(context),
    );
    if (opacity < 1.0) {
      result = Opacity(opacity: opacity.clamp(0.0, 1.0).toDouble(), child: result);
    }
    final radius = borderRadius;
    if (radius != null) {
      result = ClipRRect(borderRadius: radius, child: result);
    }
    return result;
  }
}

/// Fallback for purely decorative layers that have a vector base beneath.
Widget atlasNoArtwork(BuildContext context) => const SizedBox.shrink();
