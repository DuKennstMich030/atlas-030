import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../core/companion/world_pack/world_pack_models.dart';
import '../providers/atlas_provider.dart';
import '../providers/streamer_mode_provider.dart';
import '../services/platform_bridge_service.dart';
import '../theme/atlas_theme.dart';
import 'atlas_widgets.dart';

const _bridge = PlatformBridgeService();
const _streamHint = 'Import/Export im Streamer-Modus ausgeblendet';

class WorldPackManagerScreen extends StatefulWidget {
  const WorldPackManagerScreen({super.key});

  static void open(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const WorldPackManagerScreen()),
    );
  }

  @override
  State<WorldPackManagerScreen> createState() => _WorldPackManagerScreenState();
}

class _WorldPackManagerScreenState extends State<WorldPackManagerScreen> {
  bool _busy = false;

  void _notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on FormatException catch (error) {
      _notice(error.message);
    } on PlatformException {
      _notice('Die Aktion konnte nicht ausgeführt werden.');
    } on MissingPluginException {
      _notice('Diese Funktion ist auf diesem Gerät nicht verfügbar.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import(AtlasState state) async {
    final message = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: AtlasColors.background,
      builder: (_) => _ImportSheet(state: state),
    );
    if (message != null) _notice(message);
  }

  Future<void> _export(AtlasState state, String id) async {
    final json = state.exportWorldPackJson(id);
    if (json == null) {
      _notice('Das Weltpaket wurde nicht gefunden.');
      return;
    }
    await Clipboard.setData(ClipboardData(text: json));
    _notice('Weltpaket mit FNV-1a-Prüfsumme kopiert.');
  }

