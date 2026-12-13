// Objectives are directions in learning (maneuvering, defending, ...). Each
// one reads the board (and the player's one-click quick checks) into a
// branch, and each branch arms a few live tasks that complete, re-arm and
// hand over to each other as the game moves. IDs here are persisted (store,
// coach sets): rename with care.

/// A direction in learning the player trains. Coaches carry two or three.
enum Objective {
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
  endgame;

  static Objective? byName(String? name) => values
      .where((c) => c.name == (name == 'blunderCheck' ? 'pieceSafety' : name))
      .firstOrNull;

  String get label => switch (this) {
    Objective.fundamentals => 'Fundamentals',
    Objective.pieceSafety => 'Piece safety',
    Objective.maneuvering => 'Maneuvering',
    Objective.coordination => 'Coordination',
    Objective.space => 'Space & squares',
    Objective.pawnStructure => 'Pawn structure',
    Objective.initiative => 'Initiative',
    Objective.attacking => 'Attacking',
    Objective.defending => 'Defending',
    Objective.advantage => 'Converting',
    Objective.endgame => 'Endgame',
  };

  /// One-word chip text (always fits on one line).
  String get chip => switch (this) {
    Objective.fundamentals => 'FUNDAMENTALS',
    Objective.pieceSafety => 'PIECE SAFETY',
    Objective.maneuvering => 'MANEUVERING',
    Objective.coordination => 'COORDINATION',
    Objective.space => 'SPACE',
    Objective.pawnStructure => 'PAWNS',
    Objective.initiative => 'INITIATIVE',
    Objective.attacking => 'ATTACKING',
    Objective.defending => 'DEFENDING',
    Objective.advantage => 'CONVERTING',
    Objective.endgame => 'ENDGAME',
  };

  String get blurb => switch (this) {
    Objective.fundamentals => 'Develop, castle, keep the king sheltered.',
    Objective.pieceSafety =>
      'Checks, captures, threats; no loose pieces. Every move.',
    Objective.maneuvering =>
      'Open or closed decides the pieces: bishops on lines, knights on posts.',
    Objective.coordination =>
      'Pieces that guard each other and aim at the same target.',
    Objective.space => 'Count the squares you own; weak squares are targets.',
    Objective.pawnStructure =>
      'Healthy pawns, weak pawns, majorities: the skeleton of the game.',
    Objective.initiative =>
      'Use tempo: threats, a development lead, an uncastled king.',
    Objective.attacking =>
      'Pick a wing, mass pieces, open a route, watch the other wing.',
    Objective.defending =>
      'Prophylaxis: close the entry squares and kill counterplay.',
    Objective.advantage =>
      'Ahead: kill counterplay and trade down. Behind: make it hard.',
    Objective.endgame => 'Active king, passed pawns, weak pawns, rooks.',
  };

