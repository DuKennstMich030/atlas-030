import 'package:flutter/material.dart';

import '../../core/companion/daily_hunt/daily_hunt_engine.dart';
import '../../core/companion/daily_hunt/daily_hunt_models.dart';
import '../../models/atlas_pin.dart';

const _text = Color(0xFFF3F2EC);
const _muted = Color(0xFF9AA9A9);
const _done = Color(0xFF69F0AE);
const _amber = Color(0xFFFFB74D);
const _gold = Color(0xFFFFD54F);

/// Compact launcher HUD for today's three hunt tasks and the explorer rank.
/// Every row either ellipsizes or scales down, so it never overflows on
/// 360 px wide screens.
class DailyHuntHudCard extends StatelessWidget {
  const DailyHuntHudCard({
    super.key,
    required this.hunt,
    required this.explorerLevel,
    required this.rankTitleDe,
    required this.explorerXp,
    this.levelFraction = 0,
    this.xpToNextLevel = 0,
    this.accent = const Color(0xFF38BDF8),
    this.onTaskTap,
  });

  static const clockAnomalyNoticeDe =
      'Systemuhr-Abweichung erkannt – Tageswechsel pausiert';

  final DailyHuntState hunt;
  final int explorerLevel;
  final String rankTitleDe;
  final int explorerXp;
  final double levelFraction;
  final int xpToNextLevel;
  final Color accent;
  final ValueChanged<DailyHuntTask>? onTaskTap;

  @override
  Widget build(BuildContext context) {
    final tasks = hunt.tasks;
    final completed = tasks.where((task) => task.isComplete).length;
    final cleared = tasks.length == 3 && completed == tasks.length;
    final onTap = onTaskTap;
    return RepaintBoundary(
      child: Material(
        key: const ValueKey('daily-hunt-hud'),
        color: const Color(0xE60B1222),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: .14)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                accent.withValues(alpha: .1),
                accent.withValues(alpha: 0),
              ],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (hunt.clockAnomalyDetected) ...[
                const _ClockAnomalyNotice(),
                const SizedBox(height: 5),
              ],
              Row(
                children: [
                  Expanded(
                    // Loose constraints keep the FittedBox from growing taller
                    // than its content on wide screens.
                    child: Align(
                      alignment: Alignment.centerLeft,
                      heightFactor: 1,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'TÄGLICHE JAGD',
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                color: _text,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(width: 5),
                            _HudPill(
                              key: const ValueKey('daily-hunt-completion'),
                              label: '$completed / 3',
                              color: cleared ? _done : accent,
                            ),
                            const SizedBox(width: 4),
                            _HudPill(
                              key: const ValueKey('daily-hunt-streak'),
                              label: '${hunt.streakDays}T Serie',
                              color: _amber,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: _RankBadge(
                      label: 'RANG $explorerLevel · $rankTitleDe',
                      tooltip: xpToNextLevel > 0
                          ? '${formatAtlasXp(explorerXp)} XP · noch '
                              '${formatAtlasXp(xpToNextLevel)} XP bis Rang ${explorerLevel + 1}'
                          : '${formatAtlasXp(explorerXp)} XP · Höchster Rang erreicht',
                      fraction: levelFraction,
                      color: accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              if (tasks.isEmpty)
                Text(
                  hunt.clockAnomalyDetected
                      ? 'Neue Aufgaben folgen, sobald die Systemuhr wieder stimmt.'
                      : 'Die Tagesjagd wird vorbereitet …',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted, fontSize: 9.5),
                )
              else
                Row(
                  children: [
                    for (final (index, task) in tasks.indexed) ...[
                      if (index > 0) const SizedBox(width: 6),
                      Expanded(
                        child: _HuntTaskTile(
                          key: ValueKey('daily-hunt-task-${task.id}'),
                          task: task,
                          accent: accent,
                          onTap: onTap == null ? null : () => onTap(task),
                        ),
                      ),
                    ],
                  ],
                ),
              if (cleared) ...[
                const SizedBox(height: 5),
                const _DailyBonusBadge(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// German thousands grouping, e.g. `12.500`.
String formatAtlasXp(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer(value < 0 ? '-' : '');
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) buffer.write('.');
    buffer.write(digits[index]);
  }
  return buffer.toString();
}

String _taskLabel(DailyHuntTask task) => switch (task.type) {
      DailyHuntType.categoryStreak =>
        'Spur: ${atlasPinCategoryLabel(task.targetCategory ?? '')}',
      _ => task.titleDe,
    };

class _HudPill extends StatelessWidget {
  const _HudPill({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .14),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: .5)),
        ),
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            color: color,
            fontSize: 9,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
}

class _RankBadge extends StatelessWidget {
  const _RankBadge({
    required this.label,
    required this.tooltip,
    required this.fraction,
    required this.color,
  });

  final String label;
  final String tooltip;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: CustomPaint(
          key: const ValueKey('daily-hunt-rank'),
          foregroundPainter: _LevelUnderlinePainter(
            fraction: fraction.clamp(0.0, 1.0).toDouble(),
            color: color,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(6, 3, 6, 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: .13),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: color.withValues(alpha: .34)),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 8.5,
                fontWeight: FontWeight.w800,
                letterSpacing: .5,
              ),
            ),
          ),
        ),
      );
}

class _HuntTaskTile extends StatelessWidget {
  const _HuntTaskTile({
    super.key,
    required this.task,
    required this.accent,
    required this.onTap,
  });

