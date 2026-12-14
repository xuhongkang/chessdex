import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/theme/app_colors.dart';

/// Quiet objective markers: one small glyph per objective on a square, or a
/// dotted line when a task's squares are a file, rank or diagonal.
///
/// Glyphs are 5×5 sprite pixels (a square is 16), indexed by objective.
const _glyphs = <List<String>>[
  ['X....', 'XX...', 'XXX..', 'XXXX.', 'XXXXX'], // triangle
  ['XXXXX', 'X...X', 'X...X', 'X...X', 'XXXXX'], // hollow square
  ['XX...', 'XX...', 'XX...', 'XXXXX', 'XXXXX'], // L
  ['..X..', '..X..', 'XXXXX', '..X..', '..X..'], // plus
  ['.....', '.XXX.', '.XXX.', '.XXX.', '.....'], // dot
  ['.....', '.....', 'XXXXX', 'XXXXX', '.....'], // bar
  ['..X..', '.XXX.', 'XX.XX', 'X...X', '.....'], // chevron
  ['X...X', '.X.X.', '..X..', '.X.X.', 'X...X'], // cross
  ['X...X', 'X...X', 'X...X', 'XXXXX', '.XXX.'], // cup
  ['..X..', '.XXX.', 'XXXXX', '.XXX.', '..X..'], // diamond
  ['XXXXX', '..X..', '..X..', '..X..', '..X..'], // T
  ['.XXX.', 'X...X', 'X...X', 'X...X', '.XXX.'], // ring
];

const markGlyphSize = 5;
const _markAlpha = 0.85;
const _lineAlpha = 0.5;

Color get markColor => AppColors.accentBlue.withValues(alpha: _markAlpha);

/// Paints glyph [glyph] with its top-left at [at], [px] per sprite pixel.
void paintMarkGlyph(
  Canvas canvas,
  int glyph,
  Offset at,
  double px, {
  Color? color,
}) {
  final rows = _glyphs[glyph % _glyphs.length];
  final paint = Paint()
    ..isAntiAlias = false
    ..color = color ?? markColor;
  for (var y = 0; y < rows.length; y++) {
    for (var x = 0; x < rows[y].length; x++) {
      if (rows[y][x] == 'X') {
        canvas.drawRect(
          Rect.fromLTWH(at.dx + x * px, at.dy + y * px, px, px),
          paint,
        );
      }
    }
  }
}

/// A dotted line between two square centers (drawn under the pieces).
void paintMarkLine(Canvas canvas, Offset from, Offset to, double px) {
  final paint = Paint()
    ..isAntiAlias = false
    ..color = AppColors.accentBlue.withValues(alpha: _lineAlpha);
  final delta = to - from;
  final steps = (delta.distance / (px * 3)).floor();
  for (var i = 0; i <= steps; i++) {
    final c = from + delta * (steps == 0 ? 0 : i / steps);
    canvas.drawRect(Rect.fromCenter(center: c, width: px, height: px), paint);
  }
}

class MarkLine {
  const MarkLine(this.from, this.to, this.glyph);
  final String from;
  final String to;
  final int glyph;
}

/// Where each objective's markers go on the board.
class MarkLayout {
  const MarkLayout({this.points = const {}, this.lines = const []});

  /// Square → glyphs drawn in its bottom-left corner, in order.
  final Map<String, List<int>> points;
  final List<MarkLine> lines;

  static const empty = MarkLayout();

  String get signature => [
    for (final e in points.entries) '${e.key}${e.value.join(',')}',
    for (final l in lines) '${l.from}${l.to}${l.glyph}',
  ].join(';');

  bool get isEmpty => points.isEmpty && lines.isEmpty;
}

/// Lays out tasks' squares: a task whose squares are one or two whole
/// lines (a file, both long diagonals) becomes lines with its glyph at one
/// end; any other task marks each of its squares.
MarkLayout layoutMarks(Iterable<({int glyph, Set<String> squares})> tasks) {
  final points = <String, List<int>>{};
  final lines = <MarkLine>[];
  final seen = <String>{};
  void point(String sq, int glyph) {
    final list = points[sq] ??= [];
    if (!list.contains(glyph)) list.add(glyph);
  }

  for (final t in tasks) {
    if (t.squares.isEmpty) continue;
    final runs = lineRuns(t.squares);
    if (runs == null) {
      for (final sq in t.squares) {
        point(sq, t.glyph);
      }
      continue;
    }
    for (final run in runs) {
      if (!seen.add('${run.first}${run.last}${t.glyph}')) continue;
      lines.add(MarkLine(run.first, run.last, t.glyph));
      point(run.first, t.glyph);
    }
  }
  return MarkLayout(points: points, lines: lines);
}

const _directions = [(0, 1), (1, 0), (1, 1), (1, -1)];

bool _inside(int f, int r) => f >= 0 && f < 8 && r >= 0 && r < 8;

/// One or two whole files, ranks or diagonals (edge to edge, 3+ squares)
/// that cover [squares] exactly; null when the set is not that shape.
List<List<String>>? lineRuns(Set<String> squares) {
  if (squares.length < 3) return null;
  (int, int) at(String sq) => (sq.codeUnitAt(0) - 97, int.parse(sq[1]) - 1);
  String name(int f, int r) => '${String.fromCharCode(97 + f)}${r + 1}';
  bool on(int f, int r) => _inside(f, r) && squares.contains(name(f, r));

  final runs = <List<String>>[];
  for (final (df, dr) in _directions) {
    for (final sq in squares) {
      final (f, r) = at(sq);
      if (on(f - df, r - dr)) continue;
      final run = <String>[];
      var (cf, cr) = (f, r);
      while (on(cf, cr)) {
        run.add(name(cf, cr));
        cf += df;
        cr += dr;
      }
      final edge = !_inside(f - df, r - dr) && !_inside(cf, cr);
      if (run.length >= 3 && edge) runs.add(run);
    }
  }
  for (final a in runs) {
    if (a.length == squares.length) return [a];
  }
  for (var i = 0; i < runs.length; i++) {
    for (var j = i + 1; j < runs.length; j++) {
      final cover = {...runs[i], ...runs[j]};
      if (cover.length == squares.length) return [runs[i], runs[j]];
    }
  }
  return null;
}

/// The glyph on its own (objective cards show it beside the name).
class MarkGlyph extends StatelessWidget {
  const MarkGlyph(this.glyph, {super.key, this.size = 10, this.color});
  final int glyph;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _GlyphPainter(glyph, color),
  );
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.color);
  final int glyph;
  final Color? color;

  @override
  void paint(Canvas canvas, Size size) => paintMarkGlyph(
    canvas,
    glyph,
    Offset.zero,
    size.width / markGlyphSize,
    color: color,
  );

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}