  Future<void> _delete(AtlasState state, WorldPackData pack) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Weltpaket löschen?'),
        content: Text('„${pack.manifest.title}“ samt Fortschritt und '
            'Kartenbild endgültig löschen?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _notice(await state.deleteWorldPack(pack.packId)
        ? 'Weltpaket gelöscht.'
        : 'Das Weltpaket konnte nicht gelöscht werden.');
  }

  Future<void> _pickImage(AtlasState state, String id) async {
    final bytes = await _bridge.pickMapImageBytes();
    if (!mounted) return;
    if (bytes == null) {
      _notice('Kein Bild ausgewählt. Wähle in der Android- oder iOS-App '
          'ein Bild bis 3 MiB.');
      return;
    }
    await state.setCustomMapImage(id, bytes);
    _notice('Kartenbild gespeichert.');
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    final streaming =
        StreamerModeProvider.maybeOf(context)?.isStreamerMode ?? false;
    final packs = state.installedWorldPacks;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Zurück',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text('Weltpakete'),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (streaming)
                  const Text(_streamHint)
                else
                  FilledButton(
                    onPressed: _busy ? null : () => _import(state),
                    child: const Text('JSON-Weltpaket importieren'),
                  ),
                for (final (index, pack) in packs.indexed)
                  if (pack.packId == state.activePackId)
                    _packCard(state, pack, index, streaming),
                for (final (index, pack) in packs.indexed)
                  if (pack.packId != state.activePackId)
                    _packCard(state, pack, index, streaming),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _packCard(
    AtlasState state,
    WorldPackData pack,
    int index,
    bool streaming,
  ) {
    final id = pack.packId;
    final active = id == state.activePackId;
    final builtin = id == AppConfig.builtinPackId;
    final manifest = pack.manifest;
    final count = pack.pins.length;
    return Padding(
      key: ValueKey(id),
      padding: const EdgeInsets.only(top: 12),
      child: AtlasCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              streaming && !builtin ? 'Weltpaket $index' : manifest.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (active || state.isBundledWorldPack(id))
              Wrap(
                spacing: 6,
                children: [
                  if (active)
                    const Chip(
                      avatar: Icon(Icons.check, size: 18),
                      label: Text('Aktiv'),
                    ),
                  if (state.isBundledWorldPack(id))
                    const Chip(label: Text('Mitgeliefert')),
                ],
              ),
            if (!streaming) ...[
              Text(manifest.author, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text('Version ${manifest.version}'),
            ],
            Text(count == 1 ? '1 Ort' : '$count Orte'),
            Wrap(
              spacing: 4,
              children: [
                if (!active)
                  FilledButton.tonal(
                    onPressed: _busy ? null : () => _run(() async {
                      if (!await state.switchWorldPack(id)) {
                        _notice('Das Weltpaket konnte nicht aktiviert werden.');
                      }
                    }),
                    child: const Text('Aktivieren'),
                  ),
                if (!streaming) ...[
                  TextButton(
                    onPressed: _busy ? null : () => _run(() => _export(state, id)),
                    child: const Text('Exportieren'),
                  ),
                  if (state.canDeleteWorldPack(id))
                    TextButton(
                      onPressed: _busy ? null : () => _run(() => _delete(state, pack)),
                      child: const Text('Löschen'),
                    ),
                ],
              ],
            ),
            const Divider(),
            const Text('Eigenes Kartenbild', style: TextStyle(color: AtlasColors.text)),
            Wrap(
              spacing: 4,
              children: [
                TextButton(
                  onPressed: _busy ? null : () => _run(() => _pickImage(state, id)),
                  child: const Text('Bild wählen'),
                ),
                TextButton(
                  onPressed: _busy ? null : () => _run(() async {
                    await state.clearCustomMapImage(id);
                    _notice('Standardkarte wiederhergestellt.');
                  }),
                  child: const Text('Auf Standard zurücksetzen'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ImportSheet extends StatefulWidget {
  const _ImportSheet({required this.state});
  final AtlasState state;

  @override
  State<_ImportSheet> createState() => _ImportSheetState();
}

class _ImportSheetState extends State<_ImportSheet> {
  final _controller = TextEditingController();
  String? _message;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _fill({required bool file}) async {
    setState(() => _busy = true);
    String? text;
    try {
      text = file
          ? await _bridge.pickJsonFileText()
          : (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } on PlatformException catch (error) {
      debugPrint('ATLAS 030 clipboard read failed: ${error.code}');
    } on MissingPluginException {
      debugPrint('ATLAS 030 clipboard unavailable');
    }
    if (!mounted) return;
    final source = text;
    setState(() {
      _busy = false;
      if (source != null && source.isNotEmpty) {
        _controller.text = source;
        _message = null;
      } else {
        _message = file
            ? 'Keine JSON-Datei ausgewählt. Nutze die Zwischenablage oder '
                'wähle in der App eine Datei bis 5 MiB.'
            : 'Kein Text verfügbar. Füge das JSON direkt ins Feld ein.';
      }
    });
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      final result = await widget.state.importWorldPackJson(_controller.text);
      if (!mounted) return;
      final feedback = [
        ...result.errors,
        ...result.warnings,
        if (result.droppedPinCount > 0)
          'Übersprungene Orte: ${result.droppedPinCount}',
      ].join('\n');
      if (result.isValid) {
        Navigator.pop(context, [
          'Weltpaket importiert.',
          if (feedback.isNotEmpty) feedback,
        ].join('\n'));
        return;
      }
      _message = feedback;
    } on PlatformException {
      _message = 'Das Weltpaket konnte nicht gespeichert werden.';
    } on MissingPluginException {
      _message = 'Der Paketspeicher ist nicht verfügbar.';
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (StreamerModeProvider.maybeOf(context)?.isStreamerMode ?? false) {
      return const SafeArea(
        child: Padding(padding: EdgeInsets.all(20), child: Text(_streamHint)),
      );
    }
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'JSON-Weltpaket importieren',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const Text('Eine vorhandene Paket-ID aktualisiert das Weltpaket.'),
              const SizedBox(height: 12),
              TextField(
                controller: _controller,
                minLines: 3,
                maxLines: 7,
                autocorrect: false,
                enableSuggestions: false,
                readOnly: _busy,
                decoration: const InputDecoration(hintText: 'JSON hier einfügen'),
              ),
              TextButton(
                onPressed: _busy ? null : () => _fill(file: false),
                child: const Text('Aus Zwischenablage einfügen'),
              ),
              TextButton(
                onPressed: _busy ? null : () => _fill(file: true),
                child: const Text('JSON-Datei wählen'),
              ),
              if (_message != null)
                Text(_message!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: const Text('Importieren'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
