import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_motion.dart';

/// Route page that enters through a blocky dissolve: the new screen starts
/// fully covered by tiles that drop out in a fixed scattered order. The
/// tiles are drawn by [PxWipe], which the scaffold places over its screen
/// area so the dex shell stays still.
CustomTransitionPage<void> pxPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 420),
    reverseTransitionDuration: AppMotion.slow,
    transitionsBuilder: (context, animation, _, child) =>
        _RouteWipe(animation: animation, child: child),
  );
}

class _RouteWipe extends InheritedWidget {
  const _RouteWipe({required this.animation, required super.child});

  final Animation<double> animation;

  @override
  bool updateShouldNotify(_RouteWipe old) => old.animation != animation;
}

/// The route's block dissolve, sized to wherever it is placed. Draws
/// nothing outside a [pxPage] route.
class PxWipe extends StatelessWidget {
  const PxWipe({super.key});

  @override
  Widget build(BuildContext context) {
    final animation = context
        .dependOnInheritedWidgetOfExactType<_RouteWipe>()
        ?.animation;
    if (animation == null) return const SizedBox.shrink();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          final covered = 1 - animation.value;
          if (covered <= 0) return const SizedBox.shrink();
          return CustomPaint(
            painter: _BlockWipePainter(covered),
            size: Size.infinite,
          );
        },
      ),
    );
  }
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
