// Objectives are what the player trains: fundamentals, pressure, control
// and counter. Each one looks at the board through a few lenses (attacking,
// maneuvering, defending, ...) that change with the stage of the game. A
// lens reads the board (and the player's one-click quick checks) into a
// branch, and each branch arms a few live tasks that complete, re-arm and
// hand over to each other as the game moves. IDs here are persisted (store,
// coach sets): rename with care.
// i18n: content

import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/i18n/i18n.dart';

/// What the player trains. Coaches carry one, two or three.
enum Objective {
  fundamentals,
  pressure,
  control,
  counter;

  /// By name, including the objectives of older saves.
  static Objective? byName(String? name) => switch (name) {
    'fundamentals' || 'pieceSafety' || 'blunderCheck' => fundamentals,
    'pressure' ||
    'attacking' ||
    'initiative' ||
    'space' ||
    'advantage' => pressure,
    'control' ||
    'maneuvering' ||
    'coordination' ||
    'pawnStructure' ||
    'endgame' => control,
    'counter' || 'defending' || 'counterplay' => counter,
    _ => null,
  };

  String get label => tr(_label);

  String get _label => switch (this) {
    Objective.fundamentals => 'Fundamentals',
    Objective.pressure => 'Pressure',
    Objective.control => 'Control',
    Objective.counter => 'Counter',
  };

  /// One-word chip text (always fits on one line).
  String get chip => label.toUpperCase();

  /// The question the objective keeps asking.
  String get question => tr(_question);

  String get _question => switch (this) {
    Objective.fundamentals => 'Is it safe?',
    Objective.pressure => 'Where are their weaknesses?',
    Objective.control => 'Which piece is worst?',
    Objective.counter => 'What do they want?',
  };

  /// Who taught [question]: Heisman's safety check, and Aagaard's three
  /// questions (weaknesses, the worst piece, the opponent's idea).
  String get questionBy => tr(_questionBy);

  String get _questionBy => switch (this) {
    Objective.fundamentals => 'Heisman',
    _ => 'Aagaard',
  };

  /// [question] with its author, as shown in the lobby and Database.
  String get credited =>
      tr('{question} ({name})', {'question': question, 'name': questionBy});

  String get blurb => tr(_blurb);

  String get _blurb => switch (this) {
    Objective.fundamentals =>
      'Safe moves, quick development, a sheltered king, the basic mates.',
    Objective.pressure =>
      'Make them answer your threats: attacks, initiative, space, targets.',
    Objective.control =>
      'Own the squares and improve your pieces: structure, outposts, files.',
    Objective.counter =>
      'Read their plan and turn it against them: prophylaxis, traps, '
          'counterattacks.',
  };

  /// The idea behind it, for the Database.
  String get theory => tr(_theory);

  String get _theory => switch (this) {
    Objective.fundamentals =>
      'The rules every plan stands on, kept simple and strict. Before every '
          'move check what it allows: their checks, captures and threats '
          '(Heisman\'s "is it safe?"). Develop the knights and bishops with '
          'one move each, castle, and keep the queen home. In the endgame '
          'the king walks to the center, the passed pawn goes forward, and a '
          'lone king gets mated by technique, without stalemate.',
    Objective.pressure =>
      'Make the moves they must answer, and keep asking Aagaard\'s first '
          'question: where are their weaknesses? In the opening that is a lead in '
          'development aimed at a king still in the center. In the '
          'middlegame it is an attack (more attackers than defenders, a '
          'route in, a mating net once the king is in the open), the '
          'initiative, space, and targets: weak pawns, holes, the 7th rank. '
          'In the endgame it is a passed pawn, a king cut off, and a second '
          'weakness (Shereshevsky\'s principle of two weaknesses), without '
          'hurrying into a drawing trap.',
    Objective.control =>
      'Own the squares and improve your pieces. Read the pawn structure, '
          'then put every piece where it works: bishops on open diagonals, '
          'knights on outposts, rooks on open files, all of them guarding '
          'each other. Aagaard\'s question every quiet move: which piece is '
          'worst, and where does it belong? In the endgame the king is a '
          'fighting piece (Fine): centralize it, take the opposition, reach the key '
          'squares, and set your pawns by your bishop.',
    Objective.counter =>
      'See the game from their side (Aagaard and Dvoretsky: what does my '
          'opponent want?). Stop their freeing break, close the squares they aim at, '
          'trade their best attacker, and answer a wing attack in the '
          'center. Their flaws are your chances: lost tempi, a king stuck in '
          'the center, loose pieces, weak pawns, a trap they walk into. In '
          'the endgame keep their king out, blockade their passer, and when '
          'worse, build the fortress.',
  };

  /// Quick-check spacing in plies.
  int get everyPlies => switch (this) {
    Objective.fundamentals => 6,
    _ => 8,
  };

  /// The lenses this objective uses in [phase], first one leading.
  List<LensUse> lenses(GamePhase phase) => switch ((this, phase)) {
    (Objective.fundamentals, GamePhase.opening) => const [
      LensUse(Lens.fundamentals),
      LensUse(Lens.pieceSafety),
    ],
    (Objective.fundamentals, GamePhase.middlegame) => const [
      LensUse(Lens.pieceSafety),
      LensUse(Lens.fundamentals),
    ],
    (Objective.fundamentals, GamePhase.endgame) => const [
      LensUse(Lens.endgame, pin: 'mate'),
      LensUse(Lens.pieceSafety),
      LensUse(Lens.fundamentals),
    ],
    (Objective.pressure, GamePhase.opening) => const [
      LensUse(Lens.initiative),
      LensUse(Lens.attacking),
    ],
    (Objective.pressure, GamePhase.middlegame) => const [
      LensUse(Lens.attacking),
      LensUse(Lens.initiative),
      LensUse(Lens.space),
    ],
    (Objective.pressure, GamePhase.endgame) => const [
      LensUse(Lens.endgame, pin: 'winning'),
      LensUse(Lens.advantage),
    ],
    (Objective.control, GamePhase.opening) => const [
      LensUse(Lens.maneuvering),
      LensUse(Lens.coordination),
    ],
    (Objective.control, GamePhase.middlegame) => const [
      LensUse(Lens.maneuvering),
      LensUse(Lens.coordination),
      LensUse(Lens.pawnStructure),
    ],
    (Objective.control, GamePhase.endgame) => const [
      LensUse(Lens.endgame, pin: 'level'),
      LensUse(Lens.maneuvering),
      LensUse(Lens.pawnStructure),
    ],
    (Objective.counter, GamePhase.opening) => const [LensUse(Lens.counterplay)],
    (Objective.counter, GamePhase.middlegame) => const [
      LensUse(Lens.defending),
      LensUse(Lens.counterplay),
    ],
    (Objective.counter, GamePhase.endgame) => const [
      LensUse(Lens.endgame, pin: 'holding'),
      LensUse(Lens.counterplay),
    ],
  };

  /// Every lens this objective uses in some stage, in first-use order.
  List<Lens> get allLenses => {
    for (final p in GamePhase.values)
      for (final u in lenses(p)) u.lens,
  }.toList();
}

/// One lens an objective looks through. [pin] fixes the lens's branch (the
/// endgame lens shows a different side of the ending to each objective).
class LensUse {
  const LensUse(this.lens, {this.pin});
  final Lens lens;
  final String? pin;
}

/// One angle on the board that objectives are built from (the old
/// objectives: attacking, maneuvering, defending, ...).
enum Lens {
  fundamentals,
  pieceSafety,
  maneuvering,
  coordination,
  space,
  pawnStructure,
  initiative,
  attacking,
  defending,
  advantage,
  endgame,
  counterplay;

  static Lens? byName(String? name) =>
      values.where((c) => c.name == name).firstOrNull;

  String get label => tr(_label);

  String get _label => switch (this) {
    Lens.fundamentals => 'Fundamentals',
    Lens.pieceSafety => 'Piece safety',
    Lens.maneuvering => 'Maneuvering',
    Lens.coordination => 'Coordination',
    Lens.space => 'Space & squares',
    Lens.pawnStructure => 'Pawn structure',
    Lens.initiative => 'Initiative',
    Lens.attacking => 'Attacking',
    Lens.defending => 'Defending',
    Lens.advantage => 'Converting',
    Lens.endgame => 'Endgame',
    Lens.counterplay => 'Counterplay',
  };

  /// One-word chip text (always fits on one line).
  String get chip => tr(_chip);

  String get _chip => switch (this) {
    Lens.fundamentals => 'FUNDAMENTALS',
    Lens.pieceSafety => 'PIECE SAFETY',
    Lens.maneuvering => 'MANEUVERING',
    Lens.coordination => 'COORDINATION',
    Lens.space => 'SPACE',
    Lens.pawnStructure => 'PAWNS',
    Lens.initiative => 'INITIATIVE',
    Lens.attacking => 'ATTACKING',
    Lens.defending => 'DEFENDING',
    Lens.advantage => 'CONVERTING',
    Lens.endgame => 'ENDGAME',
    Lens.counterplay => 'COUNTERPLAY',
  };

  String get blurb => tr(_blurb);

  String get _blurb => switch (this) {
    Lens.fundamentals =>
      'Develop, castle, keep the king sheltered. One move per piece.',
    Lens.pieceSafety =>
      'Checks, captures, threats; no loose pieces. Every move.',
    Lens.maneuvering =>
      'How can I improve this position? Bishops on lines, knights on posts.',
    Lens.coordination =>
      'Pieces that guard each other and aim at the same target.',
    Lens.space => 'Count the squares you own; weak squares are targets.',
    Lens.pawnStructure =>
      'Healthy pawns, weak pawns, majorities: the skeleton of the game.',
    Lens.initiative =>
      'Use tempo: threats, a development lead, an uncastled king.',
    Lens.attacking =>
      'Mass force on one wing, break the shield, remove the defenders.',
    Lens.defending =>
      'Prophylaxis: close the entry squares and kill counterplay.',
    Lens.advantage =>
      'Ahead: kill counterplay and trade down. Behind: make it hard.',
    Lens.endgame =>
      'Keep their king out, convert without counterplay, mate the lone king.',
    Lens.counterplay =>
      'Read their position critically: lost tempi, a stuck king, weak pawns.',
  };

  /// The idea behind it, for the Database.
  String get theory => tr(_theory);

