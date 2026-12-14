import 'package:material_ui/material_ui.dart';

/// Quantizes [base] into [steps] discrete frames so motion snaps like
/// sprite animation instead of gliding.
class StepCurve extends Curve {
  const StepCurve(this.steps, [this.base = Curves.linear]);

  final int steps;
  final Curve base;

  @override
  double transformInternal(double t) =>
      (base.transform(t) * steps).floor() / steps;
}

abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 80);
  static const Duration normal = Duration(milliseconds: 140);
  static const Duration slow = Duration(milliseconds: 220);
  static const Duration blink = Duration(milliseconds: 530);
  static const Duration seekPulse = Duration(milliseconds: 900);

  /// How long a piece takes to cross [squares] squares: a step is a flick,
  /// the whole board barely longer.
  static Duration pieceSlide(int squares) =>
      Duration(milliseconds: (55 + 12 * squares).clamp(65, 130));

  static const Curve snappy = StepCurve(4, Curves.easeOutCubic);

  /// Leaves fast and settles into the square.
  static const Curve slide = Curves.easeOutCubic;

  /// Quick overshoot for things that pop into existence.
  static const Curve pop = StepCurve(5, Cubic(0.34, 1.56, 0.64, 1));
}
