import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../providers/atlas_provider.dart';
import '../providers/streamer_mode_provider.dart';
import '../services/atlas_world_settings.dart';
import '../theme/atlas_theme.dart';
import '../widgets/creator/share_card_canvas.dart';
import '../widgets/creator/streamer_hud_toggle.dart';
import '../widgets/onboarding/atlas_onboarding_screen.dart';
import '../widgets/world_scene_backdrop.dart';
import 'atlas_widgets.dart';
import 'code_list.dart';
import 'session_timer_screen.dart';
import 'world_pack_manager_screen.dart';

const _sectionStyle = TextStyle(
  color: AtlasColors.accent,
  fontSize: 11,
  fontWeight: FontWeight.w800,
  letterSpacing: 1.4,
);

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.onMapJump});

  final ValueChanged<String> onMapJump;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _companionController;
  late final TextEditingController _notes;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _companionController = TextEditingController();
    _notes = TextEditingController(text: context.read<AtlasState>().notes);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _companionController.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    final streamer = context.watch<StreamerModeProvider>();
    final streaming = streamer.isStreamerMode;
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
        title: const Text('Studio'),
        actions: const [StreamerHudToggleButton()],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(18, 8, 18,
            kFloatingNavClearance + MediaQuery.paddingOf(context).bottom),
        children: [
          const Text('OFFLINE · LOKAL AUF DIESEM GERÄT', style: _sectionStyle),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('9:16-Hilfslinien im Streamer-Modus'),
            value: streamer.showNineSixteenGuides,
            onChanged: (_) => streamer.toggleNineSixteenGuides(),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.layers_outlined, color: AtlasColors.accent),
            title: const Text('Weltpakete'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => WorldPackManagerScreen.open(context),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Willkommen & Hinweise'),
            onTap: () => Navigator.push<void>(context, MaterialPageRoute(
              builder: (_) => const AtlasOnboardingScreen(review: true),
            )),
          ),
          ListTile(
            leading: const Icon(Icons.timer_outlined),
            title: const Text('Sitzungstimer'),
            onTap: () => Navigator.push<void>(context, MaterialPageRoute(
              builder: (ctx) => SessionTimerScreen(
                isVisible: ModalRoute.isCurrentOf(ctx) ?? true,
                onBackDeck: () => Navigator.pop(ctx),
              ),
            )),
          ),
          ListTile(
            leading: const Icon(Icons.balance),
            title: const Text('Impressum, Datenschutz & DMCA'),
            onTap: () => _legal(context),
          ),
          if (!streaming) ...[
            TextField(
              controller: _notes,
              minLines: 2,
              maxLines: 6,
              maxLength: 4000,
              decoration: const InputDecoration(labelText: 'Meine Notizen'),
            ),
            OutlinedButton(
              onPressed: () async {
                final saved = await state.saveNotes(_notes.text);
                if (context.mounted) {
                  _showMessage(context, saved ? 'Notizen gespeichert.' : 'Speichern fehlgeschlagen.');
                }
              },
              child: const Text('Notizen speichern'),
            ),
            if (state.codes.any((code) => code.chapterMin <= state.activeChapter))
              ExpansionTile(
                title: const Text('Gespeicherte Codes'),
                children: [
                  for (final code in state.codes)
                    if (code.chapterMin <= state.activeChapter)
                      CodeTile(code: code, onMapJump: widget.onMapJump),
                ],
              ),
          ],
          const SizedBox(height: 12),
          if (streaming)
            const InputDecorator(
              key: ValueKey('profile-name-masked'),
              decoration: InputDecoration(
                labelText: 'Spielername',
                prefixIcon: Icon(Icons.badge_outlined),
                helperText: StreamerModeProvider.hiddenNoticeDe,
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
                        color: AtlasColors.glass,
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
          const SizedBox(height: 18),
          AtlasCard(
            child: Column(
              children: [
                const RepaintBoundary(child: CustomPaint(
                  painter: AtlasEmblemPainter(accent: AtlasColors.accent),
                  size: Size.square(48),
                )),
                const SizedBox(height: 8),
                const Text(AppConfig.creator, textAlign: TextAlign.center),
                const Text('Tippe auf einen Dienst, um den Link zu kopieren.'),
                Wrap(
                  children: [
                    for (final link in AppConfig.creatorLinks.entries)
                      TextButton(
                        onPressed: () => _copyLink(link.value),
                        child: Text(link.key),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _copyLink(String url) async {
    try {
      await Clipboard.setData(ClipboardData(text: url));
      if (mounted) _showMessage(context, 'Link kopiert.');
    } on PlatformException {
      if (mounted) _showMessage(context, 'Kopieren fehlgeschlagen.');
    } on MissingPluginException {
      if (mounted) _showMessage(context, 'Zwischenablage nicht verfügbar.');
    }
  }

  void _legal(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('IMPRESSUM', style: _sectionStyle),
              const Text('${AppConfig.appName} · ${AppConfig.creator}\n'
                  'Betreiber: ${AppConfig.legalContactName}\nAnschrift: ${AppConfig.legalAddress}\n'
                  '${AppConfig.legalImprint}'),
              const SizedBox(height: 16),
              const Text('DATENSCHUTZ', style: _sectionStyle),
              const Text(AppConfig.legalPrivacyPolicy),
              const SizedBox(height: 16),
              const Text('URHEBERRECHT & DMCA', style: _sectionStyle),
              if (context.watch<StreamerModeProvider>().isStreamerMode)
                const Text(StreamerModeProvider.hiddenNoticeDe)
              else ...[
                const SelectableText('Melde betroffene Inhalte mit Fundstelle und Nachweis an '
                    '${AppConfig.legalContactEmail}.'),
                const Text('Version ${AppConfig.appVersion} · Schema ${AppConfig.storageSchemaVersion}'),
              ],
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Schließen')),
            ],
          ),
        ),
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
      if (mounted) _notes.text = state.notes;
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
