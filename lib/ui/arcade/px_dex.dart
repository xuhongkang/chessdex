import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';

/// How much shell surrounds the screen: [full] for menus and pickers,
/// [slim] for the board, which needs the room.
enum DexSize { full, slim }

/// Layout of the handheld "dex" shell that screens sit inside: a red body
/// with a lens strip on top, a light bezel, and a hardware strip at the
/// bottom for the chrome keys.
@immutable
class DexMetrics {
  const DexMetrics._({
    required this.top,
    required this.side,
    required this.bottom,
    required this.bezel,
    required this.lens,
    required this.step,
    this.crease = 0,
  });

  factory DexMetrics.of(Size size, [DexSize kind = DexSize.full]) {
    final narrow = size.width < 600;
    return switch ((kind, narrow)) {
      (DexSize.full, true) => const DexMetrics._(
        top: 72,
        side: 12,
        bottom: 80,
        bezel: 8,
        lens: 22,
        step: 16,
      ),
      (DexSize.full, false) => const DexMetrics._(
        top: 88,
        side: 28,
        bottom: 80,
        bezel: 12,
        lens: 28,
        step: 20,
      ),
      (DexSize.slim, _) => DexMetrics._(
        top: 12,
        side: 12,
        bottom: 12,
        bezel: 6,
        lens: 0,
        step: 0,
        crease: size.width >= 1200 ? 150 : 0,
      ),
    };
  }

  bool get compact => top < 80;

  /// Room for the nameplate, heat sink and chrome keys; the slim
  /// shell is a rim only.
  bool get hardware => top >= 40;

  /// Outer length of the lower-left cut, along each bezel edge.
  double get cornerCut => bezel * 2.5;

  /// Matching cut along the screen edges, so the grey lining keeps a full
  /// bezel of padding beside the diagonal on every shell.
  double get screenCut => (bezel * (math.sqrt2 + 0.5)).roundToDouble();

  /// Shell above the bezel; holds the lens.
  final double top;
  final double side;

  /// Shell below the bezel; holds the chrome keys.
  final double bottom;
  final double bezel;
  final double lens;

  /// Height the shell drops by to the right of the lens block.
  final double step;

  /// Width at the bottom of the branded tab the slim shell drops into the
  /// top-center of the screen; 0 when the window is too narrow for one.
  final double crease;

  /// How far the crease reaches below the screen's top edge.
  double get creaseDepth => 26;

  /// Thickness of the hard bevel and drop lines.
  double get edge => (bezel / 3).roundToDouble();

  /// Box the crease paints in: as wide as its top edge plus trim.
  Size get creaseSize => Size(
    crease + (bezel + creaseDepth + bezel) * 2,
    bezel + creaseDepth + bezel + edge,
  );

  /// The inner screen, where the page content lives.
  Rect screen(Size size, EdgeInsets pad) => Rect.fromLTRB(
    pad.left + side + bezel,
    pad.top + top + bezel,
    size.width - pad.right - side - bezel,
    size.height - pad.bottom - bottom - bezel,
  );
}

/// "CHESSDEX" pressed into the shell's top band.
class DexNameplate extends StatelessWidget {
  const DexNameplate({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final lip = (size / 8).roundToDouble();
    return ExcludeSemantics(
      child: Text(
        'CHESSDEX',
        style: AppType.display(
          size: size,
          color: PixelPalette.plum,
          height: 1,
          shadows: [
            Shadow(color: PixelPalette.orange, offset: Offset(0, lip)),
            Shadow(color: PixelPalette.void_, offset: Offset(0, -lip)),
          ],
        ),
      ),
    );
  }
}

/// Width the screen's top bar should leave free at its center for the
/// shell's crease; 0 outside a creased shell.
class DexCreaseGap extends InheritedWidget {
  const DexCreaseGap({super.key, required this.width, required super.child});

  final double width;

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DexCreaseGap>()?.width ?? 0;

  @override
  bool updateShouldNotify(DexCreaseGap old) => old.width != width;
}

/// The slim shell's top-center tab: red shell folding down through the
/// bezel into the screen, with the nameplate pressed into it. Sized by
/// [DexMetrics.creaseSize] and placed with its top on the bezel's top.
class DexCrease extends StatelessWidget {
  const DexCrease({super.key, required this.metrics});

  final DexMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    return CustomPaint(
      painter: _CreasePainter(m),
      child: Padding(
        padding: EdgeInsets.only(top: m.edge),
        child: SizedBox(
          height: m.bezel + m.creaseDepth - m.edge,
          child: const Center(child: DexNameplate(size: 12)),
        ),
      ),
    );
  }
}

class _CreasePainter extends CustomPainter {
  const _CreasePainter(this.m);

