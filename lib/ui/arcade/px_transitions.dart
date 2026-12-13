import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_motion.dart';

/// Route page that enters through a blocky dissolve: the new screen starts
/// fully covered by ink tiles that drop out in a fixed scattered order.
CustomTransitionPage<void> pxPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 420),
    reverseTransitionDuration: AppMotion.slow,
    transitionsBuilder: (context, animation, _, child) {
      return AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, child) {
          final covered = 1 - animation.value;
          if (covered <= 0) return child!;
          return Stack(
            fit: StackFit.expand,
            children: [
              child!,
              IgnorePointer(
                child: CustomPaint(painter: _BlockWipePainter(covered)),
              ),
            ],
          );
        },
      );
    },
  );
}

class _BlockWipePainter extends CustomPainter {
  _BlockWipePainter(this.covered);

  /// 0..1 share of tiles still drawn.
  final double covered;

  static const double _tile = 24;

  @override
  void paint(Canvas canvas, Size size) {
    final cols = (size.width / _tile).ceil();
    final rows = (size.height / _tile).ceil();
    final threshold = (covered * 1024).round();
    final path = Path();
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        // Cheap integer hash → stable pseudo-random rank per tile.
        final h = ((c * 73856093) ^ (r * 19349663)) & 1023;
        if (h < threshold) {
          path.addRect(Rect.fromLTWH(c * _tile, r * _tile, _tile, _tile));
        }
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.background
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(covariant _BlockWipePainter old) => old.covered != covered;
}
