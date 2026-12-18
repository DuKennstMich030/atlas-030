import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'providers/atlas_provider.dart';
import 'providers/streamer_mode_provider.dart';
import 'screens/atlas_map_screen.dart';
import 'screens/codex_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/profile_screen.dart';
import 'theme/atlas_theme.dart';
import 'widgets/creator/streamer_crop_overlay.dart';
import 'widgets/onboarding/atlas_onboarding_screen.dart';
import 'widgets/trophies/trophy_banner_overlay.dart';

/// Light icons on a transparent, edge-to-edge system UI.
final atlasSystemUiStyle = SystemUiOverlayStyle.light.copyWith(
  statusBarColor: Colors.transparent,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarDividerColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.light,
  systemNavigationBarContrastEnforced: false,
);

/// Portrait lock and edge-to-edge drawing. The engine keeps rendering at the
/// display's native, adaptive refresh rate (60 Hz up to 120 Hz+ LTPO).
Future<void> configureAtlasSystemUi() async {
  if (kIsWeb) return;
  await SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(atlasSystemUiStyle);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureAtlasSystemUi();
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
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: atlasSystemUiStyle,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (child != null) child,
              TrophyBannerOverlay(queue: state.trophyQueue),
              const StreamerCropOverlay(),
            ],
          ),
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

class AtlasShell extends StatefulWidget {
  const AtlasShell({super.key});

  @override
  State<AtlasShell> createState() => _AtlasShellState();
}

class _AtlasShellState extends State<AtlasShell> {
  static const _tabs = [
    ('ATLAS', Icons.map_outlined),
    ('CODEX', Icons.menu_book_outlined),
    ('CHECKLISTE', Icons.task_alt),
    ('STUDIO', Icons.tune),
  ];
  int _currentIndex = 0;
  int _focusRequest = 0;
  String? _target;

  void _switch(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!kIsWeb) unawaited(HapticFeedback.selectionClick());
    setState(() => _currentIndex = index);
  }

  void _jump(String id) {
    final state = context.read<AtlasState>();
    if (!state.unlockedPins.any((pin) => pin.id == id)) return;
    state.focusPin(id);
    _target = id;
    _focusRequest++;
    _switch(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pin = state.selectedPin;
      if (mounted && _currentIndex == 0 && pin != null && pin.id == id) {
        showPinDetails(context, state, pin);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final streaming = context.watch<StreamerModeProvider>().isStreamerMode;
    final pack = context.select<AtlasState, String>((s) => s.activePackId);
    final screens = [
      AtlasMapScreen(
        key: ValueKey(pack),
        isActive: _currentIndex == 0,
        targetPinId: _target,
        focusRequest: _focusRequest,
      ),
      CodexScreen(key: ValueKey(pack), onMapJump: _jump),
      ProgressScreen(
        key: ValueKey(pack),
        onMapJump: _jump,
        onShowMap: () => _switch(0),
      ),
      ProfileScreen(key: ValueKey(pack), onMapJump: _jump),
    ];
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: [
          IndexedStack(
            index: _currentIndex,
            children: [
              for (final (i, screen) in screens.indexed)
                TickerMode(
                  enabled: i == _currentIndex,
                  child: ExcludeFocus(excluding: i != _currentIndex, child: screen),
                ),
            ],
          ),
          if (!(streaming && _currentIndex == 0) &&
              MediaQuery.viewInsetsOf(context).bottom == 0)
            Positioned(
              left: 12, right: 12, bottom: 10,
              child: SafeArea(
                top: false,
                child: Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 540),
                    height: 66,
                    decoration: BoxDecoration(
                      color: AtlasColors.glass,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AtlasColors.accent.withValues(alpha: .28)),
                    ),
                    child: Row(
                      children: [
                        for (final (i, tab) in _tabs.indexed)
                          Expanded(
                            child: Semantics(
                              selected: _currentIndex == i,
                              button: true,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(24),
                                onTap: () => _switch(i),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(tab.$2, size: 21, color: _color(i)),
                                    const SizedBox(height: 5),
                                    Text(tab.$1,
                                      maxLines: 1,
                                      softWrap: false,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: _color(i), fontSize: 10,
                                          fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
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

  Color _color(int index) =>
      _currentIndex == index ? AtlasColors.accent : AtlasColors.muted;
}
