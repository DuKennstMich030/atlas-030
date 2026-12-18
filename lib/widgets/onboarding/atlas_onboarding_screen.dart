import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../providers/atlas_provider.dart';
import '../../screens/atlas_widgets.dart';
import '../../theme/atlas_theme.dart';
import '../common/atlas_hero_backdrop.dart';

class AtlasOnboardingScreen extends StatefulWidget {
  const AtlasOnboardingScreen({super.key, this.review = false});

  final bool review;

  @override
  State<AtlasOnboardingScreen> createState() => _AtlasOnboardingScreenState();
}

class _AtlasOnboardingScreenState extends State<AtlasOnboardingScreen> {
  bool _saving = false;

  Future<void> _start() async {
    setState(() => _saving = true);
    final state = context.read<AtlasState>();
    try {
      await HapticFeedback.selectionClick();
    } on PlatformException catch (error) {
      debugPrint('ATLAS 030 haptic feedback failed: ${error.code}');
    } on MissingPluginException {
      // Haptics are optional.
    }
    if (!mounted) return;
    try {
      if (await state.completeOnboarding()) return;
    } on PlatformException catch (error) {
      debugPrint('ATLAS 030 onboarding save failed: ${error.code}');
    } on MissingPluginException {
      debugPrint('ATLAS 030 preference storage unavailable');
    }
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Der Start konnte nicht gespeichert werden. Bitte erneut versuchen.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AtlasColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const ExcludeSemantics(
            child: AtlasHeroBackdrop(
              key: ValueKey('onboarding-backdrop'),
              scrimColors: AtlasHeroBackdrop.readableScrim,
              cacheWidth: 1080,
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(
                        child: CustomPaint(
                          size: Size.square(76),
                          painter: _AtlasEmblem(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        AppConfig.appName,
                        textAlign: TextAlign.center,
                        style: theme.headlineMedium?.copyWith(letterSpacing: 3),
                      ),
                      const Text(
                        'Offline-Karten, Jagd-Aufträge & Creator-Studio',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      for (final (icon, label) in const [
                        (Icons.map_outlined, 'Offline-Karte & 100-%-Tracker'),
                        (
                          Icons.emoji_events_outlined,
                          'Tägliche Jagd & Konsolen-Trophäen',
                        ),
                        (
                          Icons.layers_outlined,
                          'Eigene Weltpakete & 9:16-Share-Cards',
                        ),
                      ])
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Icon(icon, color: AtlasColors.accent),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(label, style: theme.titleSmall),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 20),
                      const AtlasCard(
                        child: Text(
                          'ATLAS 030 ist eine unabhängige, inoffizielle Begleit-App '
                          'der Community. Sie steht in keiner Verbindung zu '
                          'Spieleverlagen oder Rechteinhabern.',
                        ),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: widget.review
                            ? () => Navigator.pop(context)
                            : _saving
                            ? null
                            : _start,
                        child: Text(
                          widget.review
                              ? 'Zurück'
                              : 'Verstanden & ATLAS 030 starten',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AtlasEmblem extends CustomPainter {
  const _AtlasEmblem();

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = AtlasColors.accent
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    canvas.drawCircle(size.center(Offset.zero), 36, ink);
    canvas.drawPath(
      Path()..addPolygon(const [
        Offset(38, 12),
        Offset(59, 56),
        Offset(38, 45),
        Offset(17, 56),
      ], true),
      ink,
    );
    canvas.drawCircle(
      const Offset(38, 56),
      3,
      Paint()..color = AtlasColors.text,
    );
  }

  @override
  bool shouldRepaint(_AtlasEmblem oldDelegate) => false;
}
