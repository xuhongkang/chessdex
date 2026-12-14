import 'dart:math' as math;

import 'package:chess/chess.dart' as ch;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/board/board_arrow.dart';
import 'package:chessdex/board/objective_marks.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';

/// Square ↔ pixel mapping with whole-pixel square edges.
class BoardGeometry {
  const BoardGeometry({required this.side, required this.whiteBottom});

  final double side;
  final bool whiteBottom;

  double get square => side / 8;

  /// One sprite pixel (sprites are 16px wide per square).
  double get px => square / 16;

  int fileIndex(String sq) {
    final f = sq.codeUnitAt(0) - 97;
    return whiteBottom ? f : 7 - f;
  }

  int rankIndex(String sq) {
    final r = sq.codeUnitAt(1) - 49;
    return whiteBottom ? 7 - r : r;
  }

  String squareAt(int col, int row) {
    final f = whiteBottom ? col : 7 - col;
    final r = whiteBottom ? 7 - row : row;
    return '${String.fromCharCode(97 + f)}${r + 1}';
  }

  double _edge(int i) => (i * side / 8).roundToDouble();

  Rect cell(int col, int row) =>
      Rect.fromLTRB(_edge(col), _edge(row), _edge(col + 1), _edge(row + 1));

  Rect rectOf(String sq) => cell(fileIndex(sq), rankIndex(sq));

  String? hit(Offset p) {
    if (p.dx < 0 || p.dy < 0 || p.dx >= side || p.dy >= side) return null;
    final col = (p.dx / square).floor().clamp(0, 7);
    final row = (p.dy / square).floor().clamp(0, 7);
    return squareAt(col, row);
  }

  @override
  bool operator ==(Object other) =>
      other is BoardGeometry &&
      other.side == side &&
      other.whiteBottom == whiteBottom;

  @override
  int get hashCode => Object.hash(side, whiteBottom);
}

/// Everything drawn under the pieces.
class BoardMarks {
  const BoardMarks({
    this.lastMove = const {},
    this.selected,
    this.legal = const {},
    this.occupied = const {},
    this.highlights = const {},
    this.keyword = const {},
    this.objective = MarkLayout.empty,
    this.premove = const {},
    this.check,
    this.dragOver,
  });

  final Set<String> lastMove;
  final String? selected;
  final Set<String> legal;
  final Set<String> occupied;
  final Set<String> highlights;
  final Set<String> keyword;

  /// Where the active objectives' quiet markers go.
  final MarkLayout objective;

  /// The queued premove's from and to squares.
  final Set<String> premove;
  final String? check;
  final String? dragOver;

  @override
  bool operator ==(Object other) =>
      other is BoardMarks &&
      setEquals(other.lastMove, lastMove) &&
      other.selected == selected &&
      setEquals(other.legal, legal) &&
      setEquals(other.occupied, occupied) &&
      setEquals(other.highlights, highlights) &&
      setEquals(other.keyword, keyword) &&
      other.objective.signature == objective.signature &&
      setEquals(other.premove, premove) &&
      other.check == check &&
      other.dragOver == dragOver;

  @override
  int get hashCode => Object.hash(
    selected,
    check,
    dragOver,
    legal.length,
    highlights.length,
    keyword.length,
    objective.signature,
    lastMove.length,
    occupied.length,
    premove.length,
  );
}

class SquaresPainter extends CustomPainter {
  SquaresPainter({
    required this.geo,
    required this.marks,
    this.coordinates = true,
  });

  final BoardGeometry geo;
  final BoardMarks marks;
  final bool coordinates;

  static final Map<String, TextPainter> _labels = {};

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = false;
    final px = math.max(1.0, geo.px.roundToDouble());