  /// The idea behind it, for the Database.
  String get theory => switch (this) {
    Objective.fundamentals =>
      'The opening checklist every coach starts with: bring the knights and '
          'bishops out, put a pawn in the center, and castle before the '
          'center opens. Afterwards the job is the shelter: the pawns in '
          'front of a castled king are its walls, so move them only with a '
          'reason, give the king one flight square against back-rank mates, '
          'and connect the rooks. Leave the queen home until the minor '
          'pieces are out: an early queen gets chased with tempo.',
    Objective.pieceSafety =>
      'Most games below master level are decided by blunders, not brilliant '
          'play. The habit (Heisman\'s "real chess", the three-second check): '
          'before every move ask what their last move changed, list their '
          'checks, captures and threats, and count your loose pieces. Nunn\'s '
          'rule is LPDO, loose pieces drop off: almost every fork and double '
          'attack needs an undefended target. Watch the geometry too: a king '
          'or queen on the same line as their rook or bishop is a pin or '
          'skewer waiting to happen.',
    Objective.maneuvering =>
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
          'about space: the cramped side cannot switch wings as fast as the '
          'side with room.',
    Objective.coordination =>
      'Coordinated pieces multiply each other\'s strength: they protect '
          'one another, aim at one target, and never block each other\'s '
          'lines. Batteries (queen and bishop on a diagonal, doubled rooks '
          'on a file) turn pressure into threats. Most attacks that fail '
          'fail because one piece arrived alone, and loose, unprotected '
          'pieces are the raw material of the opponent\'s tactics.',
    Objective.space =>
      'Space is the territory your pawns guard in the other half of the '
          'board. Silman\'s rules: the side with more space avoids trades '
          'and uses the room to shift pieces and prepare a breakthrough; '
          'the cramped side trades pieces to breathe and looks for a '
          'freeing break. When space is even the fight is for single '
          'squares: holes their pawns can never cover, and weak pawns you '
          'can blockade (Nimzowitsch: a piece in front of a weak pawn both '
          'stops it and cramps the position behind it).',
    Objective.pawnStructure =>
      'Pawns cannot move back, so every pawn move is a permanent decision '
          '(Philidor: pawns are the soul of chess). Count pawn islands, '
          'isolated, doubled and backward pawns. With the healthier '
          'structure, fix their weak pawns and head for an endgame, where '
          'they fall. With the worse one, seek activity, defend the weak '
          'pawn with pieces and keep pieces on. A healthy majority becomes '
          'a passed pawn.',
    Objective.initiative =>
      'The initiative is the right to make threats. A lead in development '
          'is temporary: open the lines your pieces can use first, '
          'especially toward a king still in the center, and develop with '
          'threats so the opponent must answer instead of catching up. When '
          'they have the initiative, get your king safe and trade their most '
          'active piece; every forced reply you make is a tempo they keep.',
    Objective.attacking =>
      'Attack on one wing at a time, usually where your pawn chain points '
          'or where their king lives (Nimzowitsch: you have more space '
          'there). An attack needs more of your pieces than their '
          'defenders, a route in (an open or half-open file, often made by '
          'a pawn lever), and a target: a weak pawn, a hole near the king, '
          'or an overextended pawn. While you attack, keep one eye on the '
          'other wing: counterplay there is how attacks get punished.',
    Objective.defending =>
      'Defending is not passive. Prophylaxis (Nimzowitsch, Dvoretsky: '
          '"what does my opponent want?") means covering the squares their '
          'pieces want to enter, contesting the files they open, trading '
          'their most active attacker, and stopping their freeing breaks '
          'before they happen. You can defend while attacking: lock one '
          'wing and play on the other. And defense turns into attack: the '
          'weaknesses they create to get at you (opened files, advanced '
          'pawns, holes) become your staging points for the counterattack.',
    Objective.advantage =>
      'An advantage only counts once it is converted. Ahead: reduce '
          'counterplay first, trade pieces but not pawns, and when one '
          'weakness can be defended create a second one on the other wing '
          '(the principle of two weaknesses). Behind: worse is not lost. '
          'Keep pieces on and stay active, create threats so every move '
          'costs them thought, trade their best piece, and look for drawing '
          'mechanisms such as opposite-colored bishops.',
    Objective.endgame =>
      'With the queens and most pieces gone, the king becomes a fighting '
          'piece, passed pawns must be pushed, and weak pawns fall. '
          'Centralize the king first, create and escort a passer, put '
          'rooks behind passed pawns (Tarrasch), take the opposition in '
          'king-and-pawn endings, and when ahead trade pieces, not pawns. '
          'Rook endings are the most common of all: the rook belongs on '
          'the 7th rank or cutting off the enemy king.',
  };
}

/// One answer of a quick check.
class CheckOption {
  const CheckOption(this.id, this.label);
  final String id;
  final String label;
}

/// The recurring one-click read that steers an objective's branch.
class QuickCheckDef {
  const QuickCheckDef({
    required this.question,
    required this.options,
    required this.everyPlies,
    required this.asks,
    required this.boardReads,
  });

  final String question;
  final List<CheckOption> options;

  /// Plies between asks (0: once, unless the board makes it moot).
  final int everyPlies;

  /// When it comes up (Database).
  final String asks;

  /// What the board compares the answer with (Database).
  final String boardReads;
}

/// One way an objective can go, and the tasks it arms.
class BranchDef {
  const BranchDef({
    required this.id,
    required this.title,
    required this.theory,
    required this.tasks,
    this.opening = const [],
  });

  final String id;
  final String title;
  final String theory;
  final List<TaskId> tasks;

  /// Tasks while the game is still in the opening (empty: same as [tasks]).
  final List<TaskId> opening;
}

class ObjectiveDef {
  const ObjectiveDef({
    required this.objective,
    required this.check,
    required this.wakes,
    required this.branches,
  });

