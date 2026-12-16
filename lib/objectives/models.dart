// Opening tags and book plans read from the opening assets.
// i18n: content

import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/i18n/notation.dart';
import 'package:chessdex/i18n/opening_names.dart';

enum OpeningTag {
  gambit,
  aggressive,
  trappy,
  solid,
  positional,
  counterGambit,
  kingSafetyCritical,
  openGame,
  closed,
  semiOpen;

  static OpeningTag? tryParse(String raw) {
    final key = raw.trim().toLowerCase().replaceAll('-', '_');
    return switch (key) {
      'gambit' => OpeningTag.gambit,
      'aggressive' => OpeningTag.aggressive,
      'trappy' => OpeningTag.trappy,
      'solid' => OpeningTag.solid,
      'positional' => OpeningTag.positional,
      'counter_gambit' || 'countergambit' => OpeningTag.counterGambit,
      'king_safety_critical' || 'kingsafety' => OpeningTag.kingSafetyCritical,
      'open_game' || 'open' => OpeningTag.openGame,
      'closed' => OpeningTag.closed,
      'semi_open' || 'semiopen' => OpeningTag.semiOpen,
      _ => null,
    };
  }

  String get wire => switch (this) {
    OpeningTag.gambit => 'gambit',
    OpeningTag.aggressive => 'aggressive',
    OpeningTag.trappy => 'trappy',
    OpeningTag.solid => 'solid',
    OpeningTag.positional => 'positional',
    OpeningTag.counterGambit => 'counter_gambit',
    OpeningTag.kingSafetyCritical => 'king_safety_critical',
    OpeningTag.openGame => 'open_game',
    OpeningTag.closed => 'closed',
    OpeningTag.semiOpen => 'semi_open',
  };
}

/// What a side should be doing, given the opening it is in.
enum OpeningPlan {
  aggro,
  defend,
  counter,
  center,
  maneuver;

  static OpeningPlan? tryParse(String raw) =>
      OpeningPlan.values.where((p) => p.name == raw).firstOrNull;

  String get label => tr(_label);

  String get _label => switch (this) {
    OpeningPlan.aggro => 'Aggro',
    OpeningPlan.defend => 'Defend',
    OpeningPlan.counter => 'Counter',
    OpeningPlan.center => 'Center',
    OpeningPlan.maneuver => 'Maneuver',
  };

  String get blurb => tr(_blurb);

  String get _blurb => switch (this) {
    OpeningPlan.aggro =>
      'Develop fast and attack before the opponent consolidates.',
    OpeningPlan.defend =>
      'Consolidate: king safety first, finish development, trade attackers.',
    OpeningPlan.counter =>
      'Let them come, then hit back in the center or on the other wing.',
    OpeningPlan.center => 'Classical play: occupy the center, develop, castle.',
    OpeningPlan.maneuver =>
      'Slow play: improve pieces and prepare the right pawn break.',
  };
}

/// Book tagging for one position (see tool/gen_opening_tags.py).
class PlanInfo {
  const PlanInfo({
    required this.white,
    required this.black,
    required this.structure,
    required this.why,
    this.tags = const [],
  });

  final OpeningPlan white;
  final OpeningPlan black;

  /// open | semi | closed
  final String structure;

  /// Reason code, e.g. `gambit_accepted_w`, `countergambit_b`, `family_dutch`.
  final String why;
  final List<OpeningTag> tags;

  OpeningPlan forSide(bool white) => white ? this.white : black;

  /// One-line explanation from the player's side.
  String explain(bool playerIsWhite) {
    final parts = why.split('_');
    final kind = parts.length > 1
        ? parts.sublist(0, parts.length - 1).join('_')
        : why;
    final mine = parts.last == (playerIsWhite ? 'w' : 'b');
    return switch (kind) {
      'gambit_accepted' =>
        mine
            ? tr('You gave material for time. Attack before they consolidate.')
            : tr(
                'You are up material but behind in development. Castle, '
                'develop, and give it back if needed.',
              ),
      'gambit_offered' =>
        mine
            ? tr(
                'You offered material. If it is taken, play fast and go for '
                'the king.',
              )
            : tr(
                'A gambit is on the table: take it and hold on, or decline '
                'and fight for the center.',
              ),
      'gambit_declined' => tr(
        'The gambit was declined. Now it is a fight for the center.',
      ),
      'countergambit' =>
        mine
            ? tr('You hit back instead of defending. Keep the initiative.')
            : tr(
                'They hit back with a counter-gambit. You are on defense '
                'now: secure the center and your king.',
              ),
      'attack' =>
        mine
            ? tr('This line is an attack. Open lines toward their king.')
            : tr(
                'You are facing a known attack. Shore up the king and trade '
                'attackers.',
              ),
      _ => forSide(playerIsWhite).blurb,
    };
  }
}

enum TrapSeverity { avoid, warn }

class OpeningTrap {
  const OpeningTrap({
    required this.forSide,
    required this.rationale,
    required this.severity,
    this.name = '',
  });

  /// The side the trap threatens: white | black | either
  final String forSide;
  final String rationale;
  final TrapSeverity severity;

  /// Known name (Legal's Mate, Elephant Trap…); empty for overlay warnings.
  final String name;

  /// [rationale] in the reader's language and piece letters.
  String get shownRationale =>
      rationale.isEmpty ? '' : Notation.line(tr(rationale));

  /// [name] in the reader's language.
  String get shownName => name.isEmpty ? '' : OpeningNames.display(name);

  factory OpeningTrap.fromJson(Map<String, dynamic> json) {
    final sev = (json['severity'] as String?)?.toLowerCase() == 'warn'
        ? TrapSeverity.warn
        : TrapSeverity.avoid;
    return OpeningTrap(
      forSide: (json['for'] as String?) ?? 'either',
      rationale: (json['rationale'] as String?) ?? '',
      severity: sev,
    );
  }

  Map<String, dynamic> toJson() => {
    'for': forSide,
    'rationale': rationale,
    'severity': severity == TrapSeverity.warn ? 'warn' : 'avoid',
  };
}

enum PositionCharacter { unknown, open, closed, semiOpen }
