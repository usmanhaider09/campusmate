import 'dart:async';

import 'package:flutter/material.dart';

/// Fades and slides its child in once, after an optional delay.
/// It does not replay when the parent rebuilds, and it is skipped
/// when the device asks for reduced motion.
class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 450),
    this.slide = const Offset(0, 0.12),
    this.scaleFrom,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;

  /// Starting offset as a fraction of the child's size.
  final Offset slide;

  /// If set, the child also "pops" from this scale up to 1.0.
  final double? scaleFrom;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  late final Animation<double> _pop = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutBack,
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return widget.child;

    Widget result = widget.child;
    if (widget.scaleFrom != null) {
      result = ScaleTransition(
        scale: Tween<double>(begin: widget.scaleFrom, end: 1).animate(_pop),
        child: result,
      );
    }
    return FadeTransition(
      opacity: _curve,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: widget.slide,
          end: Offset.zero,
        ).animate(_curve),
        child: result,
      ),
    );
  }
}

/// Wraps each child in a [Reveal] so they appear one after another,
/// with [gap] of space below each.
List<Widget> staggered(
  List<Widget> children, {
  int startMs = 250,
  int stepMs = 70,
  double gap = 12,
}) {
  return [
    for (var i = 0; i < children.length; i++)
      Reveal(
        delay: Duration(milliseconds: startMs + i * stepMs),
        child: Padding(
          padding: EdgeInsets.only(bottom: gap),
          child: children[i],
        ),
      ),
  ];
}