  final DexMetrics m;

  /// A trapezoid centered on [cx], [top] half-width at y = 0 narrowing at
  /// 45 degrees to [bottom] y.
  static Path _tab(double cx, double half, double bottom) => Path()
    ..moveTo(cx - half, 0)
    ..lineTo(cx + half, 0)
    ..lineTo(cx + half - bottom, bottom)
    ..lineTo(cx - half + bottom, bottom)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..isAntiAlias = false;
    final cx = (size.width / 2).roundToDouble();
    final red = m.bezel + m.creaseDepth;
    final half = m.crease / 2 + red;
    // Bezel trim follows the tab's sides and bottom, with the same plum
    // drop as the main bezel.
    final trim = _tab(cx, half + m.bezel, red + m.bezel);
    canvas.drawPath(
      trim.shift(Offset(0, m.edge)),
      p..color = PixelPalette.plum,
    );
    canvas.drawPath(trim, p..color = PixelPalette.mist);
    canvas.drawPath(_tab(cx, half, red), p..color = PixelPalette.red);
  }

  @override
  bool shouldRepaint(covariant _CreasePainter old) => false;
}

/// Screen outline. [cut] > 0 chamfers the lower-left corner.
Path dexFramePath(Rect rect, double cut) {
  final path = Path()
    ..moveTo(rect.left, rect.top)
    ..lineTo(rect.right, rect.top)
    ..lineTo(rect.right, rect.bottom);
  if (cut <= 0) {
    path.lineTo(rect.left, rect.bottom);
  } else {
    path
      ..lineTo(rect.left + cut, rect.bottom)
      ..lineTo(rect.left, rect.bottom - cut);
  }
  path.close();
  return path;
}

/// Clips page content to the screen, including the padded corner cut.
class DexScreenClipper extends CustomClipper<Path> {
  const DexScreenClipper(this.cut);

  final double cut;

  @override
  Path getClip(Size size) => dexFramePath(Offset.zero & size, cut);

  @override
  bool shouldReclip(DexScreenClipper oldDelegate) => oldDelegate.cut != cut;
}

/// Paints the shell, lens, bezel and the screen backdrop. [screenPainter]
/// fills the inner screen and is clipped to it.
class DexShellPainter extends CustomPainter {
  const DexShellPainter({
    required this.pad,
    required this.kind,
    required this.screenPainter,
  });

  final EdgeInsets pad;
  final DexSize kind;
  final CustomPainter screenPainter;

