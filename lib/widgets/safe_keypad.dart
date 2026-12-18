import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/atlas_theme.dart';

class SafeKeypad extends StatefulWidget {
  const SafeKeypad({
    super.key,
    required this.code,
    required this.revealed,
    required this.completed,
    required this.onSolved,
  });

  final String code;
  final bool revealed;
  final bool completed;
  final VoidCallback onSolved;

  @override
  State<SafeKeypad> createState() => _SafeKeypadState();
}

class _SafeKeypadState extends State<SafeKeypad> {
  final _input = TextEditingController();
  bool _wrong = false;
  String? _notice;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _check() {
    if (widget.completed) return;
    if (widget.code.split(' · ').contains(_input.text)) {
      _input.clear();
      FocusScope.of(context).unfocus();
      widget.onSolved();
    } else {
      setState(() => _wrong = true);
    }
  }

  void _press(String digit) {
    if (!kIsWeb) HapticFeedback.selectionClick();
    final text = _input.text;
    if (digit.isEmpty) {
      if (text.isNotEmpty) _input.text = text.substring(0, text.length - 1);
    } else if (text.length < 64) {
      _input.text = text + digit;
    }
    _input.selection = TextSelection.collapsed(offset: _input.text.length);
    setState(() => _wrong = false);
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.code));
      if (mounted) setState(() => _notice = 'Code kopiert.');
    } on PlatformException {
      if (mounted) setState(() => _notice = 'Kopieren fehlgeschlagen.');
    } on MissingPluginException {
      if (mounted) setState(() => _notice = 'Zwischenablage nicht verfügbar.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final numeric = RegExp(r'^\d+(?: · \d+)*$').hasMatch(widget.code);
    return RepaintBoundary(
      child: Column(
        children: [
          if (widget.revealed && widget.code.isNotEmpty)
            TextButton.icon(
              onPressed: _copy,
              icon: const Icon(Icons.copy, size: 16),
              label: Text(_notice ?? 'Code kopieren'),
            ),
          if (widget.completed)
            const Text('Geknackt', style: TextStyle(color: AtlasColors.accent))
          else if (widget.code.isEmpty)
            const Text('Variable Kombination – direkt im Spiel prüfen.')
          else
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              leading: ValueListenableBuilder(
                valueListenable: _input,
                builder: (_, value, child) => AnimatedRotation(
                  turns: value.text.length / 10,
                  duration: const Duration(milliseconds: 110),
                  child: child,
                ),
                child: const Icon(Icons.settings_outlined, color: AtlasColors.accent),
              ),
              title: const Text('Tresor knacken'),
              children: [
                TextField(
                  key: const ValueKey('safe-input'),
                  controller: _input,
                  obscureText: !widget.revealed,
                  enableSuggestions: false,
                  autocorrect: false,
                  keyboardType: numeric ? TextInputType.number : TextInputType.text,
                  inputFormatters: [
                    if (numeric) FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(64),
                  ],
                  decoration: InputDecoration(
                    labelText: 'Kombination',
                    errorText: _wrong ? 'Falsche Kombination' : null,
                  ),
                  onChanged: (_) => setState(() => _wrong = false),
                  onSubmitted: (_) => _check(),
                ),
                if (numeric)
                  for (final row in const ['123', '456', '789', ' 0<'])
                    Row(
                      children: [
                        for (final digit in row.split(''))
                          Expanded(
                            child: digit == ' ' ? const SizedBox.shrink() :
                                OutlinedButton(
                                  onPressed: () => _press(digit == '<' ? '' : digit),
                                  child: digit == '<'
                                      ? const Icon(Icons.backspace_outlined,
                                          semanticLabel: 'Letzte Ziffer löschen')
                                      : Text(digit),
                                ),
                          ),
                      ],
                    ),
                FilledButton(onPressed: _check, child: const Text('Öffnen')),
              ],
            ),
        ],
      ),
    );
  }
}
