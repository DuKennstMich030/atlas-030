import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../providers/streamer_mode_provider.dart';

/// Non-interactive 9:16 corner brackets for vertical screen recordings.
/// Rendered in the root shell above every route while the Streamer-Clean-HUD
/// and its crop guides are enabled.
class StreamerCropOverlay extends StatelessWidget {
  const StreamerCropOverlay({super.key});

  static const overlayKey = ValueKey('streamer-crop-overlay');

  @override
  Widget build(BuildContext context) {
    final visible =
        StreamerModeProvider.maybeOf(context)?.showsCropGuides ?? false;
    if (!visible) return const SizedBox.shrink();
    return const IgnorePointer(
      key: overlayKey,
      child: RepaintBoundary(
        child: SizedBox.expand(
          child: CustomPaint(painter: NineSixteenGuidePainter()),
        ),
      ),
    );
  }
}

class NineSixteenGuidePainter extends CustomPainter {
  const NineSixteenGuidePainter({this.color = const Color(0xE6FFB74D)});

  static const aspectRatio = 9 / 16;
  static const _edgeInset = 6.0;

  final Color color;

  /// Largest centered 9:16 rectangle that fits into [size].
  static Rect frameFor(Size size) {
    if (size.isEmpty) return Rect.zero;
    var width = size.width;
    var height = width / aspectRatio;
    if (height > size.height) {
      height = size.height;
      width = height * aspectRatio;
    }
    return Rect.fromCenter(
      center: size.center(Offset.zero),
      width: width,
      height: height,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final frame = frameFor(size).deflate(_edgeInset);
    if (frame.isEmpty) return;
    final arm = math.min(frame.shortestSide * .12, 44.0);
    final brackets = Path()
      ..moveTo(frame.left, frame.top + arm)
      ..lineTo(frame.left, frame.top)
      ..lineTo(frame.left + arm, frame.top)
      ..moveTo(frame.right - arm, frame.top)
      ..lineTo(frame.right, frame.top)
      ..lineTo(frame.right, frame.top + arm)
      ..moveTo(frame.right, frame.bottom - arm)
      ..lineTo(frame.right, frame.bottom)
      ..lineTo(frame.right - arm, frame.bottom)
      ..moveTo(frame.left + arm, frame.bottom)
      ..lineTo(frame.left, frame.bottom)
      ..lineTo(frame.left, frame.bottom - arm);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // A dark under-stroke keeps the brackets visible on bright scenes.
    canvas.drawPath(
      brackets,
      stroke
        ..color = const Color(0x99000000)
        ..strokeWidth = 5,
    );
    canvas.drawPath(
      brackets,
      stroke
        ..color = color
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(covariant NineSixteenGuidePainter oldDelegate) =>
      color != oldDelegate.color;
}