  String get _theory => switch (this) {
    Lens.fundamentals =>
      'The opening checklist every coach starts with: bring the knights and '
          'bishops out, put a pawn in the center, and castle before the '
          'center opens. Afterwards the job is the shelter: the pawns in '
          'front of a castled king are its walls, so move them only with a '
          'reason, give the king one flight square against back-rank mates, '
          'and connect the rooks. Leave the queen home until the minor '
          'pieces are out: an early queen gets chased with tempo. Each '
          'tempo counts most in the opening: a second move with the same '
          'piece is a move the opponent spends developing.',
    Lens.pieceSafety =>
      'Most games below master level are decided by blunders, not brilliant '
          'play. The habit (Heisman\'s "real chess", the three-second check): '
          'before every move ask what their last move changed, list their '
          'checks, captures and threats, and count your loose pieces. Nunn\'s '
          'rule is LPDO, loose pieces drop off: almost every fork and double '
          'attack needs an undefended target. Watch the geometry too: a king '
          'or queen on the same line as their rook or bishop is a pin or '
          'skewer waiting to happen.',
    Lens.maneuvering =>
      'Maneuvering is putting each piece on the square where it works '
          'best, and the pawn structure decides which squares those are. In '
          'an open position (central pawns traded, files and diagonals '
          'clear) bishops and rooks rule: judge your bishop by your own '
          'center pawns (Silman: pawns on its color make it bad), take the '
          'long diagonals and open files, and aim at weak squares. In a '
          'closed position (pawns locked) knights hop over the chain: find '
          'an outpost their pawns can never attack, support the knight, '
          'prepare the pawn break your chain points to (Nimzowitsch: hit '
          'the base), and pick off backward pawns. Closed positions are '
          'about space (Tarrasch: cramped positions bear the germs of '
          'defeat): the cramped side cannot switch wings as fast as the '
          'side with room. Knights switch wings more easily than bishops '
          'there, and the best route is often backward: a knight that '
          'retreats to the 1st or 2nd rank can come forward to a better '
          'square. Every quiet move asks one question: how can I improve '
          'this position? Find the worst piece and give it a job (Aagaard). '
          'In the '
          'endgame Capablanca\'s rule holds: pawns on the other color from '
          'your bishop let it roam, but any pawn fixed there needs a guard, '
          'since the bishop can\'t reach it. Only when holding a worse '
          'ending do pawns on the bishop\'s color help, as a fortress.',
    Lens.coordination =>
      'Coordinated pieces multiply each other\'s strength: they protect '
          'one another, aim at one target, and never block each other\'s '
          'lines. Batteries (queen and bishop on a diagonal, doubled rooks '
          'on a file) turn pressure into threats. Most attacks that fail '
          'fail because one piece arrived alone, and loose, unprotected '
          'pieces are the raw material of the opponent\'s tactics.',
    Lens.space =>
      'Space is the territory your pawns guard in the other half of the '
          'board. Silman\'s rules: the side with more space avoids trades '
          'and uses the room to shift pieces and prepare a breakthrough; '
          'the cramped side trades pieces to breathe and looks for a '
          'freeing break. When space is even the fight is for single '
          'squares: outposts their pawns can never cover, and weak pawns you '
          'can blockade (Nimzowitsch: a piece in front of a weak pawn both '
          'stops it and cramps the position behind it).',
    Lens.pawnStructure =>
      'Pawns cannot move back, so every pawn move is a permanent decision '
          '(Philidor: pawns are the soul of chess). Count pawn islands '
          '(Capablanca\'s term), '
          'isolated, doubled and backward pawns: every island has an edge '
          'pawn no neighbor guards, so fewer islands means fewer targets. With the healthier '
          'structure, fix their weak pawns and head for an endgame, where '
          'they fall. With the worse one, seek activity, defend the weak '
          'pawn with pieces and keep pieces on. A healthy majority becomes '
          'a passed pawn.',
    Lens.initiative =>
      'The initiative is the right to make threats. A lead in development '
          'is temporary (Steinitz: the side with the advantage must attack '
          'or lose it): open the lines your pieces can use first, '
          'especially toward a king still in the center, and develop with '
          'threats so the opponent must answer instead of catching up. When '
          'they have the initiative, get your king safe and trade their most '
          'active piece; every forced reply you make is a tempo they keep.',
    Lens.attacking =>
      'Attack on one wing at a time, usually where your pawn chain points '
          'or where their king lives (Nimzowitsch: you have more space '
          'there). An attack needs more of your pieces than their '
          'defenders, a route in (an open or half-open file, often made by '
          'a pawn lever), and a target: a weak pawn, an outpost near the king, '
          'or an overextended pawn. Concentrate force where they are thin, '
          'storm or break with pawns to blow the shield open, remove the '
          'pieces that defend the king, and cut the king off from the rest '
          'of its army. Undermining is sabotage: hit the pawns the king '
          'hides behind until they have to move. Once the shelter breaks and '
          'the king is in the open, think in a mating net: take its flight '
          'squares with quiet moves, so the checks that follow end in mate '
          'instead of chasing it to safety. While you attack, keep '
          'one eye on the other wing: counterplay there is how attacks get '
          'punished.',
    Lens.defending =>
      'Defending is not passive. Prophylaxis (Nimzowitsch, Dvoretsky: '
          '"what does my opponent want?") means covering the squares their '
          'pieces want to enter, contesting the files they open, trading '
          'their most active attacker, and stopping their freeing breaks '
          'before they happen. You can defend while attacking: lock one '
          'wing and play on the other. And defense turns into attack: the '
          'weaknesses they create to get at you (opened files, advanced '
          'pawns, outposts) become your staging points for the counterattack. '
          'Against a wing attack, the classic answer is a break in the '
          'center.',
    Lens.advantage =>
      'An advantage only counts once it is converted. Ahead: reduce '
          'counterplay first, trade pieces but not pawns, and when one '
          'weakness can be defended create a second one on the other wing '
          '(Shereshevsky\'s principle of two weaknesses). Behind: worse is not lost. '
          'Keep pieces on and stay active, create threats so every move '
          'costs them thought, trade their best piece, and look for drawing '
          'mechanisms such as opposite-colored bishops.',
    Lens.endgame =>
      'With the queens and most pieces gone, the king becomes a fighting '
          'piece (Fine). In a level ending the fight is for entry squares: keep '
          'their king out of your camp, take the opposition, and count '
          'spare tempi, because the side that runs out of useful moves '
          'must give way (zugzwang). With a big advantage, go slowly '
          '(Shereshevsky: do not hurry): kill '
          'their counterplay first, keep pawns on both wings, and steer '
          'clear of the drawing traps (opposite bishops, no pawns left, the '
          'wrong rook pawn). Behind, trade pawns, activate the rook and '
          'blockade their passer. Against a lone king, mate is technique: '
          'shrink the box, drive the king to the edge, bring your own king, '
          'then deliver it. Two heavy pieces mate alone with the ladder; '
          'queen or rook need the king; bishop and knight drive it to a '
          'corner of the bishop\'s color.',
    Lens.counterplay =>
      'Every move the opponent makes is a chance to find a flaw, and a '
          'flaw only matters once you act on it. In the opening the flaws '
          'are tempi: a piece moved twice, a queen out early, development '
          'left behind, a king still in the center. Develop and castle '
          'quickly, then open the files toward the stuck king, take away '
          'its castling, and look for checks and sacrifices while their '
          'pieces are home. In the middlegame aim at their structure: '
          'doubled, isolated and backward pawns, and more pawn islands '
          'than you have. Fix them, pile up, trade the pieces that guard '
          'them, and play the long game: weak pawns fall in the endgame. '
          'Strong opponents leave fewer flaws, so the reads grow stricter '
          'with the level.',
  };
}

/// One answer of a quick check.
class CheckOption {
  const CheckOption(this.id, this._label);
  final String id;
  final String _label;
  String get label => tr(_label);
}

/// The recurring one-click read that steers an objective's branch.
class QuickCheckDef {
  const QuickCheckDef({
    required this._question,
    required this.options,
    required this.everyPlies,
    required this._asks,
    required this._boardReads,
  });

  final String _question;
  String get question => tr(_question);
  final List<CheckOption> options;

  /// Plies between asks (0: once, unless the board makes it moot).
  final int everyPlies;

  /// When it comes up (Database).
  final String _asks;
  String get asks => tr(_asks);

  /// What the board compares the answer with (Database).
  final String _boardReads;
  String get boardReads => tr(_boardReads);
}

/// One way an objective can go, and the tasks it arms.
class BranchDef {
  const BranchDef({
    required this.id,
    required this._title,
    required this._theory,
    required this.tasks,
    this.opening = const [],
    this.endgame = const [],
  });

  final String id;
  final String _title;
  String get title => tr(_title);
  final String _theory;
  String get theory => tr(_theory);
  final List<TaskId> tasks;

  /// Tasks while the game is still in the opening (empty: same as [tasks]).
  final List<TaskId> opening;

  /// Tasks once the endgame starts (empty: same as [tasks]).
  final List<TaskId> endgame;
}

class LensDef {
  const LensDef({
    required this.lens,
    required this.check,
    required this._wakes,
    required this.branches,
  });

  final Lens lens;
  final QuickCheckDef check;

  /// When the objective is live (Database).
  final String _wakes;
  String get wakes => tr(_wakes);
  final List<BranchDef> branches;

  BranchDef branch(String id) =>
      branches.where((b) => b.id == id).firstOrNull ?? branches.first;
}

/// [goal]: completes when the board shows it done (then flashes and hands
/// over). [watch]: a standing check that holds or raises an alert.
enum TaskKind { goal, watch }

enum TaskId {
  trapAhead,
  developMinors,
  castle,
  contestCenter,
  keepShield,
  makeLuft,
  connectRooks,
  fixBadBishop,
  aimGoodBishop,
  longDiagonal,
  rookOpenFile,
  occupyOutpost,
  supportKnight,
  prepareBreak,
  hitBackward,
  spaceWatch,
  worstPiece,
  massAttack,
  openRoute,
  rookRoute,
  hitWeakSpot,
  watchCounterplay,
  coverEntry,
  contestFile,
  tradeAttacker,
  kingWalk,
  stopBreak,
  counterPunch,
  avoidTrades,
  gainSpace,
  claimHole,
  blockadePawn,
  tradeForAir,
  centralizeKing,
  takeOpposition,
  createPasser,
  pushPasser,
  rookBehindPasser,
  winWeakPawn,
  tradeWhenAhead,
  queenHome,
  pawnStorm,
  activateRook,
  cutOffKing,
  makeThreat,
  developLead,
  openCenterLead,
  castleNow,
  gatherPieces,
  formBattery,
  noLoosePieces,
  defendWeakPawn,
  useMajority,
  keepStructure,
  saveLoose,
  coverChecks,
  lineWatch,
  killCounterplay,
  secondWeakness,
  keepPawns,
  oppositeBishops,
  knightRim,
  centralKnight,
  rookSeventh,
  queenChecks,
  forkWatch,
  guardWeakSquare,
  relieveDefender,
  freeIqp,
  tradeDown,
  minorityAttack,
  greekGift,
  fianchettoLever,
  bishopGuardsPawns,
  badKnight,
  oneMoveEach,
  islandWatch,
  stopInfiltration,
  spareTempi,
  avoidDraw,
  tradePawns,
  blockPasser,
  mateBox,
  mateEdge,
  mateKing,
  noStalemate,
  cashTempo,
  hitEarlyQueen,
  stopCastling,
  hitLoose,
  punishPawns,
  paralyze,
  removeDefender,
  isolateKing,
  undermineShield,
  keySquares,
  centerSecure,
  mateNet;

  TaskKind get kind => switch (this) {
    TaskId.oneMoveEach ||
    TaskId.islandWatch ||
    TaskId.stopInfiltration ||
    TaskId.spareTempi ||
    TaskId.avoidDraw ||
    TaskId.noStalemate ||
    TaskId.paralyze ||
    TaskId.centerSecure ||
    TaskId.keepShield ||
    TaskId.spaceWatch ||
    TaskId.watchCounterplay ||
    TaskId.avoidTrades ||
    TaskId.queenHome ||
    TaskId.developLead ||
    TaskId.noLoosePieces ||
    TaskId.keepStructure ||
    TaskId.coverChecks ||
    TaskId.lineWatch ||
    TaskId.killCounterplay ||
    TaskId.keepPawns ||
    TaskId.knightRim ||
    TaskId.queenChecks ||
    TaskId.forkWatch => TaskKind.watch,
    _ => TaskKind.goal,
  };

  String get title => tr(_title);