  final Objective objective;
  final QuickCheckDef check;

  /// When the objective is live (Database).
  final String wakes;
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
  fianchettoLever;

  TaskKind get kind => switch (this) {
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

  String get title => switch (this) {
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
    TaskId.claimHole => 'Claim a hole in their camp',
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
  };

  /// Why it matters.
  String get why => switch (this) {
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
      'Silman: trade the bad bishop, or get it outside the pawn chain.',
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
      'Cramped pieces cannot switch wings as fast as the side with room.',
    TaskId.worstPiece => 'A team is only as strong as its worst piece.',
    TaskId.massAttack => 'Attack with more pieces than they defend with.',
    TaskId.openRoute =>
      'Without an open file an attack has no way in. A pawn lever makes one.',
    TaskId.rookRoute => 'An exposed file is an attacking route for rooks.',
    TaskId.hitWeakSpot => 'Attacks need a target: a weak pawn or a hole.',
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
      'Every trade gives the other side room and simpler defense.',
    TaskId.gainSpace => 'A supported pawn in their half annexes squares.',
    TaskId.claimHole => 'A hole is a permanent home for your piece.',
    TaskId.blockadePawn =>
      'A blockader stops the pawn and cramps the pieces behind it.',
    TaskId.tradeForAir => 'Cramped: trades relieve the squeeze.',
    TaskId.centralizeKing => 'In the endgame the king is a fighting piece.',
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
      'A development lead is temporary: use it before they catch up.',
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
      'One weakness can be defended; two on different wings cannot.',
    TaskId.keepPawns =>
      'When ahead, pawns are future queens and tempi: keep them.',
    TaskId.oppositeBishops =>
      'Opposite bishops are the classic drawing mechanism when behind.',
    TaskId.knightRim =>
      'A knight on the rim is dim: from the edge it reaches half the squares.',
    TaskId.centralKnight =>
      'A central knight reaches either wing in two moves and guards both.',
    TaskId.rookSeventh =>
      'A rook on the 7th hits the pawns at home and boxes their king in.',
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
    TaskId.greekGift => 'A bishop on h7, a knight to g5 and the queen to h5 is the classic sacrifice against a castled king.',
    TaskId.fianchettoLever =>
      'The h-pawn hits g6 and opens the h-file toward a fianchettoed king.',
  };

  /// When it arms (Database).
  String get arms => switch (this) {
    TaskId.trapAhead => 'A book move nearby walks into a known trap.',
    TaskId.developMinors => 'Opening, fewer than four minor pieces out.',
    TaskId.castle => 'You can still castle; follows your king read.',
    TaskId.contestCenter => 'Opening, no pawn of yours on d4/e4/d5/e5.',
    TaskId.keepShield => 'Your king is tucked away on a wing.',
    TaskId.makeLuft =>
      'After the opening, your castled king has no free square to step to.',
    TaskId.connectRooks => 'King tucked away, both rooks on, not connected.',
    TaskId.fixBadBishop =>
      'A bishop with two or more of your center pawns on its color.',
    TaskId.aimGoodBishop =>
      'You have a good bishop and they have a hole or weak pawn on its '
          'color.',
    TaskId.longDiagonal => 'You have a bishop and none holds a long diagonal.',
    TaskId.rookOpenFile =>
      'A file is open and no rook or queen of yours is on '
          'it.',
    TaskId.occupyOutpost =>
      'A hole in their camp their pawns cannot reach and your pawn guards.',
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
      'They have a weak, overextended or hole-backed pawn on that wing.',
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
    TaskId.claimHole => 'A hole in their camp (their pawns cannot cover it).',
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
      'They have one weak pawn or hole; you need a second target.',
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
  };

  /// When it completes (for watches: when it raises the alert).
  String get done => switch (this) {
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
      'The bad bishop is traded, or it stands in front of its pawn chain '
          'with four or more squares.',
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
    TaskId.claimHole => 'A piece of yours stands on the hole.',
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
  };
}

const objectiveDefs = <Objective, ObjectiveDef>{
  Objective.fundamentals: ObjectiveDef(
    objective: Objective.fundamentals,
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
            'Knights before bishops, one move per piece, a pawn in the '
            'center, and castle to the side you read.',
        tasks: [
          TaskId.trapAhead,
          TaskId.developMinors,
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
    ],
  ),
  Objective.maneuvering: ObjectiveDef(
    objective: Objective.maneuvering,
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
            'your own center pawns, put bishops on long diagonals and heavy '
            'pieces on open files, and aim at the weak squares of the color '
            'your good bishop controls.',
        tasks: [
          TaskId.fixBadBishop,
          TaskId.aimGoodBishop,
          TaskId.longDiagonal,
          TaskId.rookOpenFile,
          TaskId.centralKnight,
          TaskId.worstPiece,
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
          TaskId.worstPiece,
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
            'cannot switch wings in time.',
        tasks: [
          TaskId.occupyOutpost,
          TaskId.supportKnight,
          TaskId.knightRim,
          TaskId.prepareBreak,
          TaskId.hitBackward,
          TaskId.spaceWatch,
          TaskId.worstPiece,
        ],
      ),
    ],
  ),
  Objective.space: ObjectiveDef(
    objective: Objective.space,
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
            'holes their pawns cannot cover and blockade their weak pawns.',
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
  Objective.attacking: ObjectiveDef(
    objective: Objective.attacking,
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
            'Mass pieces on the kingside, open a file with a pawn lever, '
            'hit the weak spot, and keep the queenside quiet.',
        tasks: [
          TaskId.massAttack,
          TaskId.greekGift,
          TaskId.fianchettoLever,
          TaskId.pawnStorm,
          TaskId.openRoute,
          TaskId.rookRoute,
          TaskId.hitWeakSpot,
          TaskId.watchCounterplay,
        ],
      ),
      BranchDef(
        id: 'queenside',
        title: 'Queenside attack',
        theory:
            'A minority attack or a pawn storm on the queenside: open the '
            'b- or c-file, hit the weak pawn it leaves, and keep the '
            'kingside locked.',
        tasks: [
          TaskId.massAttack,
          TaskId.pawnStorm,
          TaskId.openRoute,
          TaskId.rookRoute,
          TaskId.hitWeakSpot,
          TaskId.watchCounterplay,
        ],
      ),
      BranchDef(
        id: 'center',
        title: 'Central attack',
        theory:
            'Break in the center to open the d- or e-file toward a king '
            'that has not castled, or to split their position in two.',
        tasks: [
          TaskId.openCenterLead,
          TaskId.massAttack,
          TaskId.openRoute,
          TaskId.rookRoute,
          TaskId.hitWeakSpot,
          TaskId.watchCounterplay,
        ],
      ),
    ],
  ),
  Objective.defending: ObjectiveDef(
    objective: Objective.defending,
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
  Objective.endgame: ObjectiveDef(
    objective: Objective.endgame,
    wakes: 'When the endgame starts.',
    check: QuickCheckDef(
      question: 'What decides this ending?',
      options: [
        CheckOption('king', 'King'),
        CheckOption('passer', 'Passer'),
        CheckOption('weak', 'Weak pawns'),
        CheckOption('rooks', 'Rooks'),
      ],
      everyPlies: 12,
      asks: 'When the endgame starts, then every six moves or so.',
      boardReads:
          'Rooks on the board first, then passed pawns, then how far each '
          'king is from the center, then weak pawns.',
    ),
    branches: [
      BranchDef(
        id: 'king',
        title: 'King activity',
        theory:
            'March the king to the center first, then into their pawns. In '
            'pawn endings, take the opposition.',
        tasks: [
          TaskId.centralizeKing,
          TaskId.takeOpposition,
          TaskId.winWeakPawn,
          TaskId.tradeWhenAhead,
        ],
      ),
      BranchDef(
        id: 'passer',
        title: 'Passed pawns',
        theory:
            'Create a passer with your majority, push it, and put the rook '
            'behind it.',
        tasks: [
          TaskId.createPasser,
          TaskId.pushPasser,
          TaskId.rookBehindPasser,
          TaskId.tradeWhenAhead,
        ],
      ),
      BranchDef(
        id: 'weak',
        title: 'Weak pawns',
        theory:
            'Fix the weak pawn, attack it with more than they defend, and '
            'bring the king.',
        tasks: [
          TaskId.winWeakPawn,
          TaskId.blockadePawn,
          TaskId.centralizeKing,
          TaskId.tradeWhenAhead,
        ],
      ),
      BranchDef(
        id: 'rooks',
        title: 'Rook ending',
        theory:
            'The most common ending. Activate the rook before anything '
            'else (7th rank, open file), cut off their king, and put the '
            'rook behind passed pawns.',
        tasks: [
          TaskId.activateRook,
          TaskId.cutOffKing,
          TaskId.rookBehindPasser,
          TaskId.centralizeKing,
        ],
      ),
    ],
  ),

  Objective.pieceSafety: ObjectiveDef(
    objective: Objective.pieceSafety,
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
  Objective.coordination: ObjectiveDef(
    objective: Objective.coordination,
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
      ),
    ],
  ),
  Objective.pawnStructure: ObjectiveDef(
    objective: Objective.pawnStructure,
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
        ],
      ),
      BranchDef(
        id: 'even',
        title: 'Even · keep it healthy',
        theory:
            'Do not hand them a target: no new isolated or doubled pawns, '
            'and turn a healthy majority into a passed pawn.',
        tasks: [TaskId.keepStructure, TaskId.useMajority, TaskId.gainSpace],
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
      ),
      BranchDef(
        id: 'vsIqp',
        title: 'Against the isolated pawn · blockade & trade',
        theory:
            'Nimzowitsch: first restrain, then blockade, then destroy. Put '
            'a piece (ideally a knight) on the square in front of it, trade '
            'pieces to take away its activity, then win it in the endgame.',
        tasks: [TaskId.blockadePawn, TaskId.tradeDown, TaskId.winWeakPawn],
      ),
      BranchDef(
        id: 'hanging',
        title: 'Hanging pawns · keep them mobile',
        theory:
            'Side by side on the 4th rank they control the center, but if '
            'one advances the other is left backward. Guard them with '
            'pieces, keep pieces on, and push only when it wins something.',
        tasks: [TaskId.defendWeakPawn, TaskId.avoidTrades, TaskId.prepareBreak],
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
      ),
      BranchDef(
        id: 'vsMinority',
        title: 'Carlsbad · play on the other wing',
        theory:
            'Their minority attack is coming on the queenside. Meet b5 '
            'with a pawn that keeps your structure healthy, and make your '
            'own play: the e4 outpost and the kingside.',
        tasks: [TaskId.stopBreak, TaskId.occupyOutpost, TaskId.keepStructure],
      ),
      BranchDef(
        id: 'maroczy',
        title: 'Maroczy bind · keep the clamp',
        theory:
            'Your c- and e-pawns stop their ...b5 and ...d5 freeing breaks. '
            'Keep pieces on (the cramped side wants trades), watch those '
            'two breaks, and use the extra space.',
        tasks: [TaskId.stopBreak, TaskId.avoidTrades, TaskId.gainSpace],
      ),
      BranchDef(
        id: 'vsMaroczy',
        title: 'Against the bind · trade and break',
        theory:
            'You are cramped: trade pieces, especially the knights that '
            'eye d5, put a knight on the d4 outpost, and prepare ...b5 or '
            '...d5 to break the clamp.',
        tasks: [TaskId.tradeForAir, TaskId.occupyOutpost, TaskId.prepareBreak],
      ),
      BranchDef(
        id: 'chain',
        title: 'Locked chain · hit the base',
        theory:
            'Nimzowitsch: attack a pawn chain at its base, and play on the '
            'side your own chain points to. Prepare your break, stop '
            'theirs, and use the space in front of your chain.',
        tasks: [TaskId.prepareBreak, TaskId.stopBreak, TaskId.gainSpace],
      ),
    ],
  ),
  Objective.initiative: ObjectiveDef(
    objective: Objective.initiative,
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
            'Use the lead before it fades: keep making threats and open the '
            'center while their king is still there.',
        tasks: [
          TaskId.makeThreat,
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
        tasks: [TaskId.developLead, TaskId.makeThreat, TaskId.castleNow],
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
  Objective.advantage: ObjectiveDef(
    objective: Objective.advantage,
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
      ),
      BranchDef(
        id: 'even',
        title: 'Level · make an imbalance',
        theory:
            'Equal positions are won by creating something: a hole, a '
            'break, or a better piece.',
        tasks: [TaskId.claimHole, TaskId.prepareBreak, TaskId.worstPiece],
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
      ),
    ],
  ),
};

extension ObjectiveDefX on Objective {
  ObjectiveDef get def => objectiveDefs[this]!;
}
