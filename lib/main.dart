import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'providers/atlas_provider.dart';
import 'screens/arsenal_screen.dart';
import 'screens/atlas_map_screen.dart';
import 'screens/discover_screen.dart';
import 'screens/home_launcher_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/session_timer_screen.dart';
import 'theme/atlas_theme.dart';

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
        home: const AtlasShell(),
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
  int _selectedIndex = 4;
  int _arsenalSection = 0;
  String? _arsenalTargetId;

  static const _destinations = [
    (label: 'Entdecken', icon: Icons.explore_outlined, selectedIcon: Icons.explore),
    (label: 'Karte', icon: Icons.map_outlined, selectedIcon: Icons.map),
    (label: 'Fortschritt', icon: Icons.insights_outlined, selectedIcon: Icons.insights),
    (label: 'Arsenal', icon: Icons.inventory_2_outlined, selectedIcon: Icons.inventory_2),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(index: _selectedIndex, children: [
          DiscoverScreen(
            onNavigate: (tab, {int? arsenalSection, String? targetId}) {
              setState(() {
                _selectedIndex = tab;
                if (arsenalSection != null) _arsenalSection = arsenalSection;
                _arsenalTargetId = targetId;
              });
            },
            onBackDeck: _returnToDeck,
          ),
          AtlasMapScreen(isActive: _selectedIndex == 1, onBackDeck: _returnToDeck),
          ProgressScreen(onBackDeck: _returnToDeck),
          ArsenalScreen(
            section: _arsenalSection,
            targetId: _arsenalTargetId,
            onBackDeck: _returnToDeck,
            onSectionChanged: (section) => setState(() {
              _arsenalSection = section;
              _arsenalTargetId = null;
            }),
          ),
          HomeLauncherScreen(
            isVisible: _selectedIndex == 4,
            onOpen: (screen, {int? arsenalSection}) {
              setState(() {
                _selectedIndex = screen;
                if (arsenalSection != null) _arsenalSection = arsenalSection;
                _arsenalTargetId = null;
              });
            },
          ),
          SessionTimerScreen(
            isVisible: _selectedIndex == 5,
            onBackDeck: _returnToDeck,
          ),
          ProfileScreen(onBackDeck: _returnToDeck),
        ]),
      ),
      bottomNavigationBar: _selectedIndex <= 3
          ? SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AtlasColors.border),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF27425D), Color(0xFF14233A), Color(0xFF0E1629)],
                  stops: [0, 0.18, 1],
                ),
                boxShadow: const [
                  BoxShadow(color: Color(0x66000000), blurRadius: 20, offset: Offset(0, 8)),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Row(
                    children: [
                      for (var index = 0; index < _destinations.length; index++)
                        Expanded(
                          child: _NavigationItem(
                            key: ValueKey('atlas-tab-$index'),
                            label: _destinations[index].label,
                            icon: index == _selectedIndex
                                ? _destinations[index].selectedIcon
                                : _destinations[index].icon,
                            selected: index == _selectedIndex,
                            onTap: () {
                              if (index == _selectedIndex) return;
                              HapticFeedback.selectionClick();
                              setState(() => _selectedIndex = index);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      )
          : null,
    );
  }

  void _returnToDeck() => setState(() => _selectedIndex = 4);
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AtlasColors.accent : AtlasColors.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        excludeFromSemantics: true,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          decoration: BoxDecoration(
            color: selected ? AtlasColors.surfaceRaised : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AtlasColors.accent : Colors.transparent,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
