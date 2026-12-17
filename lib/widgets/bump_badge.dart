import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

/// Small count badge that gives a subtle bump whenever [count] changes.
class BumpBadge extends StatefulWidget {
  const BumpBadge({
    super.key,
    required this.count,
    this.backgroundColor = AppColors.leaf,
    this.foregroundColor = Colors.white,
    this.borderColor,
    this.minWidth = 18,
    this.height = 18,
    this.fontSize = 10.5,
  });

  final int count;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? borderColor;
  final double minWidth;
  final double height;
  final double fontSize;

  @override
  State<BumpBadge> createState() => _BumpBadgeState();
}

class _BumpBadgeState extends State<BumpBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  int? _lastCount;

  @override
  void initState() {
    super.initState();
    _lastCount = widget.count;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1,
          end: 1.22,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.22,
          end: 1,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 55,
      ),
    ]).animate(_controller);
  }

  @override
  void didUpdateWidget(covariant BumpBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.count != _lastCount) {
      _lastCount = widget.count;
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.count <= 0) {
      return const SizedBox.shrink();
    }
    final label = widget.count > 99 ? '99+' : '${widget.count}';
    return ScaleTransition(
      scale: _scale,
      child: Container(
        constraints: BoxConstraints(minWidth: widget.minWidth),
        height: widget.height,
        padding: const EdgeInsets.symmetric(horizontal: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: widget.backgroundColor,
          borderRadius: BorderRadius.circular(widget.height),
          border: widget.borderColor == null
              ? null
              : Border.all(color: widget.borderColor!, width: 1.6),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: widget.fontSize,
            fontWeight: FontWeight.w700,
            color: widget.foregroundColor,
            height: 1.1,
          ),
        ),
      ),
    );
  }
}

/// Tiny red dot indicator for notifications.
class RedDot extends StatelessWidget {
  const RedDot({super.key, this.size = 9});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.error,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 1.8),
      ),
    );
  }
}
