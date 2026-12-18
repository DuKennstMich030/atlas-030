import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/companion/trophies/atlas_audio_hook.dart';
import '../../core/companion/trophies/trophy_models.dart';
import '../../core/companion/trophies/trophy_notification_queue.dart';

Color trophyRarityColor(TrophyRarity rarity) => switch (rarity) {
      TrophyRarity.bronze => const Color(0xFFCD7F32),
      TrophyRarity.silver => const Color(0xFFC0C8D8),
      TrophyRarity.gold => const Color(0xFFFFD54F),
      TrophyRarity.platinum => const Color(0xFF00E5FF),
    };

/// Console-style trophy banner. One [AnimationController] drives the whole
/// lifecycle (slide-in, sweep, slide-out), so no timers are ever pending.
/// Each queued trophy is presented on its own; the next one only appears
/// after [TrophyNotificationQueue.completeCurrent].
class TrophyBannerOverlay extends StatefulWidget {
  const TrophyBannerOverlay({
    super.key,
    required this.queue,
    this.audioHook,
    this.hapticsEnabled = true,
  });

  static const bannerKey = ValueKey('trophy-banner');
  static const presentationDuration = Duration(milliseconds: 3300);

  final TrophyNotificationQueue queue;
  final AtlasAudioHook? audioHook;
  final bool hapticsEnabled;

  @override
  State<TrophyBannerOverlay> createState() => _TrophyBannerOverlayState();
}

