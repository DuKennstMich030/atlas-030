import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/atlas_provider.dart';
import '../services/atlas_world_settings.dart';
import '../theme/atlas_theme.dart';

class SessionTimerScreen extends StatefulWidget {
  const SessionTimerScreen({
    super.key,
    required this.isVisible,
    required this.onBackDeck,
  });

  final bool isVisible;
  final VoidCallback onBackDeck;

  @override
  State<SessionTimerScreen> createState() => _SessionTimerScreenState();
}

class _SessionTimerScreenState extends State<SessionTimerScreen> {
  late final ValueNotifier<int> _remaining;
  Timer? _ticker;
  var _selectedMinutes = 30;
  var _completed = false;

  @override
  void initState() {
    super.initState();
    final end = context.read<AtlasState>().sessionEndEpochMs;
    final seconds = end == null
        ? 0
        : atlasSessionRemainingSeconds(
            endEpochMs: end,
            nowEpochMs: DateTime.now().millisecondsSinceEpoch,
          );
    _remaining = ValueNotifier<int>(seconds);
    if (seconds > 0) _selectedMinutes = (seconds / 60).ceil();
  }

  @override
  void didUpdateWidget(covariant SessionTimerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isVisible && !oldWidget.isVisible) {
      _refreshFromTimestamp();
      _startTicker();
    } else if (!widget.isVisible && oldWidget.isVisible) {
      _ticker?.cancel();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.isVisible) _startTicker();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _remaining.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AtlasState>();
    final totalSeconds = _selectedMinutes * 60;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Zum Taktik-Deck',
          onPressed: widget.onBackDeck,
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Sitzungstimer'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          const Text(
            'SPIELZEIT IM BLICK',
            style: TextStyle(
              color: AtlasColors.accent,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.6,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            state.sessionEndEpochMs == null
                ? 'Setze dir einen ruhigen Zeitrahmen.'
                : 'Der Timer läuft auch nach einem Neustart weiter.',
            style: const TextStyle(color: AtlasColors.muted),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 280,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _ChronometerPainter(
                  remaining: _remaining,
                  totalSeconds: totalSeconds,
                  accent: _timerAccent(state.worldTheme),
                ),
                child: Center(
                  child: ValueListenableBuilder<int>(
                    valueListenable: _remaining,
                    builder: (context, seconds, _) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _formatTime(seconds),
                          style: const TextStyle(
                            color: AtlasColors.text,
                            fontSize: 42,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          seconds == 0 ? 'BEREIT' : 'VERBLEIBEND',
                          style: const TextStyle(
                            color: AtlasColors.muted,
                            fontSize: 10,
                            letterSpacing: 2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _completed
                ? Container(
                    key: const ValueKey('complete'),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AtlasColors.accent.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AtlasColors.accent.withValues(alpha: .46),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.check_circle, color: AtlasColors.accent),
                        SizedBox(width: 10),
                        Expanded(child: Text('Sitzungszeit erreicht. Gönn dir eine Pause.')),
                      ],
                    ),
                  )
                : const SizedBox.shrink(key: ValueKey('waiting')),
          ),
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final minutes in [30, 60, 90, 120])
                ChoiceChip(
                  label: Text('$minutes Min.'),
                  selected: _selectedMinutes == minutes,
                  onSelected: (_) => _selectPreset(minutes),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: state.sessionEndEpochMs == null
                      ? _start
                      : _pause,
                  icon: Icon(
                    state.sessionEndEpochMs == null
                        ? Icons.play_arrow
                        : Icons.pause,
                  ),
                  label: Text(
                    state.sessionEndEpochMs == null ? 'Start' : 'Pause',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: _reset,
                icon: const Icon(Icons.restart_alt),
                label: const Text('Zurücksetzen'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _selectPreset(int minutes) {
    setState(() {
      _selectedMinutes = minutes;
      _completed = false;
    });
    _pause();
    _remaining.value = minutes * 60;
  }

  void _start() {
    final state = context.read<AtlasState>();
    final seconds = _remaining.value > 0
        ? _remaining.value
        : _selectedMinutes * 60;
    _completed = false;
    state.setSessionEndEpochMs(
      DateTime.now().millisecondsSinceEpoch + seconds * 1000,
    );
    _remaining.value = seconds;
    _startTicker();
  }

  void _pause() {
    _ticker?.cancel();
    context.read<AtlasState>().setSessionEndEpochMs(null);
  }

  void _reset() {
    _pause();
    _remaining.value = _selectedMinutes * 60;
    setState(() => _completed = false);
  }

  void _startTicker() {
    if (!widget.isVisible ||
        context.read<AtlasState>().sessionEndEpochMs == null ||
        _ticker?.isActive == true) {
      return;
    }
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _refreshFromTimestamp());
    _refreshFromTimestamp();
  }

  void _refreshFromTimestamp() {
    final end = context.read<AtlasState>().sessionEndEpochMs;
    if (end == null) {
      _ticker?.cancel();
      return;
    }
    final seconds = atlasSessionRemainingSeconds(
      endEpochMs: end,
      nowEpochMs: DateTime.now().millisecondsSinceEpoch,
    );
    _remaining.value = seconds;
    if (seconds == 0) {
      _ticker?.cancel();
      context.read<AtlasState>().setSessionEndEpochMs(null);
      if (!_completed && mounted) {
        setState(() => _completed = true);
        HapticFeedback.mediumImpact();
      }
    }
  }
}

class _ChronometerPainter extends CustomPainter {
  _ChronometerPainter({
    required this.remaining,
    required this.totalSeconds,
    required this.accent,
  }) : super(repaint: remaining);

  final ValueListenable<int> remaining;
  final int totalSeconds;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) * .39;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final track = Paint()
      ..color = Colors.white.withValues(alpha: .09)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12;
    final progress = (remaining.value / totalSeconds).clamp(0.0, 1.0);
    final ring = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 7;
    canvas.drawCircle(center, radius, track);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress, false, ring);
    canvas.drawCircle(
      center,
      radius - 18,
      Paint()
        ..color = accent.withValues(alpha: .07)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    for (var index = 0; index < 12; index++) {
      final angle = index * math.pi / 6 - math.pi / 2;
      final inner = radius - (index % 3 == 0 ? 13 : 8);
      canvas.drawLine(
        center + Offset(math.cos(angle), math.sin(angle)) * inner,
        center + Offset(math.cos(angle), math.sin(angle)) * (radius - 2),
        Paint()
          ..color = Colors.white.withValues(alpha: .35)
          ..strokeWidth = index % 3 == 0 ? 2 : 1,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ChronometerPainter oldDelegate) =>
      remaining != oldDelegate.remaining ||
      totalSeconds != oldDelegate.totalSeconds ||
      accent != oldDelegate.accent;
}

String _formatTime(int seconds) {
  final minutes = seconds ~/ 60;
  final remainder = seconds % 60;
  return '${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
}

Color _timerAccent(String theme) => switch (theme) {
      'Neon-Hafen bei Nacht' => const Color(0xFF00F0FF),
      'Korallenbucht-Lagune' => const Color(0xFF1DE9B6),
      'Südkap-Sturm' => const Color(0xFF40C4FF),
      _ => const Color(0xFFFF9E2C),
    };
