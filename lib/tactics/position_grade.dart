import 'package:chessdex/i18n/i18n.dart';

/// Letter grade from one side's point of view: of a position on a pawn
/// scale, or of the player's running accuracy.
enum PositionGrade {
  sPlus('S+', 'Crushing'),
  s('S', 'Winning'),
  aPlus('A+', 'Clearly better'),
  a('A', 'Better'),
  b('B', 'Even'),
  c('C', 'Slightly worse'),
  d('D', 'Worse'),
  dMinus('D-', 'Losing'),
  f('F', 'Lost');

  const PositionGrade(this.letter, this.en);
  final String letter;

  /// English description, for prompts.
  final String en;

  String get label => switch (this) {
    sPlus => tr('Crushing'),
    s => tr('Winning'),
    aPlus => tr('Clearly better'),
    a => tr('Better'),
    b => tr('Even'),
    c => tr('Slightly worse'),
    d => tr('Worse'),
    dMinus => tr('Losing'),
    f => tr('Lost'),
  };

  /// [cp] is from the graded side (positive = good for them).
  static PositionGrade fromCentipawns(int cp) {
    if (cp >= 500) return sPlus;
    if (cp >= 250) return s;
    if (cp >= 150) return aPlus;
    if (cp >= 50) return a;
    if (cp > -50) return b;
    if (cp > -150) return c;
    if (cp > -250) return d;
    if (cp > -500) return dMinus;
    return f;
  }

  /// Letter for a running accuracy (0–100); a game starts at 75, a B.
  static PositionGrade fromAccuracy(double score) {
    if (score >= 97) return sPlus;
    if (score >= 92) return s;
    if (score >= 86) return aPlus;
    if (score >= 80) return a;
    if (score >= 70) return b;
    if (score >= 60) return c;
    if (score >= 50) return d;
    if (score >= 40) return dMinus;
    return f;
  }

  bool get winning => this == sPlus || this == s;
  bool get losing => this == dMinus || this == f;
}
