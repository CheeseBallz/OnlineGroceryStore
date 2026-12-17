import 'package:flutter/material.dart';

/// Whether the platform asks apps to minimize non-essential motion.
bool prefersReducedMotion(BuildContext context) {
  return MediaQuery.maybeOf(context)?.disableAnimations ?? false;
}

/// Follow-through wrapper driven by a shared animation controller.
///
/// Between [start] and [end] (fractions of the controller's timeline), the
/// child eases in from [offset] and [scaleFrom]. The [curve] can overshoot
/// slightly for a small springy settle. Once the timeline reaches [end], the
/// paint-only transform/opacity wrappers are removed.
class MotionReveal extends StatelessWidget {
  const MotionReveal({
    super.key,
    required this.animation,
    required this.child,
    this.start = 0.0,
    this.end = 1.0,
    this.offset = const Offset(0, 14),
    this.scaleFrom = 1.0,
    this.curve = Curves.easeOutCubic,
  }) : assert(end > start);

  final Animation<double> animation;
  final Widget child;
  final double start;
  final double end;
  final Offset offset;
  final double scaleFrom;
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    if (prefersReducedMotion(context)) {
      return child;
    }
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final value = animation.value;
        if (value >= end) {
          return child!;
        }
        final progress = ((value - start) / (end - start)).clamp(0.0, 1.0);
        final eased = curve.transform(progress);
        final opacity = Curves.easeOutCubic.transform(progress).clamp(0.0, 1.0);

        Widget result = child!;
        if (scaleFrom != 1.0) {
          result = Transform.scale(
            scale: scaleFrom + (1 - scaleFrom) * eased,
            child: result,
          );
        }
        if (offset != Offset.zero) {
          result = Transform.translate(
            offset: Offset(offset.dx * (1 - eased), offset.dy * (1 - eased)),
            child: result,
          );
        }
        if (opacity < 1.0) {
          result = Opacity(opacity: opacity, child: result);
        }
        return result;
      },
    );
  }
}
