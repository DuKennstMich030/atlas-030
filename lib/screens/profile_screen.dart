import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/atlas_provider.dart';
import '../providers/streamer_mode_provider.dart';
import '../services/atlas_world_settings.dart';
import '../theme/atlas_theme.dart';
import '../widgets/world_scene_backdrop.dart';
import 'world_pack_manager_screen.dart';

const _sectionStyle = TextStyle(
  color: AtlasColors.accent,
  fontSize: 11,
  fontWeight: FontWeight.w800,
  letterSpacing: 1.4,
);

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.onBackDeck});

  final VoidCallback onBackDeck;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _companionController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _companionController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _companionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    final streaming =
        StreamerModeProvider.maybeOf(context)?.isStreamerMode ?? false;
    if (_nameController.text != state.playerName) {
      _nameController.value = TextEditingValue(
        text: state.playerName,
        selection: TextSelection.collapsed(offset: state.playerName.length),
      );
    }
    if (_companionController.text != state.activeCompanionName) {
      _companionController.text = state.activeCompanionName;
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Zum Taktik-Deck',
          onPressed: widget.onBackDeck,
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Profil & Weltstudio'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.layers_outlined, color: AtlasColors.accent),
            title: const Text('Weltpakete'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => WorldPackManagerScreen.open(context),
          ),
          const SizedBox(height: 12),
          if (streaming)
            const InputDecorator(
              key: ValueKey('profile-name-masked'),
              decoration: InputDecoration(
                labelText: 'Spielername',
                prefixIcon: Icon(Icons.badge_outlined),
                helperText: 'Echter Name: ${StreamerModeProvider.hiddenNoticeDe}',
              ),
              child: Text(StreamerModeProvider.maskedPlayerName),
            )
          else
            TextField(
              controller: _nameController,
              maxLength: 24,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Spielername',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
              onChanged: state.setPlayerName,
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _companionController,
            maxLength: 24,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Name der Begleitperson',
              prefixIcon: Icon(Icons.people_outline),
            ),
            onSubmitted: state.setActiveCompanionName,
            onTapOutside: (_) {
              state.setActiveCompanionName(_companionController.text);
              FocusScope.of(context).unfocus();
            },
          ),
          const SizedBox(height: 12),
          const Text('DEIN EMBLEM', style: _sectionStyle),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final emblem in atlasAvatarEmblems)
                ChoiceChip(
                  avatar: Icon(_avatarIcon(emblem), size: 17),
                  label: Text(emblem),
                  selected: state.avatarEmblem == emblem,
                  onSelected: (_) => state.setAvatarEmblem(emblem),
                ),
            ],
          ),
          const SizedBox(height: 20),
          const Text('WELTTHEMA', style: _sectionStyle),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final theme in atlasWorldThemes)
                ChoiceChip(
                  label: Text(theme),
                  selected: state.worldTheme == theme,
                  onSelected: (_) => state.setWorldTheme(theme),
                ),
            ],
          ),
          const SizedBox(height: 20),
          const Text('WETTEREFFEKT', style: _sectionStyle),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final effect in atlasWeatherEffects)
                ChoiceChip(
                  label: Text(effect),
                  selected: state.weatherEffect == effect,
                  onSelected: (_) => state.setWeatherEffect(effect),
                ),
            ],
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Bewegte Szenen (Parallax)'),
            value: state.movingScenes,
            onChanged: state.setMovingScenes,
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 126,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  WorldSceneBackdrop(
                    theme: state.worldTheme,
                    weather: state.weatherEffect,
                    isVisible: true,
                    movingScenes: state.movingScenes,
                  ),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xE60B1222),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .18),
                        ),
                      ),
                      child: Text(
                        '${StreamerModeProvider.resolvePlayerName(state.playerName, masked: streaming)} · ${state.worldTheme}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AtlasColors.text,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text('STORY-SHIELD', style: _sectionStyle),
          DropdownButtonFormField<int>(
            value: state.chapters.isEmpty ? null : state.activeChapter,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Angezeigtes Kapitel'),
            items: [
              for (final chapter in state.chapters)
                DropdownMenuItem(
                  value: chapter.id,
                  child: Text('Kap. ${chapter.id} · ${chapter.title}'),
                ),
            ],
            onChanged: (chapter) {
              if (chapter != null) state.setActiveChapter(chapter);
            },
          ),
          const SizedBox(height: 20),
          const Text('DATENSICHERUNG', style: _sectionStyle),
          const SizedBox(height: 8),
          if (streaming)
            const Text(
              'JSON-Export & -Import: ${StreamerModeProvider.hiddenNoticeDe}',
              key: ValueKey('profile-backup-hidden'),
              style: TextStyle(color: AtlasColors.muted),
            )
          else ...[
            const Text(
              'Sichere deinen Fortschritt und deine Einstellungen als JSON oder stelle eine Sicherung wieder her.',
              style: TextStyle(color: AtlasColors.muted),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _exportBackup(context, state),
                  icon: const Icon(Icons.copy),
                  label: const Text('JSON kopieren'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _importBackup(context, state),
                  icon: const Icon(Icons.paste),
                  label: const Text('JSON einfügen'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _exportBackup(BuildContext context, AtlasState state) async {
    try {
      await Clipboard.setData(ClipboardData(text: await state.exportBackup()));
      if (context.mounted) _showMessage(context, 'Sicherung kopiert.');
    } catch (_) {
      if (context.mounted) _showMessage(context, 'Sicherung konnte nicht kopiert werden.');
    }
  }

  Future<void> _importBackup(BuildContext context, AtlasState state) async {
    final controller = TextEditingController();
    try {
      final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
      if (!context.mounted) return;
      controller.text = clipboard?.text ?? '';
      final source = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Sicherung importieren'),
          content: SizedBox(
            width: 480,
            child: TextField(
              controller: controller,
              minLines: 5,
              maxLines: 12,
              decoration: const InputDecoration(
                hintText: 'JSON-Sicherung hier einfügen',
                alignLabelWithHint: true,
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Abbrechen'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('Wiederherstellen'),
            ),
          ],
        ),
      );
      if (source == null || source.trim().isEmpty) return;
      await state.importBackup(source);
      if (context.mounted) _showMessage(context, 'Sicherung wiederhergestellt.');
    } on FormatException {
      if (context.mounted) _showMessage(context, 'Die Sicherung ist ungültig oder passt nicht zum aktiven Weltpaket.');
    } catch (_) {
      if (context.mounted) _showMessage(context, 'Sicherung konnte nicht importiert werden.');
    } finally {
      controller.dispose();
    }
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}

IconData _avatarIcon(String emblem) => switch (emblem) {
      'Leuchtfeuer' => Icons.lightbulb_outline,
      'Welle' => Icons.waves,
      'Sternkarte' => Icons.auto_awesome,
      _ => Icons.explore_outlined,
    };
