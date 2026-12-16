import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/atlas_provider.dart';
import 'screens/arsenal_screen.dart';
import 'screens/atlas_map_screen.dart';
import 'screens/home_launcher_screen.dart';
import 'screens/guide_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/session_timer_screen.dart';
import 'theme/atlas_theme.dart';
import 'widgets/trophies/trophy_banner_overlay.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AtlasState();
  await state.load();
  runApp(AtlasApp(state: state));
}

class AtlasApp extends StatelessWidget {
  const AtlasApp({super.key, required this.state});

  final AtlasState state;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AtlasState>(
      create: (_) => state,
      child: MaterialApp(
        title: 'ATLAS 030',
        debugShowCheckedModeBanner: false,
        theme: AtlasTheme.dark,
        // Trophy banners float above every route without blocking taps below.
        builder: (context, child) => Stack(
          fit: StackFit.expand,
          children: [
            if (child != null) child,
            TrophyBannerOverlay(queue: state.trophyQueue),
          ],
        ),
        home: const AtlasShell(),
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
