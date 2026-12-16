// i18n: content

import 'package:chessdex/i18n/i18n.dart';

/// A player, author or teacher whose idea ChessDex teaches. Every text that
/// uses one of their ideas names them; the Database links each person to
/// the keywords their ideas live under, and each keyword back to them.
enum ChessPerson {
  steinitz(
    name: 'Steinitz',
    full: 'Wilhelm Steinitz',
    known: 'First World Champion (1886 to 1894)',
    about:
        'Born in Prague in 1836, he played in Vienna, London and New York '
        'and became the first official World Champion in 1886, holding the '
        'title until 1894.',
    ideas:
        'He introduced the first theory of positional play in the 1880s, in '
        'his columns and The Modern Chess Instructor (1889). A game is won '
        'by piling up small advantages, such as weak squares, and the side '
        'with the advantage must attack or lose it.',
    keywords: ['weak', 'advantage', 'attack', 'initiative'],
  ),
  tarrasch(
    name: 'Tarrasch',
    full: 'Siegbert Tarrasch',
    known: 'Teacher of the classical school',
    about:
        'A German doctor and one of the strongest players of the 1890s, '
        'called the teacher of Germany for the clear rules in his books.',
    ideas:
        'He turned Steinitz\'s theory into rules club players could use, '
        'in books such as The Game of Chess (1931). He taught that rooks '
        'belong behind passed pawns, and that cramped positions bear the '
        'germs of defeat.',
    keywords: ['rook', 'passed', 'space'],
  ),
  nimzowitsch(
    name: 'Nimzowitsch',
    full: 'Aron Nimzowitsch',
    known: 'Author of My System (1925)',
    about:
        'Born in Riga in 1886, he was among the best players in the world in '
        'the late 1920s and a leader of the hypermodern school.',
    ideas:
        'He introduced prophylaxis, the blockade and overprotection in My '
        'System (1925). There he taught to restrain a weak pawn, blockade '
        'it, then destroy it; to use outposts, open files and the 7th rank; '
        'and to attack a pawn chain at its base. He wrote that a passed pawn '
        'has a lust to expand.',
    keywords: ['defend', 'outpost', 'file', 'rank', 'passed', 'weak'],
  ),
  capablanca(
    name: 'Capablanca',
    full: 'José Raúl Capablanca',
    known: 'World Champion (1921 to 1927)',
    about:
        'A Cuban prodigy who became World Champion in 1921, famous for '
        'simple, almost effortless play and endgame technique.',
    ideas:
        'He taught studying the endgame first in Chess Fundamentals (1921), '
        'including the bishop rule: in the ending, put your pawns on the '
        'other color from your bishop. The term pawn islands is credited to '
        'him: the fewer, the better.',
    keywords: ['island', 'bishop', 'endgame'],
  ),
  philidor(
    name: 'Philidor',
    full: 'François-André Danican Philidor',
    known: 'Author of Analyse du jeu des Échecs (1749)',
    about:
        'A French opera composer of the 1700s who was also the strongest '
        'chess player of his time.',
    ideas:
        'He wrote in Analyse du jeu des Échecs (1749) that pawns are the '
        'soul of chess, the first book to put pawn play at the center of '
        'strategy. The rook-ending defense he analyzed, holding the 6th '
        'rank and then checking from behind, is still called the Philidor '
        'position.',
    keywords: ['pawn', 'structure', 'defend'],
  ),
  lucena(
    name: 'Lucena',
    full: 'Luis Ramírez de Lucena',
    known: 'Author of an early printed chess book (1497)',
    about:
        'A Spanish author whose Repetición de Amores y Arte de Ajedrez '
        '(1497) is one of the oldest printed chess books.',
    ideas:
        'His name was given to the Lucena position, the winning rook ending '
        'where the rook builds a bridge to shelter its king from checks. It '
        'does not appear in his book: it was first printed by Salvio in '
        '1634, but it carries his name.',
    keywords: ['endgame', 'rook'],
  ),
  greco(
    name: 'Greco',
    full: 'Gioachino Greco',
    known: 'Player and author (1620s)',
    about:
        'An Italian player who made his living at chess in the courts of '
        'Europe. His manuscripts of short, sharp games were copied for '
        'centuries.',
    ideas:
        'His games from around 1619 show the Greek gift: a bishop sacrificed '
        'on h7, then the knight jumps to g5 and the queen to h5 against the '
        'castled king.',
    keywords: ['attack', 'king'],
  ),
  fine(
    name: 'Fine',
    full: 'Reuben Fine',
    known: 'Author of Basic Chess Endings (1941)',
    about:
        'An American grandmaster, one of the top players in the world in the '
        'late 1930s, who later became a psychologist.',
    ideas:
        'He taught in Basic Chess Endings (1941), the standard endgame '
        'reference for decades, that in the endgame the king is a fighting '
        'piece.',
    keywords: ['king', 'endgame'],
  ),
  shereshevsky(
    name: 'Shereshevsky',
    full: 'Mikhail Shereshevsky',
    known: 'Author of Endgame Strategy',
    about: 'A Belarusian trainer and author from the Soviet chess school.',
    ideas:
        'He set out the principles of endgame play in his book Endgame '
        'Strategy, among them do not hurry, and the principle of two '
        'weaknesses: one weakness can be defended, two on different wings '
        'cannot.',
    keywords: ['endgame', 'advantage', 'weak'],
  ),
  dvoretsky(
    name: 'Dvoretsky',
    full: 'Mark Dvoretsky',
    known: 'Trainer of world-class players',
    about:
        'A Russian trainer (1947 to 2016), widely seen as the best of his '
        'era, whose students included Yusupov and Dolmatov.',
    ideas:
        'He made prophylactic thinking a habit to train, in books such as '
        'Secrets of Chess Training: before choosing your move, ask what '
        'your opponent wants.',
    keywords: ['defend', 'counterplay'],
  ),
  silman(
    name: 'Silman',
    full: 'Jeremy Silman',
    known: 'Author of How to Reassess Your Chess',
    about:
        'An American International Master and one of the best-known chess '
        'teachers and authors.',
    ideas:
        'He introduced imbalances in How to Reassess Your Chess (first '
        'published 1976): find the differences between the two sides and '
        'plan around them. He judged a bishop by its own center pawns, and '
        'taught that the side with more space avoids trades while the '
        'cramped side seeks them.',
    keywords: ['middlegame', 'bishop', 'space'],
  ),
  nunn(
    name: 'Nunn',
    full: 'John Nunn',
    known: 'Grandmaster and author',
    about:
        'An English grandmaster, among the top ten players in the world in '
        'the 1980s, and a world champion problem solver.',
    ideas:
        'He coined LPDO, loose pieces drop off, in Secrets of Practical '
        'Chess (1998): almost every tactic starts from an undefended piece.',
    keywords: ['piece', 'weak'],
  ),
  heisman(
    name: 'Heisman',
    full: 'Dan Heisman',
    known: 'Chess teacher and author',
    about:
        'An American chess teacher known for his long-running Novice Nook '
        'column, written for improving players.',
    ideas:
        'He taught the habit of asking "Is it safe?" before every move, '
        'checking their checks, captures and threats, and called playing '
        'with that habit real chess.',
    keywords: ['safety', 'piece'],
  ),
  aagaard(
    name: 'Aagaard',
    full: 'Jacob Aagaard',
    known: 'Grandmaster and trainer',
    about:
        'A Danish-born grandmaster living in Scotland, a trainer of top '
        'players and co-founder of the publisher Quality Chess.',
    ideas:
        'He introduced three questions to ask in quiet positions in '
        'Grandmaster Preparation: Positional Play (2013): where are the '
        'weaknesses, which is the worst piece, and what does the opponent '
        'want?',
    keywords: ['weak', 'maneuver', 'counterplay'],
  );

  const ChessPerson({
    required this._name,
    required this._full,
    required this._known,
    required this._about,
    required this._ideas,
    required this.keywords,
  });

  final String _name;
  final String _full;
  final String _known;
  final String _about;
  final String _ideas;

  /// The name texts credit them by.
  String get name => tr(_name);

  /// [name] in English, for keys and lookups.
  String get nameEn => _name;
  String get full => tr(_full);

  /// What they are known as, in a line.
  String get known => tr(_known);

  /// Who they were, in a sentence or two.
  String get about => tr(_about);

  /// The ideas of theirs ChessDex uses: what they introduced or taught,
  /// and where.
  String get ideas => tr(_ideas);

  /// Keyword ids their ideas live under.
  final List<String> keywords;

  /// People whose ideas live under keyword [id].
  static List<ChessPerson> behind(String id) => [
    for (final p in values)
      if (p.keywords.contains(id)) p,
  ];
}
