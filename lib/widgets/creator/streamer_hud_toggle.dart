import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../providers/streamer_mode_provider.dart';
import '../../theme/atlas_theme.dart';

/// One-tap Streamer-Clean-HUD switch for the launcher and map HUDs.
class StreamerHudToggleButton extends StatelessWidget {
  const StreamerHudToggleButton({super.key, this.panelColor});

  static const toggleKey = ValueKey('streamer-hud-toggle');
  static const activeColor = AtlasColors.accent;
  static const indicatorColor = AtlasColors.radar;

  /// Launcher quick-button fill; app bars pass `null` for a plain button.
  final Color? panelColor;

  @override
  Widget build(BuildContext context) {
    final streamer = StreamerModeProvider.maybeOf(context);
    if (streamer == null) return const SizedBox.shrink();
    final active = streamer.isStreamerMode;
    final panel = panelColor;
    final button = IconButton(
      key: toggleKey,
      tooltip: StreamerModeProvider.toggleTooltipDe,
      isSelected: active,
      onPressed: () => _toggle(context, streamer),
      constraints: panel == null
          ? null
          : const BoxConstraints.tightFor(width: 44, height: 44),
      icon: Icon(
        Icons.videocam_outlined,
        size: panel == null ? 22 : 18,
        color: AtlasColors.accent,
      ),
      selectedIcon: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(
            Icons.videocam_rounded,
            size: panel == null ? 22 : 18,
            color: activeColor,
          ),
          const Positioned(top: -3, right: -4, child: _ActiveIndicator()),
        ],
      ),
    );
    if (panel == null) return button;
    return Material(
      color: active ? StreamerModeProvider.hudPanelFill : panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: active
            ? BorderSide(color: activeColor.withValues(alpha: .7))
            : BorderSide.none,
      ),
      child: button,
    );
  }

  void _toggle(BuildContext context, StreamerModeProvider streamer) {
    unawaited(streamer.toggleStreamerMode());
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(
            streamer.isStreamerMode
                ? 'Streamer-Clean-HUD aktiv – private Angaben ausgeblendet.'
                : 'Streamer-Clean-HUD ausgeschaltet.',
          ),
        ),
      );
  }
}

class _ActiveIndicator extends StatelessWidget {
  const _ActiveIndicator();

  @override
  Widget build(BuildContext context) => Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          color: StreamerHudToggleButton.indicatorColor,
          shape: BoxShape.circle,
          border: Border.all(color: StreamerModeProvider.hudPanelFill, width: 1.2),
        ),
      );
}
