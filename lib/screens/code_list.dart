import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/atlas_provider.dart';
import '../providers/streamer_mode_provider.dart';
import '../widgets/creator/share_card_sheet.dart';

class CodeTile extends StatelessWidget {
  const CodeTile({super.key, required this.code, required this.onMapJump});

  final AtlasCode code;
  final ValueChanged<String> onMapJump;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    if (context.watch<StreamerModeProvider>().isStreamerMode ||
        code.chapterMin > state.activeChapter) {
      return const SizedBox.shrink();
    }
    final pin = state.pinForCode(code);
    final revealed = state.mapSpoilerLevel == AtlasSpoilerLevel.exact ||
        (pin != null && state.completedPinIds.contains(pin.id));
    return ExpansionTile(
      title: Text(atlasMaskSecretCodes(code.title, safeCode: code.code)),
      subtitle: Text('${code.district} · ${revealed ? code.code : '••••'}'),
      children: [
        if (code.hint.isNotEmpty)
          Text(revealed ? code.hint : atlasMaskSecretCodes(code.hint, safeCode: code.code)),
        if (pin != null)
          TextButton.icon(
            onPressed: () => onMapJump(pin.id),
            icon: const Icon(Icons.map_outlined),
            label: const Text('Auf Karte zeigen'),
          ),
        if (!revealed)
          TextButton(
            onPressed: () => state.setMapSpoilerLevel(AtlasSpoilerLevel.exact),
            child: const Text('Alle Codes aufdecken'),
          )
        else
          Wrap(
            children: [
              TextButton(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  String message;
                  try {
                    await Clipboard.setData(ClipboardData(text: code.code));
                    message = 'Code kopiert.';
                  } on PlatformException {
                    message = 'Kopieren fehlgeschlagen.';
                  } on MissingPluginException {
                    message = 'Zwischenablage nicht verfügbar.';
                  }
                  if (context.mounted) messenger.showSnackBar(SnackBar(content: Text(message)));
                },
                child: const Text('Kopieren'),
              ),
              TextButton(
                onPressed: () => ShareCardGeneratorSheet.show(context, code: code),
                child: const Text(ShareCardGeneratorSheet.entryLabelDe),
              ),
            ],
          ),
      ],
    );
  }
}
