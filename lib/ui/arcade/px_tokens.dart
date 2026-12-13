import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/theme/app_colors.dart';

/// Pixel-grid geometry. Everything snaps to [unit]; corners are never
/// rounded, only notched by one border step.
abstract final class Px {
  static const double unit = 4;
  static const double border = 2;
  static const double borderThick = 4;

  /// Hard, blur-free drop under raised blocks.
  static const double drop = 4;

  static const EdgeInsets padButton = EdgeInsets.symmetric(
    horizontal: 16,
    vertical: 12,
  );
  static const EdgeInsets padDense = EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 8,
  );
  static const EdgeInsets padPanel = EdgeInsets.all(16);
}

/// Rectangle with stepped (notched) corners, the pixel-art stand-in for a
/// rounded rect.
Path pxNotchedRect(Rect r, double notch) {
  final n = notch;
  return Path()
    ..moveTo(r.left + n, r.top)
    ..lineTo(r.right - n, r.top)
    ..lineTo(r.right - n, r.top + n)
    ..lineTo(r.right, r.top + n)
    ..lineTo(r.right, r.bottom - n)
    ..lineTo(r.right - n, r.bottom - n)
    ..lineTo(r.right - n, r.bottom)
    ..lineTo(r.left + n, r.bottom)
    ..lineTo(r.left + n, r.bottom - n)
    ..lineTo(r.left, r.bottom - n)
    ..lineTo(r.left, r.top + n)
    ..lineTo(r.left + n, r.top + n)
    ..close();
}

class PxBoxPainter extends CustomPainter {
  const PxBoxPainter({
    required this.fill,
    required this.edge,
    this.edgeWidth = Px.border,
    this.shadow,
    this.shadowDepth = 0,
    this.bevel = false,
  });

  final Color fill;
  final Color edge;
  final double edgeWidth;
  final Color? shadow;
  final double shadowDepth;

  /// Inner light top / dark bottom line, like a raised arcade key.
  final bool bevel;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()..isAntiAlias = false;
    if (shadow != null && shadowDepth > 0) {
      canvas.drawPath(
        pxNotchedRect(rect.shift(Offset(0, shadowDepth)), edgeWidth),
        paint..color = shadow!,
      );
    }
    canvas.drawPath(pxNotchedRect(rect, edgeWidth), paint..color = edge);
    final inner = rect.deflate(edgeWidth);
    if (inner.isEmpty) return;
    canvas.drawRect(inner, paint..color = fill);
    if (bevel) {
      final t = edgeWidth;
      canvas.drawRect(
        Rect.fromLTWH(inner.left, inner.top, inner.width, t),
        paint..color = Colors.white.withValues(alpha: 0.14),
      );
      canvas.drawRect(
        Rect.fromLTWH(inner.left, inner.bottom - t, inner.width, t),
        paint..color = Colors.black.withValues(alpha: 0.22),
      );
    }
  }

  @override
  bool shouldRepaint(covariant PxBoxPainter old) =>
      old.fill != fill ||
      old.edge != edge ||
      old.edgeWidth != edgeWidth ||
      old.shadow != shadow ||
      old.shadowDepth != shadowDepth ||
      old.bevel != bevel;
}

/// The single building block for every framed surface in the kit.
///
/// Reserves [shadowDepth] below itself so the hard drop never overlaps
/// neighbours; [pressed] sinks the face into that space.
class PxBox extends StatelessWidget {
  const PxBox({
    super.key,
    required this.child,
    this.fill = AppColors.surface,
    this.edge = AppColors.border,
    this.edgeWidth = Px.border,
    this.shadow = AppColors.shadow,
    this.shadowDepth = 0,
    this.pressed = false,
    this.bevel = false,
    this.padding = Px.padPanel,
  });

  final Widget child;
  final Color fill;
  final Color edge;
  final double edgeWidth;
  final Color shadow;
  final double shadowDepth;
  final bool pressed;
  final bool bevel;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final sink = pressed ? shadowDepth : 0.0;
    return Padding(
      padding: EdgeInsets.only(top: sink, bottom: shadowDepth - sink),
      child: CustomPaint(
        painter: PxBoxPainter(
          fill: fill,
          edge: edge,
          edgeWidth: edgeWidth,
          shadow: shadow,
          shadowDepth: shadowDepth - sink,
          bevel: bevel,
        ),
        child: Padding(
          padding: padding.add(EdgeInsets.all(edgeWidth)),
          child: child,
        ),
      ),
    );
  }
}
