import 'package:material_ui/material_ui.dart';

import '../../theme/atlas_theme.dart';

/// Opaque `ATLAS | CODEX | CHECKLISTE | STUDIO` bar docked to the bottom
/// edge. Pitch-obsidian without Material 3 surface tint, so map layers and
/// lists never shine through; tabs clear it with [atlasNavScrollPadding].
class AtlasBottomNav extends StatelessWidget {
  const AtlasBottomNav({
    super.key = navKey,
    required this.currentIndex,
    required this.onSelected,
  });

  static const navKey = ValueKey('atlas-bottom-nav');

  static const tabs = [
    ('ATLAS', Icons.map_outlined),
    ('CODEX', Icons.menu_book_outlined),
    ('CHECKLISTE', Icons.task_alt),
    ('STUDIO', Icons.tune),
  ];

  final int currentIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Material(
        color: AtlasColors.navObsidian,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        shape: const Border(
          top: BorderSide(color: AtlasColors.navBorder, width: 1),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: kBottomNavHeight,
            child: Row(
              children: [
                for (final (i, tab) in tabs.indexed)
                  Expanded(
                    child: Semantics(
                      selected: currentIndex == i,
                      button: true,
                      child: InkWell(
                        onTap: () => onSelected(i),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(tab.$2, size: 21, color: _color(i)),
                            const SizedBox(height: 5),
                            Text(
                              tab.$1,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _color(i),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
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
      );

  Color _color(int index) =>
      currentIndex == index ? AtlasColors.accent : AtlasColors.muted;
}