  @override
  void paint(Canvas canvas, Size size) {
    final m = DexMetrics.of(size, kind);
    final p = Paint()..isAntiAlias = false;
    final w = size.width;
    final h = size.height;

    canvas.drawRect(Offset.zero & size, p..color = PixelPalette.void_);

    // Body: the lens block runs to the top edge, the rest of the shell
    // steps down diagonally, like a closed handheld lid.
    final lensBlock = (pad.left + m.side + m.lens * 3 + 8).roundToDouble();
    final body = Path()
      ..moveTo(0, 0)
      ..lineTo(lensBlock, 0)
      ..lineTo(lensBlock + m.step, m.step)
      ..lineTo(w, m.step)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(body, p..color = PixelPalette.red);

    // Hard bevel: light along the top edges, plum along the bottom/right.
    final edge = m.edge;
    final lit = Path()
      ..moveTo(0, 0)
      ..lineTo(lensBlock, 0)
      ..lineTo(lensBlock + m.step, m.step)
      ..lineTo(w, m.step)
      ..lineTo(w, m.step + edge)
      ..lineTo(lensBlock + m.step - edge, m.step + edge)
      ..lineTo(lensBlock - edge, edge)
      ..lineTo(0, edge)
      ..close();
    canvas.drawPath(lit, p..color = PixelPalette.orange);
    canvas.drawRect(
      Rect.fromLTWH(w - edge * 2, m.step, edge * 2, h - m.step),
      p..color = PixelPalette.plum,
    );
    canvas.drawRect(Rect.fromLTWH(0, h - edge * 2, w, edge * 2), p);

    if (m.hardware) {
      // Big lens with a ring, a shaded lower half and a glint.
      final cy = ((pad.top + m.top) / 2 + edge / 2).roundToDouble();
      final cx = pad.left + m.side + m.lens + 4;
      _disc(canvas, cx, cy, m.lens + 4, PixelPalette.void_);
      _disc(canvas, cx, cy, m.lens, PixelPalette.white);
      _disc(canvas, cx, cy, m.lens - 5, PixelPalette.blue);
      _disc(canvas, cx + 3, cy + 3, m.lens - 9, PixelPalette.sky);
      _disc(
        canvas,
        cx - m.lens * 0.35,
        cy - m.lens * 0.35,
        m.lens * 0.22,
        PixelPalette.cyan,
      );
    }

    // Bezel with the clipped lower-left corner and two tiny status dots.
    // The screen repeats that cut so the grey lining stays one bezel thick
    // all the way around it.
    final screen = m.screen(size, pad);
    final outer = screen.inflate(m.bezel);
    final bezel = dexFramePath(outer, m.cornerCut);
    canvas.drawPath(
      bezel.shift(Offset(edge, edge)),
      p..color = PixelPalette.plum,
    );
    canvas.drawPath(bezel, p..color = PixelPalette.mist);
    canvas.drawRect(
      Rect.fromLTWH(outer.left, outer.top, outer.width, edge),
      p..color = PixelPalette.white,
    );
    final dot = (m.bezel / 3).roundToDouble();
    if (m.hardware) {
      for (final dx in [-dot * 2, dot * 2]) {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(screen.center.dx + dx, outer.top + m.bezel / 2),
            width: dot,
            height: dot,
          ),
          p..color = PixelPalette.red,
        );
      }
    }

    // Screen, recessed: a void lip on the top/left edges and along the
    // corner cut.
    final screenPath = dexFramePath(screen, m.screenCut);
    canvas.save();
    canvas.clipPath(screenPath, doAntiAlias: false);
    canvas.translate(screen.left, screen.top);
    screenPainter.paint(canvas, screen.size);
    canvas.restore();
    canvas.save();
    canvas.clipPath(screenPath, doAntiAlias: false);
    canvas.drawRect(
      Rect.fromLTWH(screen.left, screen.top, screen.width, edge),
      p..color = PixelPalette.void_,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        screen.left,
        screen.top,
        edge,
        screen.height - m.screenCut,
      ),
      p,
    );
    if (m.screenCut > 0) {
      final inset = (edge / math.sqrt2).roundToDouble();
      final a = Offset(screen.left + m.screenCut, screen.bottom);
      final b = Offset(screen.left, screen.bottom - m.screenCut);
      final n = Offset(inset, -inset);
      canvas.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy)
          ..lineTo(b.dx + n.dx, b.dy + n.dy)
          ..lineTo(a.dx + n.dx, a.dy + n.dy)
          ..close(),
        p,
      );
    }
    canvas.restore();

    if (!m.hardware) return;

    // Heat sink: thick vertical slots cut into the bottom band. Centered
    // on wide windows, and kept left of the chrome keys.
    final slot = m.compact ? 5.0 : 6.0;
    final gap = m.compact ? 3.0 : 4.0;
    final pitch = slot + gap;
    final sinkH = (m.bottom - edge * 2 - (m.compact ? 16 : 24)).roundToDouble();
    final clearance = pad.right + m.side + 5 * 52 + 4 * 8 + 16;
    final left = (pad.left + m.side).roundToDouble();
    final right = (w - clearance).roundToDouble();
    final room = math.max(0.0, right - left);
    final want = m.compact ? room : math.min(room, math.min(380, w * 0.26));
    final count = want < slot ? 0 : ((want + gap) / pitch).floor();
    if (count < 4) return;
    final sinkW = count * slot + (count - 1) * gap;
    final bandTop = (h - pad.bottom - m.bottom).roundToDouble();
    final y = (bandTop + (m.bottom - edge * 2 - sinkH) / 2).roundToDouble();
    var x = ((w - sinkW) / 2).roundToDouble();
    final maxX = (right - sinkW).roundToDouble();
    if (x > maxX) x = maxX;
    if (x < left) x = left;

    for (var i = 0; i < count; i++) {
      final sx = x + i * pitch;
      canvas.drawRect(
        Rect.fromLTWH(sx, y, slot, sinkH),
        p..color = PixelPalette.void_,
      );
      canvas.drawRect(
        Rect.fromLTWH(sx + slot - 2, y, 2, sinkH),
        p..color = PixelPalette.plum,
      );
    }
  }

  /// A crisp pixel disc: one rect per row.
  static void _disc(Canvas canvas, double cx, double cy, double r, Color c) {
    final p = Paint()
      ..isAntiAlias = false
      ..color = c;
    final path = Path();
    final x0 = cx.roundToDouble();
    final y0 = cy.roundToDouble();
    final rr = r.roundToDouble();
    for (var dy = -rr; dy <= rr; dy++) {
      final half = math.sqrt(math.max(0, rr * rr - dy * dy)).roundToDouble();
      path.addRect(Rect.fromLTWH(x0 - half, y0 + dy, half * 2, 1));
    }
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant DexShellPainter old) =>
      old.pad != pad || old.kind != kind;
}