  final DailyHuntTask task;
  final Color accent;
  final VoidCallback? onTap;

  static const _titleSize = 9.0;
  static const _titleHeight = 1.15;

  @override
  Widget build(BuildContext context) {
    final done = task.isComplete;
    final color = done ? _done : accent;
    final fraction =
        (task.currentValue / task.targetValue).clamp(0.0, 1.0).toDouble();
    final titleBox =
        MediaQuery.textScalerOf(context).scale(_titleSize) * _titleHeight * 2 + 1;
    final corners = BorderRadius.circular(10);
    return Tooltip(
      message: task.descriptionDe,
      child: Material(
        color: done
            ? _done.withValues(alpha: .1)
            : Colors.white.withValues(alpha: .04),
        shape: RoundedRectangleBorder(
          borderRadius: corners,
          side: BorderSide(color: color.withValues(alpha: done ? .55 : .22)),
        ),
        child: InkWell(
          borderRadius: corners,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(7, 4, 7, 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: titleBox,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          _taskLabel(task),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _text,
                            fontSize: _titleSize,
                            height: _titleHeight,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 3),
                      if (done)
                        const Icon(
                          Icons.check_circle,
                          key: ValueKey('daily-hunt-task-done'),
                          size: 12,
                          color: _done,
                        )
                      else
                        Text(
                          '${task.currentValue}/${task.targetValue}',
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 3,
                        child: CustomPaint(
                          painter: _MiniBarPainter(fraction: fraction, color: color),
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 52),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '+${task.xpReward} XP',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: color,
                            fontSize: 8,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ClockAnomalyNotice extends StatelessWidget {
  const _ClockAnomalyNotice();

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('daily-hunt-clock-anomaly'),
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
        decoration: BoxDecoration(
          color: _amber.withValues(alpha: .14),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _amber.withValues(alpha: .55)),
        ),
        child: const Row(
          children: [
            Icon(Icons.schedule, size: 12, color: _amber),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                DailyHuntHudCard.clockAnomalyNoticeDe,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Color(0xFFFFD699),
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
}

class _DailyBonusBadge extends StatelessWidget {
  const _DailyBonusBadge();

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('daily-hunt-bonus'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: _gold.withValues(alpha: .14),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _gold.withValues(alpha: .6)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.stars_rounded, size: 12, color: _gold),
            SizedBox(width: 5),
            Flexible(
              child: Text(
                '+${DailyHuntEngine.fullClearBonus} XP Tages-Bonus',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _gold,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      );
}

class _MiniBarPainter extends CustomPainter {
  const _MiniBarPainter({required this.fraction, required this.color});

  final double fraction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, radius),
      Paint()..color = Colors.white.withValues(alpha: .12),
    );
    if (fraction <= 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width * fraction, size.height),
        radius,
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniBarPainter oldDelegate) =>
      fraction != oldDelegate.fraction || color != oldDelegate.color;
}

class _LevelUnderlinePainter extends CustomPainter {
  const _LevelUnderlinePainter({required this.fraction, required this.color});

  final double fraction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (fraction <= 0 || size.width <= 12) return;
    final width = (size.width - 12) * fraction;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(6, size.height - 3, width, 1.5),
        const Radius.circular(1),
      ),
      Paint()..color = color.withValues(alpha: .85),
    );
  }

  @override
  bool shouldRepaint(covariant _LevelUnderlinePainter oldDelegate) =>
      fraction != oldDelegate.fraction || color != oldDelegate.color;
}