  String get _title => switch (this) {
    TaskId.trapAhead => 'Steer clear of the trap',
    TaskId.developMinors => 'Develop your minor pieces',
    TaskId.castle => 'Castle where you planned',
    TaskId.contestCenter => 'Put a pawn in the center',
    TaskId.keepShield => 'Keep the pawn shield',
    TaskId.makeLuft => 'Give the king a flight square',
    TaskId.connectRooks => 'Connect the rooks',
    TaskId.fixBadBishop => 'Fix your bad bishop',
    TaskId.aimGoodBishop => 'Aim your good bishop at a weak spot',
    TaskId.longDiagonal => 'Take a long diagonal',
    TaskId.rookOpenFile => 'Put a heavy piece on the open file',
    TaskId.occupyOutpost => 'Plant a knight on an outpost',
    TaskId.supportKnight => 'Support your advanced knight',
    TaskId.prepareBreak => 'Prepare a pawn break',
    TaskId.hitBackward => 'Pile up on the backward pawn',
    TaskId.spaceWatch => 'Don\'t get squeezed',
    TaskId.worstPiece => 'Free your worst piece',
    TaskId.massAttack => 'Bring three pieces to the attack',
    TaskId.openRoute => 'Open a route in',
    TaskId.rookRoute => 'Turn the open file into a route',
    TaskId.hitWeakSpot => 'Hit a weak spot',
    TaskId.watchCounterplay => 'Watch the other wing',
    TaskId.coverEntry => 'Cover the entry squares',
    TaskId.contestFile => 'Contest their open file',
    TaskId.tradeAttacker => 'Trade one of their attackers',
    TaskId.kingWalk => 'Walk the king away from the pressure',
    TaskId.stopBreak => 'Stop their freeing break',
    TaskId.counterPunch => 'Counterattack on the other wing',
    TaskId.avoidTrades => 'Keep pieces on the board',
    TaskId.gainSpace => 'Stake a pawn in their half',
    TaskId.claimHole => 'Claim an outpost in their camp',
    TaskId.blockadePawn => 'Blockade their weak pawn',
    TaskId.tradeForAir => 'Trade a piece to make room',
    TaskId.centralizeKing => 'Centralize your king',
    TaskId.takeOpposition => 'Take the opposition',
    TaskId.createPasser => 'Create a passed pawn',
    TaskId.pushPasser => 'Push your passer past the middle',
    TaskId.rookBehindPasser => 'Put a rook behind the passer',
    TaskId.winWeakPawn => 'Win a weak pawn',
    TaskId.tradeWhenAhead => 'Ahead: trade pieces, not pawns',
    TaskId.queenHome => 'Keep the queen home for now',
    TaskId.pawnStorm => 'Storm with your pawns',
    TaskId.activateRook => 'Activate your rook',
    TaskId.cutOffKing => 'Cut off their king',
    TaskId.makeThreat => 'Make a threat they must answer',
    TaskId.developLead => 'Keep your development lead',
    TaskId.openCenterLead => 'Open the center while their king is in it',
    TaskId.castleNow => 'Get your king out of the center',
    TaskId.gatherPieces => 'Point three pieces at one sector',
    TaskId.formBattery => 'Line up a battery',
    TaskId.noLoosePieces => 'No loose pieces',
    TaskId.defendWeakPawn => 'Guard your weak pawn with a piece',
    TaskId.useMajority => 'Roll your pawn majority',
    TaskId.keepStructure => 'Don\'t create new pawn weaknesses',
    TaskId.saveLoose => 'Save the piece under attack',
    TaskId.coverChecks => 'Count their checks',
    TaskId.lineWatch => 'Mind the lines to your king and queen',
    TaskId.killCounterplay => 'Kill their counterplay first',
    TaskId.secondWeakness => 'Create a second weakness',
    TaskId.keepPawns => 'Trade pieces, keep your pawns',
    TaskId.oppositeBishops => 'Aim for opposite-colored bishops',
    TaskId.knightRim => 'No knights on the rim',
    TaskId.centralKnight => 'Centralize a knight',
    TaskId.rookSeventh => 'Put a rook on the 7th rank',
    TaskId.queenChecks => 'Know their queen checks',
    TaskId.forkWatch => 'No fork squares for them',
    TaskId.guardWeakSquare => 'Guard your weak square',
    TaskId.relieveDefender => 'Relieve your overloaded defender',
    TaskId.freeIqp => 'Prepare the isolated pawn\'s break',
    TaskId.tradeDown => 'Trade pieces against the weak pawns',
    TaskId.minorityAttack => 'Run the minority attack',
    TaskId.greekGift => 'Build the Greek gift setup',
    TaskId.fianchettoLever => 'Pry open their fianchetto',
    TaskId.bishopGuardsPawns => 'Set your pawns by your bishop',
    TaskId.badKnight => 'Reroute your bad knight',
    TaskId.oneMoveEach => 'One move per piece',
    TaskId.islandWatch => 'Keep your pawn islands few',
    TaskId.stopInfiltration => 'Keep their king out',
    TaskId.spareTempi => 'Count your spare tempi',
    TaskId.avoidDraw => 'Don\'t let the win slip into a draw',
    TaskId.tradePawns => 'Behind: trade pawns, not pieces',
    TaskId.blockPasser => 'Stop their passed pawn',
    TaskId.mateBox => 'Shrink the king\'s box',
    TaskId.mateEdge => 'Drive the king to the edge',
    TaskId.mateKing => 'Bring your king to help',
    TaskId.noStalemate => 'Leave the king a square',
    TaskId.cashTempo => 'Cash in their lost tempi',
    TaskId.hitEarlyQueen => 'Hit their early queen with tempo',
    TaskId.stopCastling => 'Keep their king from castling',
    TaskId.hitLoose => 'Hit their loose piece',
    TaskId.punishPawns => 'Pile up on their weak pawns',
    TaskId.paralyze => 'Keep their bad piece shut in',
    TaskId.removeDefender => 'Remove a defender',
    TaskId.isolateKing => 'Cut their king off from help',
    TaskId.undermineShield => 'Undermine their pawn shield',
    TaskId.keySquares => 'Reach a key square',
    TaskId.centerSecure => 'Secure the center first',
    TaskId.mateNet => 'Build a mating net',
  };

  /// Why it matters.
  String get why => tr(_why);

  String get _why => switch (this) {
    TaskId.trapAhead => 'A known trap is one book move away for your side.',
    TaskId.developMinors => 'Undeveloped pieces cannot attack or defend.',
    TaskId.castle => 'Castle before the center opens.',
    TaskId.contestCenter => 'Central pawns give your pieces squares.',
    TaskId.keepShield =>
      'Every pawn moved in front of the king is a hole that never closes.',
    TaskId.makeLuft =>
      'A king with no flight square gets mated on the back '
          'rank.',
    TaskId.connectRooks =>
      'Connected rooks defend each other and reach the '
          'center files.',
    TaskId.fixBadBishop =>
      'A bishop is bad when its own pawns block it, or when it bites on '
          'granite: its diagonal runs into a pawn their pawns protect. '
          'Trade it, get it outside the chain, or break the granite.',
    TaskId.aimGoodBishop =>
      'A good bishop works on the color their pawns cannot cover.',
    TaskId.longDiagonal => 'From a long diagonal a bishop hits both wings.',
    TaskId.rookOpenFile => 'Open files are the roads into their camp.',
    TaskId.occupyOutpost =>
      'A knight their pawns can never chase is worth more than a rook.',
    TaskId.supportKnight =>
      'Chain your pieces: an unsupported knight gets kicked or traded.',
    TaskId.prepareBreak =>
      'Closed centers open with a pawn lever. Prepare it, then push.',
    TaskId.hitBackward =>
      'A backward pawn can never be defended by a pawn. Pile up on it.',
    TaskId.spaceWatch =>
      'Tarrasch: cramped pieces cannot switch wings as fast as the side '
          'with room.',
    TaskId.worstPiece =>
      'Aagaard\'s question: which piece is worst? A team is only as strong '
          'as it.',
    TaskId.massAttack => 'Attack with more pieces than they defend with.',
    TaskId.openRoute =>
      'Without an open file an attack has no way in. A pawn lever makes one.',
    TaskId.rookRoute => 'An exposed file is an attacking route for rooks.',
    TaskId.hitWeakSpot => 'Attacks need a target: a weak pawn or an outpost.',
    TaskId.watchCounterplay =>
      'Attacks get punished by counterplay on the other wing.',
    TaskId.coverEntry =>
      'Holes in your camp are where their pieces infiltrate.',
    TaskId.contestFile => 'A file they own is a road into your camp.',
    TaskId.tradeAttacker =>
      'Each trade removes an attacker; attacks fade without pieces.',
    TaskId.kingWalk =>
      'With the queens gone the king can migrate to safety or to the fight.',
    TaskId.stopBreak =>
      'Nimzowitsch: restrain their freeing pawn move before it happens.',
    TaskId.counterPunch =>
      'Their weaknesses on the other wing are your counterattack.',
    TaskId.avoidTrades =>
      'Silman: with more space, avoid trades. Each one gives them room.',
    TaskId.gainSpace => 'A supported pawn in their half annexes squares.',
    TaskId.claimHole => 'An outpost is a permanent home for your piece.',
    TaskId.blockadePawn =>
      'Nimzowitsch: a blockader stops the pawn and cramps the pieces '
          'behind it.',
    TaskId.tradeForAir =>
      'Tarrasch: cramped positions bear the germs of defeat. Trades '
          'relieve the squeeze.',
    TaskId.centralizeKing =>
      'Fine: in the endgame the king is a fighting piece.',
    TaskId.takeOpposition =>
      'In king-and-pawn endings the opposition decides who gets through.',
    TaskId.createPasser => 'Passed pawns must be pushed (Nimzowitsch).',
    TaskId.pushPasser => 'A passer gets stronger with every step.',
    TaskId.rookBehindPasser =>
      'Tarrasch: rooks belong behind passed pawns, yours or theirs.',
    TaskId.winWeakPawn => 'Weak pawns fall in the endgame.',
    TaskId.tradeWhenAhead =>
      'Each piece trade brings a won pawn ending closer.',
    TaskId.queenHome =>
      'An early queen gets chased with tempo while their pieces develop.',
    TaskId.pawnStorm =>
      'With kings on opposite wings, pawns that roll at the king open files.',
    TaskId.activateRook =>
      'In rook endings the active rook decides: 7th rank or an open file.',
    TaskId.cutOffKing =>
      'A rook between the kings keeps theirs from your pawns.',
    TaskId.makeThreat =>
      'Threats keep the initiative: they answer instead of catching up.',
    TaskId.developLead =>
      'Steinitz: the side with the advantage must attack, or lose it. A '
          'development lead is temporary.',
    TaskId.openCenterLead =>
      'Lines toward an uncastled king favor the side with more pieces out.',
    TaskId.castleNow =>
      'Against the initiative, a safe king takes the sting out.',
    TaskId.gatherPieces => 'Pieces that aim at one sector multiply each other.',
    TaskId.formBattery =>
      'Two pieces on one line threaten what one alone cannot.',
    TaskId.noLoosePieces =>
      'Nunn: loose pieces drop off. Tactics need an undefended target.',
    TaskId.defendWeakPawn =>
      'A weak pawn guarded by a piece holds while you play elsewhere.',
    TaskId.useMajority => 'A healthy majority makes a passed pawn.',
    TaskId.keepStructure =>
      'Pawns cannot go back: every new weakness is permanent.',
    TaskId.saveLoose =>
      'A piece they win by exchange is the most common blunder.',
    TaskId.coverChecks =>
      'Checks are the most forcing moves; know every one they have.',
    TaskId.lineWatch =>
      'A king or queen on an enemy line is a pin or skewer waiting.',
    TaskId.killCounterplay =>
      'Before cashing in, take away their checks and threats.',
    TaskId.secondWeakness =>
      'Shereshevsky\'s principle of two weaknesses: one can be defended, '
          'two on different wings cannot.',
    TaskId.keepPawns =>
      'When ahead, pawns are future queens and tempi: keep them.',
    TaskId.oppositeBishops =>
      'Opposite bishops are the classic drawing mechanism when behind.',
    TaskId.knightRim =>
      'A knight on the rim is dim: from the edge it reaches half the squares.',
    TaskId.centralKnight =>
      'A central knight reaches either wing in two moves and guards both.',
    TaskId.rookSeventh => 'Nimzowitsch: a rook on the 7th hits the pawns at home and boxes their king in.',
    TaskId.queenChecks =>
      'An early queen check often forks the king and a loose piece.',
    TaskId.forkWatch =>
      'A fork needs two targets: keep pieces guarded and off shared squares.',
    TaskId.guardWeakSquare => 'f2 and f7 are guarded only by the king at the start: the classic target.',
    TaskId.relieveDefender =>
      'A defender with two jobs can do neither: one capture breaks both.',
    TaskId.freeIqp => 'The isolated pawn is strongest moving: its advance opens lines for your active pieces.',
    TaskId.tradeDown =>
      'Every trade takes away the activity that compensates for weak pawns.',
    TaskId.minorityAttack =>
      'Two pawns against three: the b-pawn push leaves them a weak c-pawn.',
    TaskId.greekGift =>
      'Greco showed it in 1619: a bishop on h7, a knight to g5 and the '
          'queen to h5 is the classic sacrifice against a castled king.',
    TaskId.fianchettoLever =>
      'The h-pawn hits g6 and opens the h-file toward a fianchettoed king.',
    TaskId.bishopGuardsPawns =>
      'Capablanca: in the ending put your pawns on the other color from your '
          'bishop so it moves freely, and guard any that get fixed there. '
          'Holding a worse ending, flip it: pawns on the bishop\'s color are '
          'pawns it can defend (the fortress).',
    TaskId.badKnight =>
      'A knight with few squares is a bad knight. Knights switch wings '
          'faster than bishops, and the way forward often starts with a '
          'step back.',
    TaskId.oneMoveEach =>
      'In the opening every tempo counts: a second move with one piece is '
          'a move they spend developing.',
    TaskId.islandWatch =>
      'Capablanca: every pawn island has an edge pawn no neighbor guards: more '
          'islands, more targets.',
    TaskId.stopInfiltration =>
      'In a level ending the king that gets into the other camp eats '
          'pawns. Keep yours between their king and your pawns.',
    TaskId.spareTempi =>
      'Zugzwang: in pawn endings the side that runs out of safe pawn moves '
          'must step aside with the king.',
    TaskId.avoidDraw =>
      'A won ending can still be a draw: no pawns left, opposite bishops, '
          'the wrong rook pawn. Shereshevsky: do not hurry. Go slowly and keep the winning material.',
    TaskId.tradePawns =>
      'Behind in the endgame, every pawn trade brings the draw closer: no '
          'pawns, no win for them.',
    TaskId.blockPasser =>
      'A passed pawn stopped by a piece (best the king) is no longer a '
          'threat.',
    TaskId.mateBox =>
      'Mating a lone king is technique: take its squares away one line at '
          'a time.',
    TaskId.mateEdge =>
      'A king can only be mated on the edge (with bishop and knight, in a '
          'corner of the bishop\'s color).',
    TaskId.mateKing =>
      'A queen or rook cannot mate alone: your king takes the squares in '
          'front of theirs. Two heavy pieces mate alone with the ladder.',
    TaskId.noStalemate =>
      'A king with no square and no check is stalemate: a won game drawn '
          'in one move.',
    TaskId.cashTempo =>
      'Tempi they wasted are only yours if you use them: develop, castle, '
          'then open the position.',
    TaskId.hitEarlyQueen =>
      'An early queen is a target: every knight or bishop that hits it '
          'develops with tempo. Chasing it with pawns spends the tempi you '
          'won.',
    TaskId.stopCastling =>
      'A king that cannot castle stays in the center, where your files '
          'and diagonals can reach it.',
    TaskId.hitLoose =>
      'Nunn: loose pieces drop off. An undefended piece is the target of '
          'every double attack.',
    TaskId.punishPawns =>
      'Doubled, isolated and backward pawns cannot guard each other. Fix '
          'them, pile up, and they fall.',
    TaskId.paralyze =>
      'A piece with no squares is a piece they play without. Keep it shut '
          'in and play where it cannot help.',
    TaskId.removeDefender =>
      'Every defender traded or driven off the king is one less piece your '
          'attack has to beat.',
    TaskId.isolateKing =>
      'A king cut off from its army falls to a few pieces. Keep their far '
          'pieces from coming back.',
    TaskId.undermineShield =>
      'Hit the pawns in front of the king until they move: each pawn move '
          'opens a line or a hole.',
    TaskId.keySquares =>
      'A king on a key square (two ranks in front of the pawn) promotes it '
          'whoever is to move.',
    TaskId.centerSecure =>
      'Nimzowitsch: a wing attack only works with a secure center. The '
          'answer to a wing attack is a break in the center.',
    TaskId.mateNet =>
      'Once the shelter breaks, the attack turns into a hunt, and a king '
          'chased by checks alone often walks to safety. Count its flight '
          'squares: quiet moves that take them away build the box, and the '
          'checks land as mate.',
  };

