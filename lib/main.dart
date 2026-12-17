import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/atlas_provider.dart';
import 'providers/streamer_mode_provider.dart';
import 'screens/arsenal_screen.dart';
import 'screens/atlas_map_screen.dart';
import 'screens/home_launcher_screen.dart';
import 'screens/guide_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/session_timer_screen.dart';
import 'theme/atlas_theme.dart';
import 'widgets/creator/streamer_crop_overlay.dart';
import 'widgets/onboarding/atlas_onboarding_screen.dart';
import 'widgets/trophies/trophy_banner_overlay.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AtlasState();
  await state.load();
  // Loaded after the atlas state so storage migrations have finished.
  final streamerMode = StreamerModeProvider();
  await streamerMode.load();
  runApp(AtlasApp(state: state, streamerMode: streamerMode));
}

class AtlasApp extends StatelessWidget {
  const AtlasApp({super.key, required this.state, this.streamerMode});

  final AtlasState state;

  /// Streamer-Clean-HUD settings; when omitted, a fresh provider loads the
  /// stored switches in the background.
  final StreamerModeProvider? streamerMode;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AtlasState>(create: (_) => state),
        ChangeNotifierProvider<StreamerModeProvider>(
          create: (_) {
            final provided = streamerMode;
            if (provided != null) return provided;
            final created = StreamerModeProvider();
            unawaited(created.load());
            return created;
          },
        ),
      ],
      child: MaterialApp(
        title: 'ATLAS 030',
        debugShowCheckedModeBanner: false,
        theme: AtlasTheme.dark,
        // Trophy banners and the 9:16 crop guides float above every route
        // without blocking taps below.
        builder: (context, child) => Stack(
          fit: StackFit.expand,
          children: [
            if (child != null) child,
            TrophyBannerOverlay(queue: state.trophyQueue),
            const StreamerCropOverlay(),
          ],
        ),
        home: Selector<AtlasState, bool>(
          selector: (_, state) => state.onboardingCompleted,
          builder: (_, completed, child) =>
              completed ? const AtlasShell() : const AtlasOnboardingScreen(),
        ),
      ),
    );
  }
}

class AtlasShell extends StatelessWidget {
  const AtlasShell({super.key});

  @override
  Widget build(BuildContext context) => HomeLauncherScreen(
        isVisible: ModalRoute.isCurrentOf(context) ?? true,
        onOpen: (screen, {int? arsenalSection, String? targetId}) {
          var section = arsenalSection ?? 0;
          final state = Provider.of<AtlasState>(context, listen: false);
          if (screen == 1 && targetId != null) state.focusPin(targetId);
          Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (context) {
                void back() => Navigator.of(context).pop();
                final active = ModalRoute.isCurrentOf(context) ?? true;
                void openMap(String pinId) {
                  state.focusPin(pinId);
                  Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (mapContext) => AtlasMapScreen(
                        isActive: ModalRoute.isCurrentOf(mapContext) ?? true,
                        targetPinId: pinId,
                        onBackDeck: () => Navigator.of(mapContext).pop(),
                      ),
                    ),
                  );
                }
                Widget page(Widget body) => Scaffold(
                      appBar: AppBar(
                        leading: IconButton(
                          tooltip: 'Zum Taktik-Deck',
                          onPressed: back,
                          icon: const Icon(Icons.arrow_back),
                        ),
                      ),
                      body: SafeArea(top: false, child: body),
                    );
                return TickerMode(
                  enabled: active,
                  child: switch (screen) {
                    1 => AtlasMapScreen(
                        isActive: active,
                        targetPinId: targetId,
                        onBackDeck: back,
                      ),
                    2 => ProgressScreen(
                        onBackDeck: back,
                        onMapJump: openMap,
                      ),
                    3 => page(StatefulBuilder(
                        builder: (context, setState) => ArsenalScreen(
                          section: section,
                          targetId: targetId,
                          onMapJump: openMap,
                          onSectionChanged: (value) => setState(() {
                            section = value;
                            targetId = null;
                          }),
                        ),
                      )),
                    7 => GuideScreen(
                        onBackDeck: back,
                        onMapJump: openMap,
                      ),
                    5 => SessionTimerScreen(isVisible: active, onBackDeck: back),
                    6 => ProfileScreen(onBackDeck: back),
                    _ => throw ArgumentError.value(screen, 'screen'),
                  },
                );
              },
            ),
          );
        },
      );
}
