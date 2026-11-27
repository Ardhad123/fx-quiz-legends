import 'package:flutter/material.dart';

/// Shared animation helpers for FX Quiz Legends v0.2.0.
/// Built-in Flutter widgets only — no new dependencies.
///
/// Reduced motion: screens that honour `profile.settings.reducedMotion`
/// pass it down (or set [FxMotion.reduced] once at app start / in
/// Settings) and the feedback/transition widgets become instant.
class FxMotion {
  /// Global reduced-motion flag. Set from `profile.settings.reducedMotion`
  /// (Settings toggle / app start) so the router can honour it without
  /// reaching AppState. Defaults to false.
  static bool reduced = false;

  static void syncFromSettings(bool reducedMotion) {
    reduced = reducedMotion;
  }
}

/// Press-down scale for buttons: shrinks slightly while pressed, springs
/// back on release. Skips the animation entirely when [reducedMotion]
/// is true.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.reducedMotion = false,
    this.scale = 0.96,
  });

  final Widget child;
  final bool reducedMotion;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    if (widget.reducedMotion || FxMotion.reduced) return widget.child;
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? widget.scale : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Counts a number up from 0 (or [from]) to [value] over [duration].
/// When [reducedMotion] is true the final value is shown immediately.
class CountUp extends StatelessWidget {
  const CountUp({
    super.key,
    required this.value,
    this.from = 0,
    this.duration = const Duration(milliseconds: 900),
    this.style,
    this.reducedMotion = false,
  });

  final int value;
  final int from;
  final Duration duration;
  final TextStyle? style;
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    if (reducedMotion || FxMotion.reduced) {
      return Text('$value', style: style);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: from.toDouble(), end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) =>
          Text('${animated.round()}', style: style),
    );
  }
}

/// Answer feedback wrapper: wraps an answer option and plays its feedback
/// animation when [state] changes.
/// - correct: green pulse (scale up and back).
/// - wrong: horizontal shake with a red flash.
/// When [reducedMotion] is true the shake/pulse are skipped entirely —
/// only the colour flash is shown.
class AnswerFeedback extends StatefulWidget {
  const AnswerFeedback({
    super.key,
    required this.state,
    required this.child,
    this.reducedMotion = false,
  });

  /// null = no feedback yet, true = correct, false = wrong.
  final bool? state;
  final Widget child;
  final bool reducedMotion;

  @override
  State<AnswerFeedback> createState() => _AnswerFeedbackState();
}

class _AnswerFeedbackState extends State<AnswerFeedback>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _pulse;
  late final Animation<double> _shake;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _pulse = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.06), weight: 40),
      TweenSequenceItem(tween: Tween(begin: 1.06, end: 1.0), weight: 60),
    ]).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _shake = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -8.0), weight: 20),
      TweenSequenceItem(tween: Tween(begin: -8.0, end: 8.0), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 8.0, end: -6.0), weight: 20),
      TweenSequenceItem(tween: Tween(begin: -6.0, end: 4.0), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 4.0, end: 0.0), weight: 20),
    ]).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void didUpdateWidget(AnswerFeedback oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state != null && widget.state != oldWidget.state) {
      if (widget.reducedMotion || FxMotion.reduced) return;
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
    final reduced = widget.reducedMotion || FxMotion.reduced;
    Widget child = widget.child;
    // Red flash for a wrong answer is kept even in reduced motion
    // (colour only, no movement).
    if (widget.state == false) {
      child = AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: Colors.red.withOpacity(0.25),
          borderRadius: BorderRadius.circular(12),
        ),
        child: child,
      );
    }
    if (reduced || widget.state == null) return child;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final offset = widget.state == false ? _shake.value : 0.0;
        final scale = widget.state == true ? _pulse.value : 1.0;
        return Transform.translate(
          offset: Offset(offset, 0),
          child: Transform.scale(scale: scale, child: child),
        );
      },
    );
  }
}

/// Scale-in pop for a newly joined lobby player. Used by the rooms
/// lobby (rooms_screen.dart) — wrap each player tile with a [ValueKey]
/// of the player's FX UID so a new joiner pops in.
class JoinPop extends StatefulWidget {
  const JoinPop({
    super.key,
    required this.child,
    this.reducedMotion = false,
  });

  final Widget child;
  final bool reducedMotion;

  @override
  State<JoinPop> createState() => _JoinPopState();
}

class _JoinPopState extends State<JoinPop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scale = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.reducedMotion || FxMotion.reduced) return widget.child;
    return ScaleTransition(scale: _scale, child: widget.child);
  }
}

/// Page transition used by the router: subtle fade + slide.
/// When [reducedMotion] is true the page appears instantly (zero
/// duration, no movement).
PageRouteBuilder<T> fxPageRoute<T>({
  required WidgetBuilder builder,
  required RouteSettings settings,
  bool reducedMotion = false,
}) {
  final reduced = reducedMotion || FxMotion.reduced;
  return PageRouteBuilder<T>(
    settings: settings,
    pageBuilder: (context, animation, secondaryAnimation) =>
        builder(context),
    transitionDuration:
        reduced ? Duration.zero : const Duration(milliseconds: 220),
    reverseTransitionDuration:
        reduced ? Duration.zero : const Duration(milliseconds: 180),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (reduced) return child;
      final slide = Tween<Offset>(
        begin: const Offset(0.06, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut));
      final fade = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: animation, curve: Curves.easeOut),
      );
      return SlideTransition(
        position: slide,
        child: FadeTransition(opacity: fade, child: child),
      );
    },
  );
}