  /// When it arms (Database).
  String get arms => tr(_arms);

  String get _arms => switch (this) {
    TaskId.trapAhead => 'A book move nearby walks into a known trap.',
    TaskId.developMinors => 'Opening, fewer than four minor pieces out.',
    TaskId.castle => 'You can still castle; follows your king read.',
    TaskId.contestCenter => 'Opening, no pawn of yours on d4/e4/d5/e5.',
    TaskId.keepShield => 'Your king is tucked away on a wing.',
    TaskId.makeLuft =>
      'After the opening, your castled king has no free square to step to.',
    TaskId.connectRooks => 'King tucked away, both rooks on, not connected.',
    TaskId.fixBadBishop =>
      'A bishop with no working diagonal: two or more of your center pawns '
          'on its color, or its diagonal stopped by a pawn their pawns '
          'protect (biting on granite).',
    TaskId.aimGoodBishop =>
      'You have a good bishop, and their camp has an outpost or weak pawn '
          'on its color.',
    TaskId.longDiagonal => 'You have a bishop and none holds a long diagonal.',
    TaskId.rookOpenFile =>
      'A file is open and no rook or queen of yours is on '
          'it.',
    TaskId.occupyOutpost =>
      'An outpost: a square in their camp their pawns cannot reach, guarded '
          'by your pawn.',
    TaskId.supportKnight =>
      'A knight of yours in their half with no pawn or knight backing it.',
    TaskId.prepareBreak => 'A pawn of yours can step forward and hit theirs.',
    TaskId.hitBackward => 'They have a backward pawn.',
    TaskId.spaceWatch => 'Always on in closed positions.',
    TaskId.worstPiece => 'A knight or bishop of yours has one square or none.',
    TaskId.massAttack => 'Fewer than three of your pieces aim at that wing.',
    TaskId.openRoute => 'No file on that wing is free of your pawns.',
    TaskId.rookRoute =>
      'A file on that wing is free of your pawns and has no rook of yours.',
    TaskId.hitWeakSpot =>
      'They have a weak or overextended pawn on that wing, or one with an '
          'outpost behind it.',
    TaskId.watchCounterplay => 'Always on while you attack.',
    TaskId.coverEntry =>
      'Holes in your camp on that wing that their pieces already hit.',
    TaskId.contestFile =>
      'Their rook or queen stands on a file free of their pawns, on that '
          'wing.',
    TaskId.tradeAttacker =>
      'Two or more of their pieces press around your '
          'king.',
    TaskId.kingWalk =>
      'Queens are off and two of their pieces aim at your king\'s wing.',
    TaskId.stopBreak => 'One of their pawns can step forward and hit yours.',
    TaskId.counterPunch =>
      'They have a weak pawn or overextended pawn on the other wing.',
    TaskId.avoidTrades => 'Your read says pieces should stay on.',
    TaskId.gainSpace => 'No pawn of yours stands in their half, supported.',
    TaskId.claimHole =>
      'An outpost in their camp (their pawns cannot cover it).',
    TaskId.blockadePawn => 'They have an isolated or backward pawn.',
    TaskId.tradeForAir =>
      'Their pawns guard two or more squares more than '
          'yours.',
    TaskId.centralizeKing => 'Your king is two or more steps from the center.',
    TaskId.takeOpposition => 'Pawn endings: only kings and pawns left.',
    TaskId.createPasser => 'You have no passed pawn.',
    TaskId.pushPasser => 'Your passed pawn is still in your half.',
    TaskId.rookBehindPasser =>
      'You have a rook and there is a passed pawn on the board.',
    TaskId.winWeakPawn => 'They have an isolated or backward pawn.',
    TaskId.tradeWhenAhead => 'You are two points or more ahead.',
    TaskId.queenHome => 'Opening, fewer than three of your minor pieces out.',
    TaskId.pawnStorm =>
      'The kings live on opposite wings and you attack theirs.',
    TaskId.activateRook =>
      'Rook endings: your rook is passive (behind its pawns, few squares).',
    TaskId.cutOffKing => 'Rook endings with a passed pawn: their king near it.',
    TaskId.makeThreat => 'None of your pieces hits something they would lose.',
    TaskId.developLead => 'Opening and early middlegame.',
    TaskId.openCenterLead =>
      'You lead in development and their king is uncastled.',
    TaskId.castleNow => 'Your king is uncastled and you can still castle.',
    TaskId.gatherPieces =>
      'Fewer than three of your pieces aim at the sector you read.',
    TaskId.formBattery =>
      'You have a queen with a bishop or two heavy pieces, not lined up.',
    TaskId.noLoosePieces => 'Always on.',
    TaskId.defendWeakPawn =>
      'You have an isolated or backward pawn no piece guards.',
    TaskId.useMajority => 'You have more pawns than they do on one wing.',
    TaskId.keepStructure => 'Always on once you read the structure.',
    TaskId.saveLoose => 'They win one of your pieces by exchange right now.',
    TaskId.coverChecks =>
      'Always on when you read that your king is the target.',
    TaskId.lineWatch => 'Always on.',
    TaskId.killCounterplay => 'Always on while you are ahead.',
    TaskId.secondWeakness =>
      'They have one weak pawn or outpost; you need a second target.',
    TaskId.keepPawns => 'You are ahead and read it.',
    TaskId.oppositeBishops => 'You are behind and each side has bishops.',
    TaskId.knightRim => 'You have a knight.',
    TaskId.centralKnight => 'You have a knight and none stands centrally.',
    TaskId.rookSeventh => 'After the opening, while you have a rook.',
    TaskId.queenChecks => 'Their queen is on the board.',
    TaskId.forkWatch => 'Always on once you read a fork.',
    TaskId.guardWeakSquare =>
      'Your f-pawn is home and their pieces hit it as often as you guard it.',
    TaskId.relieveDefender =>
      'One of your pieces is the only guard of two attacked pieces.',
    TaskId.freeIqp => 'You own an isolated d-pawn (the pawn structure read).',
    TaskId.tradeDown =>
      'They have isolated or hanging pawns (the pawn structure read).',
    TaskId.minorityAttack =>
      'Carlsbad structure with the half-open c-file on your side.',
    TaskId.greekGift =>
      'Their king is castled short with the h-pawn home and no knight on f6.',
    TaskId.fianchettoLever =>
      'Their king sits behind a g6 fianchetto and yours is off the kingside.',
    TaskId.bishopGuardsPawns => 'Endgame, you have one bishop and pawns.',
    TaskId.badKnight =>
      'After the opening, a knight of yours has three squares or fewer, or '
          'stands on the rim.',
    TaskId.oneMoveEach => 'Opening, always on.',
    TaskId.islandWatch => 'Both sides have pawns.',
    TaskId.stopInfiltration => 'Endgame, both kings and your pawns on.',
    TaskId.spareTempi => 'Pawn endings: only kings and pawns left.',
    TaskId.avoidDraw => 'Endgame, you are ahead.',
    TaskId.tradePawns => 'Endgame, you are behind.',
    TaskId.blockPasser => 'They have a passed pawn.',
    TaskId.mateBox => 'Their king stands alone and you have mating material.',
    TaskId.mateEdge => 'Their king stands alone and you have mating material.',
    TaskId.mateKing =>
      'Mating with one heavy piece, or bishop and knight, your king far.',
    TaskId.noStalemate => 'Their king stands alone.',
    TaskId.cashTempo =>
      'Opening: they moved one piece twice, or you lead in development.',
    TaskId.hitEarlyQueen =>
      'Opening: their queen left home before their minor pieces came out.',
    TaskId.stopCastling =>
      'Their king is home with castling rights, and not castled.',
    TaskId.hitLoose => 'A knight, bishop, rook or queen of theirs is loose.',
    TaskId.punishPawns => 'They have a doubled, isolated or backward pawn.',
    TaskId.paralyze => 'A knight or bishop of theirs has one square or none.',
    TaskId.removeDefender =>
      'Their pieces guard the squares around their king on that wing.',
    TaskId.isolateKing =>
      'Two or more of their pieces guard the squares around their king.',
    TaskId.undermineShield =>
      'Their king is castled on that wing behind its pawn shield.',
    TaskId.keySquares => 'Pawn endings, you have a passed pawn.',
    TaskId.centerSecure => 'While you attack on a wing.',
    TaskId.mateNet =>
      'Their king is out of its shelter (walked out, shield gone, or under '
          'check) with two of your pieces on it.',
  };