    for (var row = 0; row < 8; row++) {
      for (var col = 0; col < 8; col++) {
        final sq = geo.squareAt(col, row);
        final r = geo.cell(col, row);
        final light = (col + row).isEven;
        var bg = light ? AppColors.boardLight : AppColors.boardDark;
        if (marks.lastMove.contains(sq)) {
          bg = Color.alphaBlend(AppColors.boardLastMove, bg);
        }
        if (marks.highlights.contains(sq)) {
          bg = Color.alphaBlend(AppColors.highlight, bg);
        }
        if (marks.keyword.contains(sq)) {
          bg = Color.alphaBlend(AppColors.boardKeyword, bg);
        }
        if (marks.premove.contains(sq)) {
          bg = Color.alphaBlend(AppColors.boardPremove, bg);
        }
        if (marks.check == sq) {
          bg = Color.alphaBlend(AppColors.boardCheck, bg);
        }
        canvas.drawRect(r, paint..color = bg);

        // Tile bevel: 1 sprite-pixel light top edge, dark bottom edge.
        canvas.drawRect(
          Rect.fromLTWH(r.left, r.top, r.width, px),
          paint..color = Colors.white.withValues(alpha: light ? 0.18 : 0.08),
        );
        canvas.drawRect(
          Rect.fromLTWH(r.left, r.bottom - px, r.width, px),
          paint..color = Colors.black.withValues(alpha: 0.10),
        );

        if (marks.selected == sq) {
          _frame(canvas, r, px * 2, AppColors.accent);
        }
        if (marks.dragOver == sq) {
          _frame(canvas, r, px * 2, PixelPalette.white);
        }
        if (marks.legal.contains(sq)) {
          if (marks.occupied.contains(sq)) {
            _corners(
              canvas,
              r,
              px,
              AppColors.boardLegal.withValues(alpha: 0.75),
            );
          } else {
            final d = (r.width * 0.25 / px).round() * px;
            canvas.drawRect(
              Rect.fromCenter(center: r.center, width: d, height: d),
              paint..color = AppColors.boardLegal,
            );
          }
        }
      }
    }
    _objectiveMarks(canvas, px);
    if (coordinates) _coords(canvas);
  }

  void _objectiveMarks(Canvas canvas, double px) {
    final layout = marks.objective;
    for (final l in layout.lines) {
      paintMarkLine(
        canvas,
        geo.rectOf(l.from).center,
        geo.rectOf(l.to).center,
        px,
      );
    }
    const step = markGlyphSize + 1;
    for (final MapEntry(key: sq, value: glyphs) in layout.points.entries) {
      final r = geo.rectOf(sq);
      for (final (i, g) in glyphs.indexed) {
        paintMarkGlyph(
          canvas,
          g,
          Offset(
            r.left + px * (1 + (i % 2) * step),
            r.bottom - px * (1 + markGlyphSize + (i ~/ 2) * step),
          ),
          px,
        );
      }
    }
  }

  void _frame(Canvas canvas, Rect r, double t, Color color) {
    final inner = pxNotchedRect(r.deflate(t), t);
    final outer = pxNotchedRect(r, t);
    canvas.drawPath(
      Path.combine(PathOperation.difference, outer, inner),
      Paint()
        ..isAntiAlias = false
        ..color = color,
    );
  }

  void _corners(Canvas canvas, Rect r, double px, Color color) {
    final paint = Paint()
      ..isAntiAlias = false
      ..color = color;
    final len = px * 5;
    final t = px * 2;
    for (final c in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
      final sx = c.dx == r.left ? 1.0 : -1.0;
      final sy = c.dy == r.top ? 1.0 : -1.0;
      canvas.drawRect(Rect.fromPoints(c, c + Offset(sx * len, sy * t)), paint);
      canvas.drawRect(Rect.fromPoints(c, c + Offset(sx * t, sy * len)), paint);
    }
  }

  void _coords(Canvas canvas) {
    final size = geo.square >= 96 ? 16.0 : 8.0;
    for (var i = 0; i < 8; i++) {
      final rankSq = geo.squareAt(0, i);
      final r = geo.cell(0, i);
      _label(
        canvas,
        rankSq[1],
        size,
        (i).isEven,
        r.topLeft + Offset(geo.px * 2, geo.px),
      );
      final fileSq = geo.squareAt(i, 7);
      final f = geo.cell(i, 7);
      final tp = _painter(fileSq[0], size, (i + 7).isEven);
      tp.paint(
        canvas,
        f.bottomRight - Offset(tp.width + geo.px * 2, tp.height + geo.px),
      );
    }
  }

  void _label(
    Canvas canvas,
    String text,
    double size,
    bool onLight,
    Offset at,
  ) {
    _painter(text, size, onLight).paint(canvas, at);
  }

  TextPainter _painter(String text, double size, bool onLight) {
    final key = '$text|$size|$onLight';
    return _labels.putIfAbsent(key, () {
      return TextPainter(
        text: TextSpan(
          text: text,
          style: AppType.mono(
            size: size,
            height: 1,
            color: onLight ? AppColors.boardDark : AppColors.boardLight,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    });
  }

  @override
  bool shouldRepaint(covariant SquaresPainter old) =>
      old.geo != geo || old.marks != marks || old.coordinates != coordinates;
}

/// Squares with a piece on them, for [ArrowPainter.occupied].
Set<String> occupiedSquares(ch.Chess board) => {
  for (final f in 'abcdefgh'.split(''))
    for (var r = 1; r <= 8; r++)
      if (board.get('$f$r') != null) '$f$r',
};

/// Thick, hard-edged analysis arrows.
/// Arrows drawn on the sprite pixel grid (16 cells a square), so they read
/// as part of the pixel art: stepped edges, a one-cell ink outline and a
/// darker bottom lip. Knight jumps bend into an L.
class ArrowPainter extends CustomPainter {
  ArrowPainter({
    required this.geo,
    required this.arrows,
    this.preview,
    this.occupied = const {},
  });

  final BoardGeometry geo;
  final List<BoardArrow> arrows;
  final BoardArrow? preview;

  /// Squares with a piece on them. Knight arrows bend around these so the
  /// L does not hide a piece.
  final Set<String> occupied;

  /// Squares a knight arrow crosses on the way to its corner, going along
  /// files first or ranks first.
  static List<String> _legSquares(String from, String to, bool fileFirst) {
    final f0 = from.codeUnitAt(0), r0 = int.parse(from[1]);
    final f1 = to.codeUnitAt(0), r1 = int.parse(to[1]);
    String sq(int f, int r) => '${String.fromCharCode(f)}$r';
    final out = <String>[];
    if (fileFirst) {
      for (var f = f0; f != f1; f += (f1 - f0).sign) {
        if (f != f0) out.add(sq(f, r0));
      }
      for (var r = r0; r != r1; r += (r1 - r0).sign) {
        out.add(sq(f1, r));
      }
    } else {
      for (var r = r0; r != r1; r += (r1 - r0).sign) {
        if (r != r0) out.add(sq(f0, r));
      }
      for (var f = f0; f != f1; f += (f1 - f0).sign) {
        out.add(sq(f, r1));
      }
    }
    return out;
  }

  /// Long leg first, unless the short-leg-first L crosses fewer pieces.
  bool _bendAlongFilesFirst(BoardArrow a) {
    final longIsFiles =
        (a.to.codeUnitAt(0) - a.from.codeUnitAt(0)).abs() >
        (int.parse(a.to[1]) - int.parse(a.from[1])).abs();
    int hits(bool fileFirst) =>
        _legSquares(a.from, a.to, fileFirst).where(occupied.contains).length;
    return hits(!longIsFiles) < hits(longIsFiles) ? !longIsFiles : longIsFiles;
  }

  static const _grid = 16;

  /// Cells covered by the arrow, keyed `row * 1024 + col`.
  Set<int> _cells(BoardArrow a) {
    final sq = geo.square;
    final from = geo.rectOf(a.from).center;
    final to = geo.rectOf(a.to).center;
    final df = (to.dx - from.dx).abs() / sq;
    final dr = (to.dy - from.dy).abs() / sq;
    final knight =
        (df.round() == 1 && dr.round() == 2) ||
        (df.round() == 2 && dr.round() == 1);
    final shapes = <Path>[];
    if (knight) {
      final corner = _bendAlongFilesFirst(a)
          ? Offset(to.dx, from.dy)
          : Offset(from.dx, to.dy);
      shapes
        ..add(_shaft(from, corner, sq, startInset: 0.2, endOverlap: true))
        ..add(_arrow(corner, to, sq, startInset: 0));
    } else {
      shapes.add(_arrow(from, to, sq, startInset: 0.2));
    }
    final u = sq / _grid;
    final out = <int>{};
    for (final path in shapes) {
      final b = path.getBounds();
      final c0 = (b.left / u).floor();
      final c1 = (b.right / u).ceil();
      final r0 = (b.top / u).floor();
      final r1 = (b.bottom / u).ceil();
      for (var r = r0; r <= r1; r++) {
        for (var c = c0; c <= c1; c++) {
          if (path.contains(Offset((c + 0.5) * u, (r + 0.5) * u))) {
            out.add(r * 1024 + c);
          }
        }
      }
    }
    return out;
  }

  static Path _shaft(
    Offset from,
    Offset to,
    double sq, {
    required double startInset,
    bool endOverlap = false,
  }) {
    final delta = to - from;
    final length = delta.distance;
    if (length < 1) return Path();
    final dir = delta / length;
    final ortho = Offset(-dir.dy, dir.dx);
    final half = sq * 0.1;
    final start = from + dir * (sq * startInset);
    final end = endOverlap ? to + dir * half : to;
    return Path()
      ..moveTo((start + ortho * half).dx, (start + ortho * half).dy)
      ..lineTo((end + ortho * half).dx, (end + ortho * half).dy)
      ..lineTo((end - ortho * half).dx, (end - ortho * half).dy)
      ..lineTo((start - ortho * half).dx, (start - ortho * half).dy)
      ..close();
  }

  static Path _arrow(
    Offset from,
    Offset to,
    double sq, {
    required double startInset,
  }) {
    final delta = to - from;
    final length = delta.distance;
    if (length < 1) return Path();
    final dir = delta / length;
    final ortho = Offset(-dir.dy, dir.dx);
    final tip = to - dir * (sq * 0.12);
    final shaftHalf = sq * 0.1;
    final headLen = math.min(sq * 0.4, (tip - from).distance * 0.5);
    final headHalf = sq * 0.3;
    final shaftEnd = tip - dir * headLen;
    final start = from + dir * (sq * startInset);
    Offset p(Offset base, double side) => base + ortho * side;
    final pts = [
      p(start, shaftHalf),
      p(shaftEnd, shaftHalf),
      p(shaftEnd, headHalf),
      tip,
      p(shaftEnd, -headHalf),
      p(shaftEnd, -shaftHalf),
      p(start, -shaftHalf),
    ];
    return Path()..addPolygon(pts, true);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final u = geo.square / _grid;
    final paint = Paint()..isAntiAlias = false;
    Rect cell(int key) {
      final r = key ~/ 1024;
      final c = key % 1024;
      return Rect.fromLTRB(
        (c * u).floorToDouble(),
        (r * u).floorToDouble(),
        ((c + 1) * u).floorToDouble(),
        ((r + 1) * u).floorToDouble(),
      );
    }

    void draw(BoardArrow a, double alpha) {
      if (a.from == a.to) return;
      final fill = _cells(a);
      final ring = <int>{
        for (final k in fill)
          for (final d in const [-1025, -1024, -1023, -1, 1, 1023, 1024, 1025])
            if (!fill.contains(k + d)) k + d,
      };
      final base = a.color ?? AppColors.arrow;
      paint.color = PixelPalette.ink.withValues(alpha: 0.85 * alpha);
      for (final k in ring) {
        canvas.drawRect(cell(k), paint);
      }
      final lip = Color.lerp(base, PixelPalette.ink, 0.35)!;
      for (final k in fill) {
        final bottom = !fill.contains(k + 1024);
        paint.color = _tone(
          bottom ? lip.withValues(alpha: base.a) : base,
          alpha,
        );
        canvas.drawRect(cell(k), paint);
      }
    }

    for (final a in arrows) {
      draw(a, 1);
    }
    if (preview != null) draw(preview!, 0.5);
  }

  static Color _tone(Color c, double alpha) => c.withValues(alpha: c.a * alpha);

  @override
  bool shouldRepaint(covariant ArrowPainter old) =>
      old.geo != geo ||
      !listEquals(old.arrows, arrows) ||
      !setEquals(old.occupied, occupied) ||
      old.preview?.from != preview?.from ||
      old.preview?.to != preview?.to;
}

enum BoardFxKind { poof, check, sparkle, sweep, target, land, flash, ring }

class BoardFx {
  BoardFx(
    this.kind,
    this.start, {
    this.square,
    this.color = PixelPalette.white,
    this.strength = 1,
  });

  final BoardFxKind kind;

  /// May be ahead of the clock: the effect waits for a piece to land.
  final Duration start;
  final String? square;
  final Color color;

  /// How heavy a landing is (a pawn taps, a king thumps).
  final double strength;

  Duration get life => switch (kind) {
    BoardFxKind.poof => const Duration(milliseconds: 360),
    BoardFxKind.check => const Duration(milliseconds: 600),
    BoardFxKind.sparkle => const Duration(milliseconds: 600),
    BoardFxKind.sweep => const Duration(milliseconds: 800),
    BoardFxKind.target => const Duration(milliseconds: 1600),
    BoardFxKind.land => const Duration(milliseconds: 220),
    BoardFxKind.flash => const Duration(milliseconds: 180),
    BoardFxKind.ring => const Duration(milliseconds: 340),
  };

  /// 0..1, quantized to sprite frames.
  double progress(Duration now, {int frames = 8}) {
    final t = ((now - start).inMicroseconds / life.inMicroseconds).clamp(
      0.0,
      1.0,
    );
    return (t * frames).floor() / frames;
  }

  bool alive(Duration now) => now - start < life;
}

/// Transient pixel effects; repaints from [clock] only while effects live.
class FxPainter extends CustomPainter {
  FxPainter({required this.geo, required this.effects, required this.clock})
    : super(repaint: clock);

  final BoardGeometry geo;
  final List<BoardFx> effects;
  final ValueListenable<Duration> clock;

  @override
  void paint(Canvas canvas, Size size) {
    final now = clock.value;
    final paint = Paint()..isAntiAlias = false;
    final px = math.max(1.0, geo.px.roundToDouble());
    for (final fx in effects) {
      if (now < fx.start || !fx.alive(now)) continue;
      switch (fx.kind) {
        case BoardFxKind.land:
          _land(canvas, paint, fx, now, px);
        case BoardFxKind.flash:
          _flash(canvas, paint, fx, now);
        case BoardFxKind.ring:
          _ring(canvas, paint, fx, now, px);
        case BoardFxKind.poof:
          _poof(canvas, paint, fx, now, px);
        case BoardFxKind.check:
          _check(canvas, paint, fx, now, px);
        case BoardFxKind.sparkle:
          _sparkle(canvas, paint, fx, now, px);
        case BoardFxKind.sweep:
          _sweep(canvas, paint, fx, now);
        case BoardFxKind.target:
          _target(canvas, paint, fx, now, px);
      }
    }
  }

  /// Dust kicked out from under a piece as it lands: a few pixels spread
  /// along the bottom of the square, more for heavier pieces.
  void _land(Canvas canvas, Paint paint, BoardFx fx, Duration now, double px) {
    final r = geo.rectOf(fx.square!);
    final p = fx.progress(now, frames: 5);
    final puffs = fx.strength >= 1 ? 3 : 2;
    final s = (px * (fx.strength >= 1 ? 2 : 1)).roundToDouble();
    final y = r.bottom - r.height * (0.12 + 0.1 * p);
    paint.color = fx.color.withValues(alpha: 0.75 * (1 - p));
    for (final side in const [-1.0, 1.0]) {
      for (var i = 0; i < puffs; i++) {
        final out = r.width * (0.18 + 0.12 * i + 0.22 * p * fx.strength);
        final o = Offset(r.center.dx + side * out, y - i * px);
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset((o.dx / px).round() * px, (o.dy / px).round() * px),
            width: s,
            height: s,
          ),
          paint,
        );
      }
    }
  }

  /// A capture's hit: the square blinks bright for a couple of frames.
  void _flash(Canvas canvas, Paint paint, BoardFx fx, Duration now) {
    final p = fx.progress(now, frames: 3);
    canvas.drawRect(
      geo.rectOf(fx.square!),
      paint..color = fx.color.withValues(alpha: 0.45 * (1 - p)),
    );
  }

  /// An outline closing in on the square (castling's king and rook).
  void _ring(Canvas canvas, Paint paint, BoardFx fx, Duration now, double px) {
    final r = geo.rectOf(fx.square!);
    final p = fx.progress(now, frames: 6);
    final grow = ((r.width * 0.28 * (1 - p)) / px).round() * px;
    final box = r.inflate(grow);
    final t = px * 2;
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        pxNotchedRect(box, t),
        pxNotchedRect(box.deflate(t), t),
      ),
      paint..color = fx.color.withValues(alpha: 1 - p * 0.7),
    );
  }

  void _poof(Canvas canvas, Paint paint, BoardFx fx, Duration now, double px) {
    final r = geo.rectOf(fx.square!);
    final p = fx.progress(now, frames: 6);
    final c = r.center;
    final dist = r.width * (0.12 + 0.5 * p);
    final s = (px * 3 * (1 - p)).roundToDouble().clamp(px, px * 3);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 + (i.isOdd ? 0.2 : 0);
      final d = dist * (i.isOdd ? 0.75 : 1);
      final o = c + Offset(math.cos(a) * d, math.sin(a) * d);
      final snapped = Offset(
        (o.dx / px).round() * px,
        (o.dy / px).round() * px,
      );
      canvas.drawRect(
        Rect.fromCenter(center: snapped, width: s, height: s),
        paint
          ..color = (i.isEven ? fx.color : PixelPalette.ink).withValues(
            alpha: 1 - p * 0.6,
          ),
      );
    }
    final ring = r.deflate(r.width * (0.35 - 0.35 * p));
    final t = px * 2;
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        pxNotchedRect(ring, t),
        pxNotchedRect(ring.deflate(t), t),
      ),
      paint..color = PixelPalette.white.withValues(alpha: 0.8 * (1 - p)),
    );
  }

  void _check(Canvas canvas, Paint paint, BoardFx fx, Duration now, double px) {
    final frame = (fx.progress(now, frames: 6) * 6).floor();
    if (frame.isOdd) return;
    final r = geo.rectOf(fx.square!);
    canvas.drawRect(r, paint..color = PixelPalette.red.withValues(alpha: 0.55));
    final t = px * 2;
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        pxNotchedRect(r, t),
        pxNotchedRect(r.deflate(t), t),
      ),
      paint..color = PixelPalette.coin,
    );
  }

  void _sparkle(
    Canvas canvas,
    Paint paint,
    BoardFx fx,
    Duration now,
    double px,
  ) {
    final r = geo.rectOf(fx.square!);
    final frame = (fx.progress(now, frames: 6) * 6).floor();
    const spots = [
      Offset(0.15, 0.2),
      Offset(0.85, 0.15),
      Offset(0.2, 0.85),
      Offset(0.8, 0.8),
    ];
    for (var i = 0; i < spots.length; i++) {
      final big = (frame + i).isEven;
      final arm = px * (big ? 3 : 1);
      final c =
          r.topLeft + Offset(spots[i].dx * r.width, spots[i].dy * r.height);
      paint.color = i.isEven ? PixelPalette.coin : PixelPalette.white;
      canvas.drawRect(
        Rect.fromCenter(center: c, width: px, height: arm * 2 + px),
        paint,
      );
      canvas.drawRect(
        Rect.fromCenter(center: c, width: arm * 2 + px, height: px),
        paint,
      );
    }
  }

  /// Lock-on reticle: corner brackets close in on the square, then blink.
  void _target(
    Canvas canvas,
    Paint paint,
    BoardFx fx,
    Duration now,
    double px,
  ) {
    const frames = 16;
    final p = fx.progress(now, frames: frames);
    final frame = (p * frames).floor();
    if (p > 0.4 && frame.isOdd) return;
    final r = geo.rectOf(fx.square!);
    final close = (p / 0.4).clamp(0.0, 1.0);
    final gap = ((r.width * 0.3 * (1 - close)) / px).round() * px;
    final box = r.inflate(gap).deflate(px);
    final t = px * 2;
    final arm = (r.width * 0.3 / px).round() * px;
    paint.color = fx.color.withValues(alpha: p > 0.85 ? 0.5 : 1);
    canvas.drawRect(
      r,
      Paint()..color = fx.color.withValues(alpha: 0.18 * close),
    );
    for (final (cx, cy) in const [(0, 0), (1, 0), (0, 1), (1, 1)]) {
      final x = cx == 0 ? box.left : box.right - t;
      final y = cy == 0 ? box.top : box.bottom - t;
      final ax = cx == 0 ? box.left : box.right - arm;
      final ay = cy == 0 ? box.top : box.bottom - arm;
      canvas.drawRect(Rect.fromLTWH(ax, y, arm, t), paint);
      canvas.drawRect(Rect.fromLTWH(x, ay, t, arm), paint);
    }
  }

  void _sweep(Canvas canvas, Paint paint, BoardFx fx, Duration now) {
    final p = fx.progress(now, frames: 16);
    final block = geo.square / 4;
    final front = p * 2.4 - 0.2; // band travels top → bottom, past the edge
    final path = Path();
    for (var by = 0; by < 32; by++) {
      final y = by / 32;
      final dist = (y - front).abs();
      if (dist > 0.18) continue;
      final dense = dist < 0.07;
      for (var bx = 0; bx < 32; bx++) {
        if (!dense && (bx + by).isOdd) continue;
        path.addRect(Rect.fromLTWH(bx * block, by * block, block, block));
      }
    }
    canvas.drawPath(
      path,
      paint..color = PixelPalette.ink.withValues(alpha: 0.55),
    );
  }

  @override
  bool shouldRepaint(covariant FxPainter old) =>
      old.geo != geo || old.effects != effects;
}