class _TrophyBannerOverlayState extends State<TrophyBannerOverlay>
    with SingleTickerProviderStateMixin {
  static const _totalMs = 3300.0;
  static const _enterMs = 380.0;
  static const _exitMs = 320.0;
  static const _sweepMs = 1100.0;
  static const _echoPulseMs = 140.0;

  late final AnimationController _controller;

  late final Animation<Offset> _slide = TweenSequence<Offset>([
    TweenSequenceItem(
      tween: Tween(begin: const Offset(0, -1.4), end: Offset.zero)
          .chain(CurveTween(curve: Curves.easeOutBack)),
      weight: _enterMs,
    ),
    TweenSequenceItem(
      tween: ConstantTween(Offset.zero),
      weight: _totalMs - _enterMs - _exitMs,
    ),
    TweenSequenceItem(
      tween: Tween(begin: Offset.zero, end: const Offset(0, -1.4))
          .chain(CurveTween(curve: Curves.easeInCubic)),
      weight: _exitMs,
    ),
  ]).animate(_controller);

  late final Animation<double> _fade = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(begin: 0.0, end: 1.0)
          .chain(CurveTween(curve: Curves.easeOut)),
      weight: _enterMs,
    ),
    TweenSequenceItem(
      tween: ConstantTween(1.0),
      weight: _totalMs - _enterMs - _exitMs,
    ),
    TweenSequenceItem(
      tween: Tween(begin: 1.0, end: 0.0)
          .chain(CurveTween(curve: Curves.easeInCubic)),
      weight: _exitMs,
    ),
  ]).animate(_controller);

  late final Animation<double> _sweep = _controller.drive(
    CurveTween(
      curve: const Interval(
        _enterMs / _totalMs,
        (_enterMs + _sweepMs) / _totalMs,
        curve: Curves.easeInOut,
      ),
    ),
  );

  TrophyUnlockEvent? _event;
  bool _echoPending = false;
  double _dragDistance = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: TrophyBannerOverlay.presentationDuration,
      vsync: this,
    )
      ..addListener(_handleTick)
      ..addStatusListener(_handleStatus);
    widget.queue.addListener(_handleQueueChanged);
    final current = widget.queue.currentEvent;
    if (current != null) {
      _event = current;
      _present(current);
    }
  }

  @override
  void didUpdateWidget(covariant TrophyBannerOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.queue == widget.queue) return;
    oldWidget.queue.removeListener(_handleQueueChanged);
    widget.queue.addListener(_handleQueueChanged);
    _handleQueueChanged();
  }

  @override
  void dispose() {
    widget.queue.removeListener(_handleQueueChanged);
    _controller.dispose();
    super.dispose();
  }

  // The queue only notifies when its head changes, so every notification
  // with an event is a fresh presentation.
  void _handleQueueChanged() {
    final next = widget.queue.currentEvent;
    setState(() => _event = next);
    if (next == null) {
      _echoPending = false;
      _controller.stop();
      _controller.value = 0;
    } else {
      _present(next);
    }
  }

  void _present(TrophyUnlockEvent event) {
    _dragDistance = 0;
    _echoPending = false;
    _controller.forward(from: 0);
    if (widget.hapticsEnabled) {
      switch (event.trophy.rarity) {
        case TrophyRarity.bronze:
          HapticFeedback.lightImpact();
        case TrophyRarity.silver:
          HapticFeedback.mediumImpact();
        case TrophyRarity.gold:
          HapticFeedback.heavyImpact();
        case TrophyRarity.platinum:
          HapticFeedback.heavyImpact();
          _echoPending = true;
      }
    }
    widget.audioHook?.onTrophyPresented(event);
  }

  void _handleTick() {
    if (_echoPending && _controller.value * _totalMs >= _echoPulseMs) {
      _echoPending = false;
      HapticFeedback.heavyImpact();
    }
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _dismiss();
  }

  void _dismiss() {
    if (_event == null) return;
    _controller.stop();
    widget.queue.completeCurrent();
  }

  @override
  Widget build(BuildContext context) {
    final event = _event;
    if (event == null) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.topCenter,
      child: SafeArea(
        bottom: false,
        child: RepaintBoundary(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SlideTransition(
                position: _slide,
                child: FadeTransition(
                  opacity: _fade,
                  child: GestureDetector(
                    key: TrophyBannerOverlay.bannerKey,
                    behavior: HitTestBehavior.opaque,
                    onTap: _dismiss,
                    onVerticalDragStart: (_) => _dragDistance = 0,
                    onVerticalDragUpdate: (details) =>
                        _dragDistance += details.delta.dy,
                    onVerticalDragEnd: (details) {
                      if (_dragDistance < -12 ||
                          (details.primaryVelocity ?? 0) < -240) {
                        _dismiss();
                      }
                      _dragDistance = 0;
                    },
                    child: _TrophyBanner(event: event, sweep: _sweep),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrophyBanner extends StatelessWidget {
  const _TrophyBanner({required this.event, required this.sweep});

  final TrophyUnlockEvent event;
  final Animation<double> sweep;

  @override
  Widget build(BuildContext context) {
    final trophy = event.trophy;
    final color = trophyRarityColor(trophy.rarity);
    return Semantics(
      container: true,
      liveRegion: true,
      label: 'Trophäe freigeschaltet: ${trophy.titleDe}, ${trophy.rarity.labelDe}',
      child: Material(
        type: MaterialType.transparency,
        child: CustomPaint(
          painter: _BannerFramePainter(color: color, sweep: sweep),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                _TrophyMedallion(color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'TROPHÄE FREIGESCHALTET',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Color(0xFF9AA9A9),
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.6,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _RarityPill(label: trophy.rarity.labelDe, color: color),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        trophy.titleDe,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFF3F2EC),
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        trophy.descriptionDe,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFB8C4C4),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TrophyMedallion extends StatelessWidget {
  const _TrophyMedallion({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(color, Colors.white, .45)!,
              color,
              Color.lerp(color, Colors.black, .45)!,
            ],
          ),
          border: Border.all(color: Colors.white.withValues(alpha: .5)),
        ),
        child: const Icon(
          Icons.emoji_events_rounded,
          size: 22,
          color: Color(0xFF070709),
        ),
      );
}

class _RarityPill extends StatelessWidget {
  const _RarityPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .16),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: .72)),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: .6,
          ),
        ),
      );
}

/// Obsidian fill, dual rarity stroke and a single specular sweep.
class _BannerFramePainter extends CustomPainter {
  _BannerFramePainter({required this.color, required this.sweep})
      : super(repaint: sweep);

  final Color color;
  final Animation<double> sweep;

  static const _fill = Color(0xF2070709);
  static const _radius = Radius.circular(18);
  static const _band = 96.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final outer = RRect.fromRectAndRadius(Offset.zero & size, _radius);
    canvas.drawRRect(outer, Paint()..color = _fill);
    canvas.drawRRect(
      outer.deflate(.8),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = color,
    );
    canvas.drawRRect(
      outer.deflate(4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = color.withValues(alpha: .34),
    );

    final progress = sweep.value;
    if (progress <= 0 || progress >= 1) return;
    final center = -_band + (size.width + _band * 2) * progress;
    final band = Rect.fromLTWH(center - _band / 2, 0, _band, size.height);
    final highlight = Color.lerp(color, Colors.white, .6)!;
    canvas.drawRRect(
      outer.deflate(.8),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..shader = LinearGradient(
          colors: [
            highlight.withValues(alpha: 0),
            highlight.withValues(alpha: .95),
            highlight.withValues(alpha: 0),
          ],
        ).createShader(band),
    );
    canvas.save();
    canvas.clipRRect(outer);
    canvas.drawRect(
      Rect.fromLTWH(band.left, 0, band.width, size.height * .45),
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: .1),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(band),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BannerFramePainter oldDelegate) =>
      color != oldDelegate.color || sweep != oldDelegate.sweep;
}