  /// When it completes (for watches: when it raises the alert).
  String get done => tr(_done);

  String get _done => switch (this) {
    TaskId.trapAhead => 'The trap line is behind you.',
    TaskId.developMinors =>
      'All four minors are out (three, once you have castled).',
    TaskId.castle => 'Your king is castled.',
    TaskId.contestCenter => 'A pawn of yours stands on a center square.',
    TaskId.keepShield =>
      'Once two of the three files in front of the king lose their pawn.',
    TaskId.makeLuft => 'The king has an empty square to step to.',
    TaskId.connectRooks => 'Nothing stands between the rooks.',
    TaskId.fixBadBishop =>
      'The bishop is traded, or it has a working diagonal: three or more '
          'squares forward past its own pawns.',
    TaskId.aimGoodBishop => 'Your good bishop hits the weak square or pawn.',
    TaskId.longDiagonal =>
      'A bishop of yours on a1–h8 or h1–a8 with four or more squares.',
    TaskId.rookOpenFile => 'A rook or queen of yours stands on the open file.',
    TaskId.occupyOutpost => 'A knight of yours stands on an outpost.',
    TaskId.supportKnight =>
      'A pawn or another knight of yours guards it (or it went home).',
    TaskId.prepareBreak => 'A new pawn contact appears: your pawn hits theirs.',
    TaskId.hitBackward => 'Two of your pieces hit it, or it falls.',
    TaskId.spaceWatch =>
      'When their pawns guard three or more squares more than yours.',
    TaskId.worstPiece => 'It gains three squares, or it is traded.',
    TaskId.massAttack => 'Three of your pieces aim at their camp there.',
    TaskId.openRoute => 'A file on that wing is free of your pawns.',
    TaskId.rookRoute => 'A rook or queen of yours stands on that file.',
    TaskId.hitWeakSpot => 'Two of your pieces hit the target, or it falls.',
    TaskId.watchCounterplay =>
      'When two of their pieces aim at your camp on the other wing, or '
          'their heavy piece takes a file there.',
    TaskId.coverEntry => 'A piece of yours guards every listed square.',
    TaskId.contestFile => 'A rook or queen of yours stands on that file too.',
    TaskId.tradeAttacker =>
      'They lose a piece, or only one still presses your king.',
    TaskId.kingWalk => 'Your king stands on a quieter wing.',
    TaskId.stopBreak =>
      'You hit the break square more often than they support it.',
    TaskId.counterPunch => 'Two of your pieces hit the target, or it falls.',
    TaskId.avoidTrades => 'When pieces are traded after your read.',
    TaskId.gainSpace =>
      'A pawn of yours stands in their half, guarded by another pawn.',
    TaskId.claimHole => 'A piece of yours stands on the outpost.',
    TaskId.blockadePawn => 'A piece of yours stands right in front of it.',
    TaskId.tradeForAir => 'A trade happens, or the space gap closes.',
    TaskId.centralizeKing => 'Your king is one step from the center or closer.',
    TaskId.takeOpposition =>
      'The kings face each other two squares apart, them to move.',
    TaskId.createPasser => 'You have a passed pawn.',
    TaskId.pushPasser => 'Your passer stands in their half.',
    TaskId.rookBehindPasser => 'Your rook is behind it on its file.',
    TaskId.winWeakPawn =>
      'Two of your pieces (the king counts) hit it, or it '
          'falls.',
    TaskId.tradeWhenAhead => 'A piece trade happens while you are ahead.',
    TaskId.queenHome => 'When the queen leaves home before the minors.',
    TaskId.pawnStorm => 'Two of your pawns advance on the wing of their king.',
    TaskId.activateRook =>
      'Your rook reaches the 7th rank or has seven squares.',
    TaskId.cutOffKing =>
      'Your rook stands on a line between their king and your passer.',
    TaskId.makeThreat =>
      'You give check, or hit a piece they would lose by exchange.',
    TaskId.developLead => 'When they catch up or pass you.',
    TaskId.openCenterLead =>
      'The d- or e-file opens while their king is still in the center.',
    TaskId.castleNow => 'Your king is castled.',
    TaskId.gatherPieces => 'Three of your pieces aim at that sector.',
    TaskId.formBattery =>
      'Queen and bishop on one diagonal, or two heavy pieces on one file.',
    TaskId.noLoosePieces =>
      'When a knight, bishop, rook or queen of yours has no defender.',
    TaskId.defendWeakPawn => 'A piece of yours guards it.',
    TaskId.useMajority => 'The majority makes a passed pawn.',
    TaskId.keepStructure => 'When your weak-pawn count grows after your read.',
    TaskId.saveLoose => 'Nothing of yours can be won by exchange.',
    TaskId.coverChecks => 'When they have a check available.',
    TaskId.lineWatch =>
      'When their rook, bishop or queen lines up on your king or queen.',
    TaskId.killCounterplay =>
      'When one of your pieces is loose or two of theirs aim at your king.',
    TaskId.secondWeakness => 'They have two targets on different wings.',
    TaskId.keepPawns => 'When you lose a pawn after your read.',
    TaskId.oppositeBishops =>
      'Each side keeps exactly one bishop, on opposite colors.',
    TaskId.knightRim => 'When a knight of yours stands on the a- or h-file.',
    TaskId.centralKnight =>
      'A knight of yours on the c- to f-file, on your 4th to 6th rank.',
    TaskId.rookSeventh => 'A rook of yours stands on their second rank.',
    TaskId.queenChecks => 'When their queen has a check available.',
    TaskId.forkWatch => 'When they have a move that forks two of your pieces.',
    TaskId.guardWeakSquare =>
      'You guard it more often than they hit it (or the pawn has moved on).',
    TaskId.relieveDefender =>
      'No piece of yours guards two attacked pieces alone.',
    TaskId.freeIqp => 'Your d-pawn reaches the 5th rank or is traded.',
    TaskId.tradeDown => 'A pair of pieces comes off.',
    TaskId.minorityAttack =>
      'Your b-pawn reaches the 5th rank or their c-pawn is gone.',
    TaskId.greekGift => 'A bishop hits h7 and a knight can jump to g5.',
    TaskId.fianchettoLever =>
      'Your h-pawn reaches the 5th rank or their g6 pawn is gone.',
    TaskId.bishopGuardsPawns =>
      'No fixed pawn hangs off your bishop\'s color, and at most one fixed '
          'pawn blocks it (holding: no fixed pawn off its color).',
    TaskId.badKnight =>
      'Every knight of yours has four squares or more, off the rim.',
    TaskId.oneMoveEach =>
      'When a knight, bishop or queen of yours moves a second time before '
          'the others are out.',
    TaskId.islandWatch => 'When you have more pawn islands than they do.',
    TaskId.stopInfiltration =>
      'When their king is nearer your pawns than your king is.',
    TaskId.spareTempi =>
      'When they have more safe pawn moves in reserve than you.',
    TaskId.avoidDraw =>
      'When the ending turns into a known draw: no pawns and a lone minor '
          'piece, opposite bishops, or the wrong rook pawn.',
    TaskId.tradePawns => 'A pawn pair comes off.',
    TaskId.blockPasser =>
      'A piece of yours stands in front of the pawn on its file.',
    TaskId.mateBox => 'The king\'s box shrinks.',
    TaskId.mateEdge =>
      'Their king stands on the edge (the right corner, with bishop and '
          'knight).',
    TaskId.mateKing => 'Your king stands two steps or fewer from theirs.',
    TaskId.noStalemate =>
      'When their king has one square or none left and is not in check.',
    TaskId.cashTempo => 'You castled with three minor pieces out.',
    TaskId.hitEarlyQueen => 'A knight or bishop of yours hits the queen.',
    TaskId.stopCastling =>
      'You hit every square their king must cross, or they lose the right.',
    TaskId.hitLoose => 'A piece of yours hits it, or it falls.',
    TaskId.punishPawns => 'Two of your pieces hit it, or it falls.',
    TaskId.paralyze => 'When their shut-in piece gets three squares or more.',
    TaskId.removeDefender => 'One of their king\'s defenders is gone.',
    TaskId.isolateKing => 'One defender or none is left around their king.',
    TaskId.undermineShield =>
      'A pawn of yours, or two pieces, hit a pawn of their shield.',
    TaskId.keySquares => 'Your king stands on one of the key squares.',
    TaskId.centerSecure =>
      'When they have a central pawn break and the center is not locked.',
    TaskId.mateNet =>
      'The squares their king reaches in two steps drop below the last '
          'count.',
  };
}

const lensDefs = <Lens, LensDef>{
  Lens.fundamentals: LensDef(
    lens: Lens.fundamentals,
    wakes: 'From the first move.',
    check: QuickCheckDef(
      question: 'Where will your king live?',
      options: [
        CheckOption('short', 'Short'),
        CheckOption('long', 'Long'),
        CheckOption('center', 'Center'),
      ],
      everyPlies: 0,
      asks: 'Once, when your pieces start coming out and you can still castle.',
      boardReads:
          'Which side has a clear path and untouched pawn cover, and how '
          'many enemy pieces aim at it.',
    ),
    branches: [
      BranchDef(
        id: 'develop',
        title: 'Develop & castle',
        theory:
            'Knights before bishops, one move per piece (every extra move '
            'is a tempo lost), a pawn in the center, and castle to the side '
            'you read.',
        tasks: [
          TaskId.trapAhead,
          TaskId.developMinors,
          TaskId.oneMoveEach,
          TaskId.castle,
          TaskId.contestCenter,
          TaskId.queenHome,
        ],
      ),
      BranchDef(
        id: 'shelter',
        title: 'King shelter',
        theory:
            'Once the king is home (or the opening is over) keep its walls: '
            'shield pawns stay, one flight square, rooks connected.',
        tasks: [
          TaskId.trapAhead,
          TaskId.keepShield,
          TaskId.makeLuft,
          TaskId.connectRooks,
        ],
      ),
      BranchDef(
        id: 'ending',
        title: 'Simple endgame',
        theory:
            'With the queens gone the king is a fighter: walk it to the '
            'center, push the passed pawn, and trade pieces when you are '
            'ahead.',
        tasks: [
          TaskId.centralizeKing,
          TaskId.pushPasser,
          TaskId.createPasser,
          TaskId.tradeWhenAhead,
        ],
      ),
    ],
  ),
  Lens.maneuvering: LensDef(
    lens: Lens.maneuvering,
    wakes: 'Once three minor pieces are out, or the middlegame starts.',
    check: QuickCheckDef(
      question: 'How open is the center?',
      options: [
        CheckOption('open', 'Open'),
        CheckOption('semi', 'Semi'),
        CheckOption('closed', 'Closed'),
      ],
      everyPlies: 8,
      asks:
          'Once when the structure forms. After that the questions build on '
          'your read (or the board\'s, when they differ): is it still '
          'locked, knight or bishop, where your chain points, who owns the '
          'open file, whether your bishop is good.',
      boardReads:
          'Locked center pawns and open files: locked with at most one '
          'open file is closed, two open files (or an open d/e-file) is '
          'open, anything else is semi-open.',
    ),
    branches: [
      BranchDef(
        id: 'open',
        title: 'Open · bishops & lines',
        theory:
            'Lines are open, so long-range pieces rule. Judge each bishop by '
            'its diagonals as well as your pawns, put bishops on long '
            'diagonals and heavy '
            'pieces on open files, and aim at the weak squares of the color '
            'your good bishop controls. In the endgame, keep your pawns off '
            'your bishop\'s color, guard any that get fixed, and bring the '
            'king.',
        tasks: [
          TaskId.fixBadBishop,
          TaskId.aimGoodBishop,
          TaskId.longDiagonal,
          TaskId.rookOpenFile,
          TaskId.centralKnight,
          TaskId.badKnight,
          TaskId.worstPiece,
        ],
        endgame: [
          TaskId.bishopGuardsPawns,
          TaskId.centralizeKing,
          TaskId.activateRook,
          TaskId.badKnight,
        ],
      ),
      BranchDef(
        id: 'semi',
        title: 'Semi-open · files & breaks',
        theory:
            'Some lines are open, some are not. Rooks go to the half-open '
            'file, knights to central posts, and a pawn break decides which '
            'way the position tips.',
        tasks: [
          TaskId.rookOpenFile,
          TaskId.prepareBreak,
          TaskId.centralKnight,
          TaskId.fixBadBishop,
          TaskId.badKnight,
          TaskId.worstPiece,
        ],
        endgame: [
          TaskId.activateRook,
          TaskId.bishopGuardsPawns,
          TaskId.centralizeKing,
          TaskId.badKnight,
        ],
      ),
      BranchDef(
        id: 'closed',
        title: 'Closed · knights & space',
        theory:
            'The pawns are locked, so knights (which jump) beat bishops '
            '(which get blocked). Find an outpost, chain your pieces so the '
            'knight is supported, prepare the break your chain points to, '
            'and pick off backward pawns. Watch your space: a cramped side '
            'cannot switch wings in time, and a knight can, even if it has '
            'to step back first.',
        tasks: [
          TaskId.occupyOutpost,
          TaskId.supportKnight,
          TaskId.badKnight,
          TaskId.prepareBreak,
          TaskId.hitBackward,
          TaskId.spaceWatch,
          TaskId.worstPiece,
        ],
        endgame: [
          TaskId.badKnight,
          TaskId.bishopGuardsPawns,
          TaskId.centralizeKing,
          TaskId.occupyOutpost,
        ],
      ),
    ],
  ),
  Lens.space: LensDef(
    lens: Lens.space,
    wakes: 'Once three minor pieces are out, until the endgame.',
    check: QuickCheckDef(
      question: 'Who has more space?',
      options: [
        CheckOption('more', 'Me'),
        CheckOption('even', 'Even'),
        CheckOption('less', 'Them'),
      ],
      everyPlies: 10,
      asks: 'Every five moves or so, and sooner after a pawn trade.',
      boardReads:
          'Squares in the other half each side\'s pawns guard. Two or more '
          'apart is an edge.',
    ),
    branches: [
      BranchDef(
        id: 'more',
        title: 'More space · keep the bind',
        theory:
            'Keep pieces on (trades free them), restrain their freeing '
            'break, and stake more ground with supported pawns.',
        tasks: [TaskId.avoidTrades, TaskId.stopBreak, TaskId.gainSpace],
      ),
      BranchDef(
        id: 'even',
        title: 'Even · fight for squares',
        theory:
            'No side owns more room, so single squares decide: claim the '
            'outposts their pawns cannot cover and blockade their weak pawns.',
        tasks: [TaskId.claimHole, TaskId.blockadePawn, TaskId.gainSpace],
      ),
      BranchDef(
        id: 'less',
        title: 'Cramped · find air',
        theory:
            'Trade pieces to make room, prepare a freeing break, and free '
            'the piece that suffers most from the squeeze.',
        tasks: [TaskId.tradeForAir, TaskId.prepareBreak, TaskId.worstPiece],
      ),
    ],
  ),
  Lens.attacking: LensDef(
    lens: Lens.attacking,
    wakes: 'Once your pieces are out and your king is safe, until the endgame.',
    check: QuickCheckDef(
      question: 'Where is your attack?',
      options: [
        CheckOption('queenside', 'Queenside'),
        CheckOption('center', 'Center'),
        CheckOption('kingside', 'Kingside'),
      ],
      everyPlies: 10,
      asks: 'Every five moves or so in the middlegame.',
      boardReads:
          'Where their king lives and how many of your pieces already aim '
          'at each wing.',
    ),
    branches: [
      BranchDef(
        id: 'kingside',
        title: 'Kingside attack',
        theory:
            'Outnumber their defenders on the kingside, storm or lever the '
            'shield open, remove the pieces guarding the king, and keep the '
            'queenside quiet.',
        tasks: [
          TaskId.massAttack,
          TaskId.mateNet,
          TaskId.greekGift,
          TaskId.fianchettoLever,
          TaskId.pawnStorm,
          TaskId.undermineShield,
          TaskId.removeDefender,
          TaskId.isolateKing,
          TaskId.openRoute,
          TaskId.rookRoute,
          TaskId.hitWeakSpot,
          TaskId.centerSecure,
          TaskId.watchCounterplay,
        ],
      ),
      BranchDef(
        id: 'queenside',
        title: 'Queenside attack',
        theory:
            'A minority attack or a pawn storm on the queenside: open the '
            'b- or c-file, hit the weak pawn it leaves, and keep the '
            'kingside locked. If their king lives there, undermine its '
            'shield and take its defenders away.',
        tasks: [
          TaskId.massAttack,
          TaskId.mateNet,
          TaskId.pawnStorm,
          TaskId.undermineShield,
          TaskId.removeDefender,
          TaskId.openRoute,
          TaskId.rookRoute,
          TaskId.hitWeakSpot,
          TaskId.centerSecure,
          TaskId.watchCounterplay,
        ],
      ),
      BranchDef(
        id: 'center',
        title: 'Central attack',
        theory:
            'Break in the center to open the d- or e-file toward a king '
            'that has not castled, or to split their position in two. Keep '
            'the king from castling and cut it off from its pieces.',
        tasks: [
          TaskId.openCenterLead,
          TaskId.stopCastling,
          TaskId.massAttack,
          TaskId.mateNet,
          TaskId.isolateKing,
          TaskId.openRoute,
          TaskId.rookRoute,
          TaskId.hitWeakSpot,
          TaskId.centerSecure,
          TaskId.watchCounterplay,
        ],
      ),
    ],
  ),
  Lens.defending: LensDef(
    lens: Lens.defending,
    wakes: 'Once your pieces are out and your king is safe, until the endgame.',
    check: QuickCheckDef(
      question: 'Where is their play coming from?',
      options: [
        CheckOption('queenside', 'Queenside'),
        CheckOption('center', 'Center'),
        CheckOption('kingside', 'Kingside'),
        CheckOption('quiet', 'Nowhere'),
      ],
      everyPlies: 8,
      asks: 'Every four moves or so in the middlegame.',
      boardReads:
          'How many of their pieces aim at your camp on each wing (two or '
          'more is real pressure).',
    ),
    branches: [
      BranchDef(
        id: 'kingside',
        title: 'Hold the kingside',
        theory:
            'Cover the holes their pieces aim at, contest their open file, '
            'trade the attacker, and hit back on the other wing.',
        tasks: [
          TaskId.coverEntry,
          TaskId.contestFile,
          TaskId.tradeAttacker,
          TaskId.kingWalk,
          TaskId.counterPunch,
        ],
      ),
      BranchDef(
        id: 'queenside',
        title: 'Hold the queenside',
        theory:
            'Close the entry squares on the queenside and contest their '
            'files while you play where you are stronger.',
        tasks: [
          TaskId.coverEntry,
          TaskId.contestFile,
          TaskId.tradeAttacker,
          TaskId.counterPunch,
        ],
      ),
      BranchDef(
        id: 'center',
        title: 'Hold the center',
        theory:
            'Keep the central files shut or contested and stop their '
            'central break before it frees their pieces.',
        tasks: [
          TaskId.coverEntry,
          TaskId.contestFile,
          TaskId.stopBreak,
          TaskId.tradeAttacker,
          TaskId.counterPunch,
        ],
      ),
      BranchDef(
        id: 'quiet',
        title: 'Quiet · prophylaxis',
        theory:
            'Nothing is coming yet. Ask what they want: stop their freeing '
            'break, cover the squares they would use, and line up on their '
            'weaknesses.',
        tasks: [TaskId.stopBreak, TaskId.coverEntry, TaskId.counterPunch],
      ),
    ],
  ),
  Lens.endgame: LensDef(
    lens: Lens.endgame,
    wakes: 'When the endgame starts.',
    check: QuickCheckDef(
      question: 'Where does this ending stand?',
      options: [
        CheckOption('winning', 'Winning'),
        CheckOption('level', 'Level'),
        CheckOption('holding', 'Holding'),
      ],
      everyPlies: 12,
      asks:
          'When the endgame starts, then every six moves or so. Against a '
          'lone king it stops asking: the board shows the mate technique.',
      boardReads:
          'Settled material: two points or more is winning or holding, '
          'anything closer is level. A lone king against mating material '
          'is a mate.',
    ),
    branches: [
      BranchDef(
        id: 'level',
        title: 'Level · entry squares & zugzwang',
        theory:
            'Neither side is winning by force, so the kings decide. Keep '
            'their king out of your camp, march yours to the center, take '
            'the opposition, and keep spare pawn moves: the side that runs '
            'out of them must give way (zugzwang). A king two ranks in front '
            'of its passer (a key square) wins; triangulate to hand them the '
            'move, and use an outside passer to drag their king away.',
        tasks: [
          TaskId.stopInfiltration,
          TaskId.centralizeKing,
          TaskId.takeOpposition,
          TaskId.keySquares,
          TaskId.spareTempi,
          TaskId.blockPasser,
          TaskId.activateRook,
          TaskId.createPasser,
          TaskId.islandWatch,
        ],
      ),
      BranchDef(
        id: 'winning',
        title: 'Winning · slowly, no counterplay',
        theory:
            'Shereshevsky: do not hurry. Take away every check, runner and '
            'loose piece first, improve every piece, keep pawns on both '
            'wings, trade pieces, and steer clear of the drawing traps. Then '
            'push the passer with the rook behind it and their king cut '
            'off. The exception: in a pawn race, or when one tempo decides, '
            'act at once.',
        tasks: [
          TaskId.killCounterplay,
          TaskId.avoidDraw,
          TaskId.createPasser,
          TaskId.pushPasser,
          TaskId.keySquares,
          TaskId.cutOffKing,
          TaskId.rookBehindPasser,
          TaskId.tradeWhenAhead,
          TaskId.centralizeKing,
        ],
      ),
      BranchDef(
        id: 'holding',
        title: 'Holding · trade pawns, stay active',
        theory:
            'Worse is not lost (Heisman: losing, trade pawns, not pieces). '
            'Stop their passer with a piece, keep their king out, activate '
            'the rook, and look for the drawing mechanisms: no pawns left, '
            'opposite bishops with the heavy pieces off, the wrong rook pawn. '
            'Pawns on your bishop\'s color can build a fortress.',
        tasks: [
          TaskId.blockPasser,
          TaskId.stopInfiltration,
          TaskId.activateRook,
          TaskId.tradePawns,
          TaskId.oppositeBishops,
          TaskId.centralizeKing,
        ],
      ),
      BranchDef(
        id: 'mate',
        title: 'Mate the lone king',
        theory:
            'Limit the king\'s space, then deliver the blow. Queen and king: '
            'shadow the king a knight\'s move away until it reaches the edge, '
            'then stop moving the queen and bring your king. Rook and king: '
            'box it in, take the opposition, check; if it sidesteps, wait '
            'with the rook along its line. Two heavy pieces: the ladder, one '
            'fences a line while the other checks on the next, and a rook '
            'the king attacks slides to the far side. Bishop and knight: '
            'drive the king to a corner of the bishop\'s color, with the '
            'knight\'s W along the edge from the wrong one. After every '
            'quiet move count its squares: none and no check is stalemate.',
        tasks: [
          TaskId.noStalemate,
          TaskId.mateBox,
          TaskId.mateEdge,
          TaskId.mateKing,
        ],
      ),
    ],
  ),

  Lens.pieceSafety: LensDef(
    lens: Lens.pieceSafety,
    wakes: 'From the first move.',
    check: QuickCheckDef(
      question: 'What does their last move threaten?',
      options: [
        CheckOption('piece', 'A piece'),
        CheckOption('king', 'My king'),
        CheckOption('nothing', 'Nothing'),
      ],
      everyPlies: 6,
      asks:
          'Every three moves or so, the habit before you move. The question '
          'follows the game: queen checks, forks and f2/f7 in the opening; '
          'overloaded defenders, hanging pieces and where their attack is '
          'heading in the middlegame; checks and loose pieces in the endgame.',
      boardReads:
          'Your pieces they win by exchange, then checks they have or two '
          'pieces pressing your king; otherwise nothing. Each follow-up '
          'question has its own count (queen checks, forking moves, '
          'attackers on f2/f7, defenders with two jobs).',
    ),
    branches: [
      BranchDef(
        id: 'piece',
        title: 'Save the piece',
        theory:
            'Something can be taken. Move it, guard it, or trade it off; '
            'then check that the move does not loosen something else.',
        tasks: [
          TaskId.saveLoose,
          TaskId.noLoosePieces,
          TaskId.forkWatch,
          TaskId.lineWatch,
        ],
      ),
      BranchDef(
        id: 'king',
        title: 'Guard the king',
        theory:
            'Checks come first in every calculation. Count theirs, keep '
            'the shield, and get the king off lines their pieces use.',
        tasks: [
          TaskId.coverChecks,
          TaskId.lineWatch,
          TaskId.makeLuft,
          TaskId.noLoosePieces,
        ],
        opening: [
          TaskId.queenChecks,
          TaskId.coverChecks,
          TaskId.guardWeakSquare,
          TaskId.noLoosePieces,
        ],
      ),
      BranchDef(
        id: 'nothing',
        title: 'Quiet · check anyway',
        theory:
            'No threat today is when the next one is prepared. Keep every '
            'piece defended and nothing valuable on an open line.',
        tasks: [
          TaskId.noLoosePieces,
          TaskId.lineWatch,
          TaskId.forkWatch,
          TaskId.coverChecks,
        ],
        opening: [
          TaskId.queenChecks,
          TaskId.forkWatch,
          TaskId.guardWeakSquare,
          TaskId.noLoosePieces,
        ],
      ),
      BranchDef(
        id: 'fork',
        title: 'Fork alert',
        theory:
            'A fork needs two targets on squares one piece can hit at once. '
            'Move one target, guard the landing square, or give the forker '
            'nowhere safe to land.',
        tasks: [TaskId.forkWatch, TaskId.saveLoose, TaskId.noLoosePieces],
      ),
      BranchDef(
        id: 'weak',
        title: 'Guard the weak square',
        theory:
            'In the opening f2 and f7 are guarded only by the king. Match '
            'every attacker with a defender, castle, or block the line.',
        tasks: [
          TaskId.guardWeakSquare,
          TaskId.queenChecks,
          TaskId.noLoosePieces,
        ],
      ),
      BranchDef(
        id: 'overload',
        title: 'Overloaded defender',
        theory:
            'One piece guarding two things is a target: one capture and the '
            'other falls. Add a second guard or move one of its charges.',
        tasks: [
          TaskId.relieveDefender,
          TaskId.saveLoose,
          TaskId.noLoosePieces,
          TaskId.lineWatch,
        ],
      ),
    ],
  ),
  Lens.coordination: LensDef(
    lens: Lens.coordination,
    wakes: 'Once three minor pieces are out.',
    check: QuickCheckDef(
      question: 'Where should your pieces gather?',
      options: [
        CheckOption('queenside', 'Queenside'),
        CheckOption('center', 'Center'),
        CheckOption('kingside', 'Kingside'),
      ],
      everyPlies: 10,
      asks: 'Every five moves or so.',
      boardReads:
          'The sector where most of your pieces already aim at their camp.',
    ),
    branches: [
      BranchDef(
        id: 'queenside',
        title: 'Gather on the queenside',
        theory:
            'The queenside fight runs on the b- and c-files: double the '
            'rooks there, aim a knight at c5 or b5, and get a rook to the '
            '7th once the file opens. Keep every piece defended on the way.',
        tasks: [
          TaskId.gatherPieces,
          TaskId.formBattery,
          TaskId.rookOpenFile,
          TaskId.rookSeventh,
          TaskId.noLoosePieces,
        ],
        endgame: [
          TaskId.activateRook,
          TaskId.centralizeKing,
          TaskId.rookBehindPasser,
          TaskId.noLoosePieces,
        ],
      ),
      BranchDef(
        id: 'center',
        title: 'Gather in the center',
        theory:
            'Central pieces reach both wings: put a knight in the center, '
            'rooks on the d- and e-files, connect them, and keep the knights '
            'off the rim.',
        tasks: [
          TaskId.gatherPieces,
          TaskId.centralKnight,
          TaskId.connectRooks,
          TaskId.knightRim,
          TaskId.noLoosePieces,
        ],
        endgame: [
          TaskId.activateRook,
          TaskId.centralizeKing,
          TaskId.rookBehindPasser,
          TaskId.noLoosePieces,
        ],
      ),
      BranchDef(
        id: 'kingside',
        title: 'Gather on the kingside',
        theory:
            'Never attack alone: a queen-and-bishop battery at h7 (h2), a '
            'knight on f5 or g5, a rook lifted or sent to the 7th. Three '
            'pieces aiming at one sector beat two defenders.',
        tasks: [
          TaskId.gatherPieces,
          TaskId.formBattery,
          TaskId.rookSeventh,
          TaskId.worstPiece,
          TaskId.noLoosePieces,
        ],
        endgame: [
          TaskId.activateRook,
          TaskId.centralizeKing,
          TaskId.rookBehindPasser,
          TaskId.noLoosePieces,
        ],
      ),
    ],
  ),
  Lens.pawnStructure: LensDef(
    lens: Lens.pawnStructure,
    wakes: 'Once three minor pieces are out.',
    check: QuickCheckDef(
      question: 'Whose pawns are healthier?',
      options: [
        CheckOption('better', 'Mine'),
        CheckOption('even', 'Even'),
        CheckOption('worse', 'Theirs'),
      ],
      everyPlies: 12,
      asks:
          'Every six moves or so, and sooner after a pawn trade. When a '
          'named structure forms (isolated or hanging pawns, Carlsbad, '
          'Maroczy bind, a locked chain) it asks you to name it instead, '
          'and the structure\'s plan becomes the tasks.',
      boardReads:
          'Pawn islands plus isolated, doubled and backward pawns for each '
          'side; two or more apart is a real difference.',
    ),
    branches: [
      BranchDef(
        id: 'better',
        title: 'Better pawns · exploit them',
        theory:
            'Fix their weak pawn, blockade it, pile up on it, and steer '
            'toward an endgame where structure decides.',
        tasks: [
          TaskId.blockadePawn,
          TaskId.winWeakPawn,
          TaskId.hitBackward,
          TaskId.keepStructure,
          TaskId.islandWatch,
        ],
        endgame: [
          TaskId.winWeakPawn,
          TaskId.blockadePawn,
          TaskId.centralizeKing,
          TaskId.islandWatch,
        ],
      ),
      BranchDef(
        id: 'even',
        title: 'Even · keep it healthy',
        theory:
            'Do not hand them a target: no new isolated or doubled pawns, '
            'and turn a healthy majority into a passed pawn.',
        tasks: [
          TaskId.keepStructure,
          TaskId.islandWatch,
          TaskId.useMajority,
          TaskId.gainSpace,
        ],
        endgame: [
          TaskId.useMajority,
          TaskId.createPasser,
          TaskId.islandWatch,
          TaskId.keepStructure,
        ],
      ),
      BranchDef(
        id: 'worse',
        title: 'Worse pawns · activity first',
        theory:
            'Weak pawns matter most in the endgame, so keep pieces on, guard '
            'the weak pawn with a piece, and make your pieces work harder.',
        tasks: [
          TaskId.defendWeakPawn,
          TaskId.avoidTrades,
          TaskId.worstPiece,
          TaskId.keepStructure,
        ],
        endgame: [
          TaskId.defendWeakPawn,
          TaskId.centralizeKing,
          TaskId.activateRook,
          TaskId.tradePawns,
        ],
      ),
      BranchDef(
        id: 'iqp',
        title: 'Isolated pawn · play for activity',
        theory:
            'Your d-pawn has no neighbours, but it gives your pieces the '
            'e5 and c5 squares and open lines. Keep pieces on, post a '
            'knight on the outpost beside it, and push it when your pieces '
            'are ready: in the endgame it is only a weakness.',
        tasks: [
          TaskId.occupyOutpost,
          TaskId.freeIqp,
          TaskId.avoidTrades,
          TaskId.defendWeakPawn,
        ],
        endgame: [
          TaskId.defendWeakPawn,
          TaskId.centralizeKing,
          TaskId.activateRook,
        ],
      ),
      BranchDef(
        id: 'vsIqp',
        title: 'Against the isolated pawn · blockade & trade',
        theory:
            'Nimzowitsch: first restrain, then blockade, then destroy. Put '
            'a piece (ideally a knight) on the square in front of it, trade '
            'pieces to take away its activity, then win it in the endgame.',
        tasks: [TaskId.blockadePawn, TaskId.tradeDown, TaskId.winWeakPawn],
        endgame: [
          TaskId.blockadePawn,
          TaskId.winWeakPawn,
          TaskId.centralizeKing,
        ],
      ),
      BranchDef(
        id: 'hanging',
        title: 'Hanging pawns · keep them mobile',
        theory:
            'Side by side on the 4th rank they control the center, but if '
            'one advances the other is left backward. Guard them with '
            'pieces, keep pieces on, and push only when it wins something.',
        tasks: [TaskId.defendWeakPawn, TaskId.avoidTrades, TaskId.prepareBreak],
        endgame: [
          TaskId.defendWeakPawn,
          TaskId.centralizeKing,
          TaskId.activateRook,
        ],
      ),
      BranchDef(
        id: 'vsHanging',
        title: 'Against hanging pawns · make one advance',
        theory:
            'Pressure them with rooks on the c- and d-files until one has '
            'to advance, then blockade the square in front and hit the '
            'pawn left behind.',
        tasks: [
          TaskId.tradeDown,
          TaskId.blockadePawn,
          TaskId.hitBackward,
          TaskId.winWeakPawn,
        ],
        endgame: [
          TaskId.blockadePawn,
          TaskId.winWeakPawn,
          TaskId.centralizeKing,
        ],
      ),
      BranchDef(
        id: 'minority',
        title: 'Carlsbad · minority attack',
        theory:
            'Your two queenside pawns attack their three. Push the b-pawn '
            'to b5 and trade it on c6: they are left with a weak c-pawn on '
            'a half-open file, and your rooks go after it.',
        tasks: [
          TaskId.minorityAttack,
          TaskId.rookOpenFile,
          TaskId.hitBackward,
          TaskId.winWeakPawn,
        ],
        endgame: [
          TaskId.winWeakPawn,
          TaskId.activateRook,
          TaskId.centralizeKing,
        ],
      ),
      BranchDef(
        id: 'vsMinority',
        title: 'Carlsbad · play on the other wing',
        theory:
            'Their minority attack is coming on the queenside. Meet b5 '
            'with a pawn that keeps your structure healthy, and make your '
            'own play: the e4 outpost and the kingside.',
        tasks: [TaskId.stopBreak, TaskId.occupyOutpost, TaskId.keepStructure],
        endgame: [
          TaskId.defendWeakPawn,
          TaskId.centralizeKing,
          TaskId.activateRook,
        ],
      ),
      BranchDef(
        id: 'maroczy',
        title: 'Maroczy bind · keep the clamp',
        theory:
            'Your c- and e-pawns stop their b5 and d5 freeing breaks. '
            'Keep pieces on (the cramped side wants trades), watch those '
            'two breaks, and use the extra space.',
        tasks: [TaskId.stopBreak, TaskId.avoidTrades, TaskId.gainSpace],
        endgame: [
          TaskId.useMajority,
          TaskId.centralizeKing,
          TaskId.islandWatch,
        ],
      ),
      BranchDef(
        id: 'vsMaroczy',
        title: 'Against the bind · trade and break',
        theory:
            'You are cramped: trade pieces, especially the knights that '
            'eye d5, put a knight on the d4 outpost, and prepare the b5 or '
            'd5 break to free yourself.',
        tasks: [TaskId.tradeForAir, TaskId.occupyOutpost, TaskId.prepareBreak],
        endgame: [
          TaskId.centralizeKing,
          TaskId.activateRook,
          TaskId.keepStructure,
        ],
      ),
      BranchDef(
        id: 'chain',
        title: 'Locked chain · hit the base',
        theory:
            'Nimzowitsch: attack a pawn chain at its base, and play on the '
            'side your own chain points to. Prepare your break, stop '
            'theirs, and use the space in front of your chain.',
        tasks: [TaskId.prepareBreak, TaskId.stopBreak, TaskId.gainSpace],
        endgame: [
          TaskId.prepareBreak,
          TaskId.bishopGuardsPawns,
          TaskId.centralizeKing,
        ],
      ),
    ],
  ),
  Lens.initiative: LensDef(
    lens: Lens.initiative,
    wakes: 'From the first moves, until the endgame.',
    check: QuickCheckDef(
      question: 'Who has the initiative?',
      options: [
        CheckOption('mine', 'Me'),
        CheckOption('none', 'Nobody'),
        CheckOption('theirs', 'Them'),
      ],
      everyPlies: 8,
      asks: 'Every four moves or so.',
      boardReads:
          'Development lead, pieces each side threatens to win, and checks: '
          'a lead of two in development or a live threat is the initiative.',
    ),
    branches: [
      BranchDef(
        id: 'mine',
        title: 'Keep the initiative',
        theory:
            'Use the lead before it fades: keep making threats (each one '
            'wins a tempo) and open the center while their king is still '
            'there.',
        tasks: [
          TaskId.makeThreat,
          TaskId.hitEarlyQueen,
          TaskId.openCenterLead,
          TaskId.developLead,
          TaskId.noLoosePieces,
        ],
      ),
      BranchDef(
        id: 'none',
        title: 'Seize it',
        theory:
            'Nobody is pressing. Develop with a threat, finish development '
            'before they do, and get the king safe first.',
        tasks: [
          TaskId.developLead,
          TaskId.hitEarlyQueen,
          TaskId.makeThreat,
          TaskId.castleNow,
        ],
      ),
      BranchDef(
        id: 'theirs',
        title: 'Blunt their initiative',
        theory:
            'They are making the threats. Castle, trade their most active '
            'piece, and keep nothing loose for them to hit.',
        tasks: [
          TaskId.castleNow,
          TaskId.saveLoose,
          TaskId.tradeAttacker,
          TaskId.noLoosePieces,
        ],
      ),
    ],
  ),
  Lens.advantage: LensDef(
    lens: Lens.advantage,
    wakes: 'Once the opening is over.',
    check: QuickCheckDef(
      question: 'Who is better here?',
      options: [
        CheckOption('ahead', 'Me'),
        CheckOption('even', 'Even'),
        CheckOption('behind', 'Them'),
      ],
      everyPlies: 10,
      asks: 'Every five moves or so, and sooner when material changes.',
      boardReads:
          'Settled material (pending recaptures counted): two points or '
          'more is a real edge.',
    ),
    branches: [
      BranchDef(
        id: 'ahead',
        title: 'Ahead · convert',
        theory:
            'Kill counterplay first, trade pieces but keep pawns, and when '
            'one weakness holds, create a second one on the other wing.',
        tasks: [
          TaskId.killCounterplay,
          TaskId.tradeWhenAhead,
          TaskId.secondWeakness,
          TaskId.rookSeventh,
          TaskId.keepPawns,
        ],
        endgame: [
          TaskId.killCounterplay,
          TaskId.avoidDraw,
          TaskId.keepPawns,
          TaskId.secondWeakness,
          TaskId.tradeWhenAhead,
        ],
      ),
      BranchDef(
        id: 'even',
        title: 'Level · make an imbalance',
        theory:
            'Equal positions are won by creating something: an outpost, a '
            'break, or a better piece.',
        tasks: [TaskId.claimHole, TaskId.prepareBreak, TaskId.worstPiece],
        endgame: [
          TaskId.centralizeKing,
          TaskId.stopInfiltration,
          TaskId.createPasser,
          TaskId.islandWatch,
        ],
      ),
      BranchDef(
        id: 'behind',
        title: 'Behind · make it hard',
        theory:
            'Worse is not lost. Keep pieces on, make threats, trade their '
            'best piece, and look for opposite-colored bishops.',
        tasks: [
          TaskId.makeThreat,
          TaskId.avoidTrades,
          TaskId.oppositeBishops,
          TaskId.worstPiece,
        ],
        endgame: [
          TaskId.tradePawns,
          TaskId.blockPasser,
          TaskId.activateRook,
          TaskId.oppositeBishops,
        ],
      ),
    ],
  ),
  Lens.counterplay: LensDef(
    lens: Lens.counterplay,
    wakes: 'After the first moves, in every stage of the game.',
    check: QuickCheckDef(
      question: 'What is wrong with their position?',
      options: [
        CheckOption('tempo', 'Lost time'),
        CheckOption('king', 'Their king'),
        CheckOption('pawns', 'Weak pawns'),
        CheckOption('pieces', 'Loose pieces'),
      ],
      everyPlies: 8,
      asks:
          'Every four moves or so, a little less often at higher levels. '
          'Between reads it asks about one flaw at a time: their '
          'development, their castling, your checks, their pawn islands, '
          'their loose pieces.',
      boardReads:
          'Their loose pieces first, then a king stuck in the center or '
          'under pressure, then lost tempi in the opening (a piece moved '
          'twice, an early queen, development behind), then weak pawns '
          'and pawn islands. Higher levels need a bigger flaw to count.',
    ),
    branches: [
      BranchDef(
        id: 'tempo',
        title: 'Lost time · develop, then strike',
        theory:
            'They spent tempi on one piece or on the queen. Develop with '
            'threats, castle, and open the center before they catch up.',
        tasks: [
          TaskId.cashTempo,
          TaskId.hitEarlyQueen,
          TaskId.castleNow,
          TaskId.openCenterLead,
          TaskId.makeThreat,
        ],
      ),
      BranchDef(
        id: 'king',
        title: 'Their king · keep it in the crossfire',
        theory:
            'A king in the center or behind a broken shield is a target. '
            'Take away its castling, open files toward it, count your '
            'checks, and look for the sacrifice that opens it up.',
        tasks: [
          TaskId.stopCastling,
          TaskId.openCenterLead,
          TaskId.makeThreat,
          TaskId.removeDefender,
          TaskId.greekGift,
          TaskId.undermineShield,
          TaskId.mateNet,
        ],
        endgame: [TaskId.hitLoose, TaskId.winWeakPawn, TaskId.cutOffKing],
      ),
      BranchDef(
        id: 'pawns',
        title: 'Weak pawns · the long game',
        theory:
            'Doubled, isolated and backward pawns, and every extra pawn '
            'island, are targets that cannot run. Fix them with a blockade, '
            'pile up, trade the pieces that guard them, and win them in '
            'the endgame.',
        tasks: [
          TaskId.punishPawns,
          TaskId.blockadePawn,
          TaskId.hitBackward,
          TaskId.secondWeakness,
          TaskId.tradeDown,
        ],
        endgame: [
          TaskId.winWeakPawn,
          TaskId.blockadePawn,
          TaskId.centralizeKing,
          TaskId.secondWeakness,
        ],
      ),
      BranchDef(
        id: 'pieces',
        title: 'Loose pieces · hit them',
        theory:
            'Undefended and shut-in pieces are the raw material of tactics. '
            'Hit the loose one with tempo, and keep the bad one shut in so '
            'they play a piece down.',
        tasks: [TaskId.hitLoose, TaskId.makeThreat, TaskId.paralyze],
      ),
      BranchDef(
        id: 'nothing',
        title: 'No flaw yet · keep asking',
        theory:
            'Strong moves leave few flaws, but every move changes something. '
            'Ask what their last move gave up, and keep their bad pieces '
            'bad.',
        tasks: [
          TaskId.hitLoose,
          TaskId.punishPawns,
          TaskId.paralyze,
          TaskId.makeThreat,
        ],
      ),
    ],
  ),
};

extension ObjectiveDefX on Lens {
  LensDef get def => lensDefs[this]!;
}
