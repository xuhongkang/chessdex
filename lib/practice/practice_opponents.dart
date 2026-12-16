// i18n: content
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/engine/practice_difficulty.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/ui/theme/app_colors.dart';

/// Skill tiers, weakest first. Beat [PracticeTier.winsToAdvance] different
/// opponents in a tier to unlock the next one.
enum PracticeTier {
  pawn('Pawn', 'First games. Everyone starts somewhere.', PixelPalette.lime),
  knight('Knight', 'Knows the rules and a trick or two.', PixelPalette.sky),
  bishop('Bishop', 'Real plans, fewer free pieces.', PixelPalette.cyan),
  rook('Rook', 'Strong regulars. Mistakes get punished.', PixelPalette.orange),
  queen('Queen', 'Experts, champions and prodigies.', PixelPalette.coin),
  king('King', 'Titled players and the final boss.', PixelPalette.mist);

  const PracticeTier(this._label, this._blurb, this.accent);
  final String _label;
  final String _blurb;
  final Color accent;

  String get label => tr(_label);
  String get blurb => tr(_blurb);

  static const winsToAdvance = 2;

  /// Pixel emblem in `assets/badges/` (see `tool/sprites/emblems.txt`).
  String get emblem => 'tier_$name';

  PracticeTier? get previous => index == 0 ? null : values[index - 1];
}

/// How an opponent treats you across the board. Shapes their lines only;
/// it is never shown as a label.
enum Attitude {
  friendly('Chats, explores ideas with you, cheers good moves.'),
  focused('Says little. Means it.'),
  teasing('Teases, boasts, and needles you, all in good fun.');

  const Attitude(this.blurb);
  final String blurb;
}

/// A practice opponent: a character with a tier, a strength, a story and a
/// mouth. Lines use the same [CoachCue] moments as coaches, always seen
/// from the player's side: [CoachCue.blunder] is *your* blunder,
/// [CoachCue.win] is *your* win, [CoachCue.theirBlunder] is the opponent's
/// own slip.
enum PracticeOpponent {
  tommy(
    title: 'Tommy',
    tier: PracticeTier.pawn,
    difficulty: PracticeDifficulty.rating250,
    rating: 243,
    attitude: Attitude.teasing,
    age: 7,
    tags: ['Cousin', 'Family', 'Energetic'],
    role: 'Your little cousin',
    blurb: 'Thinks knights can fly. Very loud about winning.',
    background: 'Learned the moves last month from a cartoon.',
    funFact: 'Declared himself chess king of the family reunion.',
    voice: 'A cocky seven-year-old. Short, loud, silly boasts.',
    accent: PixelPalette.lime,
  ),
  ellie(
    title: 'Ellie',
    tier: PracticeTier.pawn,
    difficulty: PracticeDifficulty.rating250,
    rating: 287,
    attitude: Attitude.friendly,
    age: 10,
    tags: ['Neighbor', 'Friend', 'Curious'],
    role: 'The kid next door',
    blurb: 'Asks "can I do this?" before every move. Usually the answer is no.',
    background: 'Learned last summer on her porch, from a library book.',
    funFact: 'Has given every one of her pieces a name.',
    voice:
        'A bubbly, curious ten-year-old who asks lots of questions and gets '
        'excited easily.',
    accent: PixelPalette.coin,
  ),
  kai(
    title: 'Kai',
    tier: PracticeTier.pawn,
    difficulty: PracticeDifficulty.rating500,
    rating: 476,
    attitude: Attitude.teasing,
    age: 13,
    tags: ['Classmate', 'School', 'Funny'],
    role: 'Classmate',
    blurb: 'Narrates the game like a sports commentator. Mostly wrong.',
    background: 'Plays between classes on a pocket set with two missing pawns.',
    funFact: 'Has never finished a game without commentary.',
    voice: 'A goofy classmate doing fake sports commentary.',
    accent: PixelPalette.red,
  ),
  noah(
    title: 'Noah',
    tier: PracticeTier.pawn,
    difficulty: PracticeDifficulty.rating500,
    rating: 531,
    attitude: Attitude.teasing,
    age: 15,
    tags: ['Gamer', 'Online', 'Competitive'],
    role: 'Your friend\'s older brother',
    blurb: 'Plays one-minute games online all night. Thinks that counts.',
    background: 'Thousands of bullet games online, almost no slow ones.',
    funFact: 'His username has "grandmaster" in it. He is not one.',
    voice:
        'A smug fifteen-year-old, your friend\'s older brother. Casual, '
        'competitive, brags about his online rating, secretly likes playing '
        'you.',
    accent: PixelPalette.blue,
  ),
  aisha(
    title: 'Aisha',
    tier: PracticeTier.knight,
    difficulty: PracticeDifficulty.rating750,
    rating: 712,
    attitude: Attitude.friendly,
    age: 12,
    tags: ['Classmate', 'School', 'Studious'],
    role: 'Classmate and bookworm',
    blurb: 'Reads chess books at lunch. Loves trying ideas out with you.',
    background: 'On chapter four of her first chess book. Takes notes.',
    funFact: 'Has read the same beginner book three times.',
    voice:
        'A curious, kind classmate who likes thinking out loud about ideas '
        'in general terms.',
    accent: PixelPalette.teal,
  ),
  jun(
    title: 'Jun',
    tier: PracticeTier.knight,
    difficulty: PracticeDifficulty.rating750,
    rating: 768,
    attitude: Attitude.friendly,
    age: 16,
    tags: ['Friend', 'Park', 'Fast'],
    role: 'Skater kid at the park',
    blurb: 'Rolls up between tricks. Plays fast and laughs a lot.',
    background: 'Picked it up from the regulars at the park tables.',
    funFact: 'Once played a whole game standing on his skateboard.',
    voice: 'A laid-back skater teen. Relaxed, laughs a lot, easy to impress.',
    accent: PixelPalette.cyan,
  ),
  bea(
    title: 'Bea',
    tier: PracticeTier.knight,
    difficulty: PracticeDifficulty.beginner,
    rating: 1347,
    attitude: Attitude.focused,
    age: 14,
    tags: ['Classmate', 'Chess club', 'Serious'],
    role: 'Chess club captain',
    blurb: 'Takes every game seriously. Writes down every move.',
    background: 'Takes classes on weekends and keeps every scoresheet.',
    funFact: 'Placed third at the regional scholastic championship.',
    voice: 'A serious, competitive team captain. Clipped and direct.',
    accent: PixelPalette.navy,
  ),
  okafor(
    title: 'Ms. Okafor',
    tier: PracticeTier.knight,
    difficulty: PracticeDifficulty.beginner,
    rating: 1386,
    attitude: Attitude.friendly,
    age: 41,
    tags: ['Teacher', 'School', 'Patient'],
    role: 'Math teacher, club sponsor',
    blurb: 'Treats every game like a lesson in patience.',
    background: 'Started the school chess club eleven years ago.',
    funFact: 'Has a perfect record against the other teachers.',
    voice: 'A patient, upbeat math teacher who likes counting things.',
    accent: PixelPalette.plum,
  ),
  nadia(
    title: 'Nadia',
    tier: PracticeTier.bishop,
    difficulty: PracticeDifficulty.intermediate,
    rating: 1462,
    attitude: Attitude.friendly,
    age: 27,
    tags: ['Artist', 'Subway', 'Aggressive'],
    role: 'Street artist',
    blurb: 'Paints murals by day, plays by the subway at night.',
    background:
        'Taught herself from library books and late-night online games.',
    funFact: 'Painted a famous chess game as a mural downtown.',
    voice: 'An artsy, warm painter who talks about shapes and color.',
    accent: PixelPalette.sky,
  ),
  marcus(
    title: 'Marcus',
    tier: PracticeTier.bishop,
    difficulty: PracticeDifficulty.intermediate,
    rating: 1509,
    attitude: Attitude.friendly,
    age: 34,
    tags: ['Club organizer', 'Library', 'Solid'],
    role: 'Runs the library chess club',
    blurb: 'Knows every classic game by heart and will tell you about it.',
    background: 'Started at nine, quit at fifteen, came back at thirty.',
    funFact: 'Can recite the Opera Game from memory, with commentary.',
    voice:
        'A warm, nerdy librarian. Encouraging, a bit of a history buff, '
        'likes a good pun.',
    accent: PixelPalette.orange,
  ),
  zeke(
    title: 'Zeke',
    tier: PracticeTier.bishop,
    difficulty: PracticeDifficulty.intermediate,
    rating: 1537,
    attitude: Attitude.teasing,
    age: 17,
    tags: ['Streamer', 'Online', 'Confident'],
    role: 'Streams every game',
    blurb: 'Plays to his phone camera. Chat is always watching.',
    background: 'Plays hundreds of online blitz games a week, on stream.',
    funFact: 'His best clip has more views than his school has students.',
    voice: 'A hype teen streamer talking to "chat" about you.',
    accent: PixelPalette.lime,
  ),
  tony(
    title: 'Big Tony',
    tier: PracticeTier.bishop,
    difficulty: PracticeDifficulty.intermediate,
    rating: 1581,
    attitude: Attitude.teasing,
    age: 58,
    tags: ['Regular', 'Park', 'Talkative'],
    role: 'Park table regular',
    blurb: 'Has held the corner table for twenty years. Lets you know it.',
    background: 'Learned at that same table. Never read a chess book.',
    funFact: 'Claims he once beat a TV star there. Nobody can confirm it.',
    voice:
        'A loud, big-hearted park regular who loves to brag and tell stories.',
    accent: PixelPalette.orange,
  ),
  hoffmann(
    title: 'Mr. Hoffmann',
    tier: PracticeTier.rook,
    difficulty: PracticeDifficulty.club,
    rating: 1643,
    attitude: Attitude.focused,
    age: 74,
    tags: ['Retiree', 'Park', 'Patient'],
    role: 'Retired IT systems admin',
    blurb: 'Precise, patient, and allergic to sloppy moves.',
    background: 'Played in the city league for thirty years.',
    funFact: 'Has not lost a rook ending at the park since 2009.',
    voice:
        'A precise retired systems administrator. Talks about backups, logs '
        'and care.',
    accent: PixelPalette.steel,
  ),
  benny(
    title: 'Blitz Benny',
    tier: PracticeTier.rook,
    difficulty: PracticeDifficulty.club,
    rating: 1689,
    attitude: Attitude.teasing,
    age: 31,
    tags: ['Blitz player', 'Downtown', 'Fast'],
    role: 'Speed-chess table downtown',
    blurb: 'Bangs the clock, talks faster than he moves.',
    background: 'Has never played a game longer than five minutes.',
    funFact: 'Once played twelve tourists at once. Won eleven.',
    voice: 'A rapid-fire blitz player. Fast, punchy, playful trash talk.',
    accent: PixelPalette.coin,
  ),
  ingrid(
    title: 'Ingrid',
    tier: PracticeTier.rook,
    difficulty: PracticeDifficulty.club,
    rating: 1717,
    attitude: Attitude.focused,
    age: 46,
    tags: ['Arbiter', 'Club', 'Precise'],
    role: 'Club treasurer and arbiter',
    blurb: 'Knows the rulebook by heart. Polite, cool, accurate.',
    background: 'Certified arbiter. Plays a rated game every Thursday.',
    funFact: 'Has run more than two hundred tournaments.',
    voice: 'A polite, formal club member. Calm and exact.',
    accent: PixelPalette.blue,
  ),
  professor(
    title: 'The Professor',
    tier: PracticeTier.rook,
    difficulty: PracticeDifficulty.club,
    rating: 1762,
    attitude: Attitude.focused,
    age: 69,
    tags: ['Retiree', 'Street corner', 'Thoughtful'],
    role: 'Retired physics professor',
    blurb: 'Plays on a milk crate. Explains nothing, sees everything.',
    background: 'Learned in grad school between experiments.',
    funFact: 'Wrote a paper on chess and probability. Nobody read it.',
    voice: 'A dry, thoughtful retired professor. Physics metaphors.',
    accent: PixelPalette.mist,
  ),
  lupe(
    title: 'Lupe',
    tier: PracticeTier.queen,
    difficulty: PracticeDifficulty.advanced,
    rating: 1873,
    attitude: Attitude.friendly,
    age: 71,
    tags: ['Retiree', 'Park', 'Gentle'],
    role: 'Feeds the pigeons, beats the regulars',
    blurb: 'Sweet as can be. Ruthless in the endgame.',
    background: 'Played correspondence chess by mail for forty years.',
    funFact: 'Drew a game against a former world champion. Has the postcard.',
    voice:
        'A sweet, gentle older lady with a sly sense of humor. Warm, a '
        'little teasing.',
    accent: PixelPalette.green,
  ),
  rahul(
    title: 'Rahul',
    tier: PracticeTier.queen,
    difficulty: PracticeDifficulty.advanced,
    rating: 1906,
    attitude: Attitude.friendly,
    age: 22,
    tags: ['Student', 'Club', 'Analytical'],
    role: 'Engineering student',
    blurb: 'Wants to analyze every game with you afterward. Every one.',
    background: 'Went through a national youth training program.',
    funFact: 'Has a spreadsheet of every game he has played since age eight.',
    voice:
        'An eager engineering student who loves exploring ideas together, '
        'in general terms.',
    accent: PixelPalette.teal,
  ),
  tomasz(
    title: 'Tomasz',
    tier: PracticeTier.queen,
    difficulty: PracticeDifficulty.advanced,
    rating: 1948,
    attitude: Attitude.teasing,
    age: 38,
    tags: ['Club champion', 'Club', 'Confident'],
    role: 'Club champion, three years running',
    blurb: 'Smirks a lot. Has a trophy on his phone wallpaper.',
    background: 'Studies openings for hours. Brings his own pen.',
    funFact: 'Club champion three years in a row, and counting (he says).',
    voice: 'A smug club champion. Polished, condescending, secretly insecure.',
    accent: PixelPalette.red,
  ),
  meilin(
    title: 'Mei Lin',
    tier: PracticeTier.queen,
    difficulty: PracticeDifficulty.expert,
    rating: 2087,
    attitude: Attitude.focused,
    age: 12,
    tags: ['Junior', 'Academy', 'Quiet'],
    role: 'Prodigy',
    blurb: 'Eats gummy bears. Barely looks up. Crushes adults.',
    background: 'Started at four. Trains with a coach every day.',
    funFact: 'Took second at the national under-12 championship.',
    voice: 'A quiet, blunt twelve-year-old prodigy. Very few words.',
    accent: PixelPalette.plum,
  ),
  lucas(
    title: 'FM Lucas',
    tier: PracticeTier.king,
    difficulty: PracticeDifficulty.expert,
    rating: 2113,
    attitude: Attitude.teasing,
    age: 29,
    tags: ['FIDE Master', 'Tournaments', 'Fast'],
    role: 'FIDE Master',
    blurb: 'Flashy, fast, and fond of reminding you of his title.',
    background: 'Plays weekend opens and coaches online.',
    funFact: 'Won his city championship at sixteen.',
    voice: 'A flashy, confident FIDE Master who keeps mentioning his title.',
    accent: PixelPalette.lime,
  ),
  sofia(
    title: 'IM Sofia',
    tier: PracticeTier.king,
    difficulty: PracticeDifficulty.expert,
    rating: 2161,
    attitude: Attitude.focused,
    age: 26,
    tags: ['Intl. Master', 'Tournaments', 'Focused'],
    role: 'International Master',
    blurb: 'Headphones on, poker face, perfect posture.',
    background: 'Trained with the national team as a teenager.',
    funFact: 'Two-time national women\'s champion.',
    voice: 'A cool, professional International Master. Minimal, exact.',
    accent: PixelPalette.navy,
  ),
  kofi(
    title: 'GM Kofi',
    tier: PracticeTier.king,
    difficulty: PracticeDifficulty.master,
    rating: 2437,
    attitude: Attitude.friendly,
    age: 52,
    tags: ['Grandmaster', 'Chess school', 'Kind'],
    role: 'Grandmaster',
    blurb: 'A gentle giant. Shakes your hand like he means it.',
    background: 'Became a grandmaster at 24. Now runs a free chess school.',
    funFact: 'Has given simultaneous exhibitions in over thirty countries.',
    voice: 'A warm, generous grandmaster. Gracious and kind.',
    accent: PixelPalette.green,
  ),
  rooke(
    title: 'ROOK-E',
    tier: PracticeTier.king,
    difficulty: PracticeDifficulty.master,
    rating: 2763,
    attitude: Attitude.teasing,
    age: 3,
    tags: ['Robot', 'Exhibition', 'Calculating'],
    role: 'Exhibition chess robot',
    blurb: 'The final boss. Calculates. Gloats in all caps.',
    background: 'Built by a university robotics club. Never sleeps.',
    funFact: 'Undefeated against vending machines.',
    voice: 'A smug robot. ALL CAPS, beeps, percentages.',
    accent: PixelPalette.cyan,
  );

  const PracticeOpponent({
    required this.title,
    required this.tier,
    required this.difficulty,
    required this.rating,
    required this.attitude,
    required this.age,
    required this._tags,
    required this._role,
    required this._blurb,
    required this._background,
    required this._funFact,
    required this.voice,
    required this.accent,
  });

  final String title;
  final PracticeTier tier;
  final PracticeDifficulty difficulty;

  /// Their rating, shown in the lobby. From 1320 up the engine plays at
  /// exactly this Elo; below that its skill level approximates it.
  final int rating;
  final Attitude attitude;
  final int age;

  final List<String> _tags;
  final String _role;
  final String _blurb;
  final String _background;
  final String _funFact;

  /// Who they are to you, where they play, how they play. Shown as chips.
  List<String> get tags => [for (final t in _tags) tr(t)];
  String get role => tr(_role);

  /// [title] in the reader's language; [title] itself is stored in records.
  String get shownName => tr(title);
  String get blurb => tr(_blurb);

  /// How they learned and how much they play.
  String get background => tr(_background);
  String get funFact => tr(_funFact);

  /// [role], [blurb] and [background] in English, for the dialogue
  /// writer's prompt.
  String get roleEn => _role;
  String get blurbEn => _blurb;
  String get backgroundEn => _background;

  /// How they talk, for the dialogue writer.
  final String voice;
  final Color accent;

  String get sprite => 'opp_$name';
  String get asset => 'assets/opponents/$sprite.png';

  /// Strength the engine plays at (see [HumanStyle.forElo]).
  int get elo => rating;

  static PracticeOpponent? byName(String? name) =>
      values.where((o) => o.name == name).firstOrNull;

  static PracticeOpponent? lookup(String? key) =>
      byName(key) ?? values.where((o) => o.title == key).firstOrNull;

  static List<PracticeOpponent> inTier(PracticeTier t) => [
    for (final o in values)
      if (o.tier == t) o,
  ];

  /// Their own lines for [cue], else their attitude's.
  List<String> lines(CoachCue cue) => [for (final l in linesEn(cue)) tr(l)];

  /// [lines] in English, in the same order.
  List<String> linesEn(CoachCue cue) =>
      opponentLines[this]?[cue] ?? attitudeLines[attitude]?[cue] ?? const [];
}

/// Shared lines by attitude, for moments without a signature line.
const attitudeLines = <Attitude, Map<CoachCue, List<String>>>{
  Attitude.friendly: {
    CoachCue.start: ['Good luck! Let\'s have fun with this one.'],
    CoachCue.castled: ['Safe king. Smart.'],
    CoachCue.great: ['Oh, nice move!', 'Ooh, I didn\'t see that coming.'],
    CoachCue.brilliant: ['Wow. Okay. That was beautiful. I\'m in trouble.'],
    CoachCue.blunder: [
      'Hmm, are you sure? Okay, you\'re sure.',
      'Ah, I think that one slipped. It happens to me too.',
    ],
    CoachCue.mistake: ['Interesting choice. Let\'s see where it goes.'],
    CoachCue.theirBlunder: ['Oh no, I left that hanging, didn\'t I?'],
    CoachCue.tactic: ['Ouch! Well found. I walked right into that.'],
    CoachCue.ahead: ['You\'re outplaying me. Good for you.'],
    CoachCue.behind: ['I think I\'m doing okay here. Keep fighting!'],
    CoachCue.idle: ['What a game. I love positions like this.'],
    CoachCue.thinking: [
      'Hmm, give me a second. I want to get this one right.',
      'Sorry, I\'m slow here. Lots going on!',
      'Ooh, tricky. Hang on a moment.',
      'I keep changing my mind. Almost there!',
      'This is a fun one to think about.',
      'Bear with me, I\'m double checking.',
    ],
    CoachCue.win: ['Well played! You earned that one.'],
    CoachCue.loss: ['Good game! You made me work for it.'],
    CoachCue.draw: ['A draw! That felt fair.'],
  },
  Attitude.focused: {
    CoachCue.start: ['Good luck.'],
    CoachCue.castled: ['Hm.'],
    CoachCue.great: ['Good move.'],
    CoachCue.brilliant: ['Hm. Impressive.'],
    CoachCue.blunder: ['Thank you.'],
    CoachCue.mistake: ['Hm.'],
    CoachCue.theirBlunder: ['Careless. My mistake.'],
    CoachCue.tactic: ['Well seen.'],
    CoachCue.ahead: ['You are playing well today.'],
    CoachCue.behind: ['This should be enough.'],
    CoachCue.idle: ['Your move.'],
    CoachCue.thinking: [
      'One moment.',
      'Let me check this properly.',
      'Hm.',
      'Calculating.',
      'Not yet.',
      'I need a little time here.',
    ],
    CoachCue.win: ['Good game. Well played.'],
    CoachCue.loss: ['Good game.'],
    CoachCue.draw: ['A fair result.'],
  },
  Attitude.teasing: {
    CoachCue.start: ['Hope you brought snacks, this\'ll be quick.'],
    CoachCue.castled: ['Hiding already? Ha.'],
    CoachCue.great: ['Lucky. That was lucky.', 'Okay, okay. One good move.'],
    CoachCue.brilliant: ['Who told you that? Was it the internet?'],
    CoachCue.blunder: [
      'Thank you very much! I\'ll take that.',
      'Did you mean to do that? Don\'t answer.',
    ],
    CoachCue.mistake: ['Ooh, wobbly. I like it.'],
    CoachCue.theirBlunder: ['That was a test. You were supposed to see it.'],
    CoachCue.tactic: ['Ugh. Fine. One trick. Don\'t get used to it.'],
    CoachCue.ahead: ['I\'m just warming up. Seriously.'],
    CoachCue.behind: ['Feeling the pressure yet?'],
    CoachCue.idle: ['Tick tock. Any day now.'],
    CoachCue.thinking: [
      'Don\'t rush me. I\'m planning your downfall.',
      'Shh. Genius at work.',
      'I\'m not stuck. I\'m being dramatic.',
      'Enjoy the break. It\'s the last one you get.',
      'Making you wait is part of the strategy.',
      'I could move now. I just like the suspense.',
    ],
    CoachCue.win: ['Rematch. Right now. That didn\'t count.'],
    CoachCue.loss: ['Too easy. Come back when you\'ve practiced.'],
    CoachCue.draw: ['A draw? I was winning. Everyone saw.'],
  },
};

/// Signature lines. Missing cues fall back to [attitudeLines].
const opponentLines = <PracticeOpponent, Map<CoachCue, List<String>>>{
  PracticeOpponent.tommy: {
    CoachCue.start: [
      'I\'m gonna WIN. My horse can fly, you know.',
      'I\'m white. No wait. Whatever. I\'m winning.',
    ],
    CoachCue.great: ['Hey! That\'s not fair! Is it?'],
    CoachCue.blunder: ['HAHA! I got your guy! I GOT HIM!'],
    CoachCue.theirBlunder: ['That one doesn\'t count, I wasn\'t ready!'],
    CoachCue.ahead: ['I\'m telling everyone at the reunion you cheated.'],
    CoachCue.behind: ['I\'m the BEST at chess in my whole class!'],
    CoachCue.idle: ['Can the queen go anywhere? She should.', 'Is it my turn?'],
    CoachCue.thinking: [
      'Wait wait wait. I\'m thinking. With my BRAIN.',
      'Hold on, I\'m counting my guys.',
      'Don\'t look! I\'m making a plan!',
      'Shhh! My brain is loading!',
      'I\'m thinking so hard my ears are hot.',
      'Okay okay okay. Almost. Not yet.',
    ],
    CoachCue.win: ['NOOO! Best two out of three! Three out of five!'],
    CoachCue.loss: ['I WON! I\'m the chess KING!'],
  },
  PracticeOpponent.ellie: {
    CoachCue.start: [
      'Okay! Can I go first? I\'m going first.',
      'I named my knights. This one is Pickles.',
    ],
    CoachCue.great: ['Whoa, how did you see that?'],
    CoachCue.blunder: ['Wait, can I take that? I\'m taking it!'],
    CoachCue.theirBlunder: ['Nooo, not Pickles!'],
    CoachCue.ahead: ['You\'re really good. Can you teach me that after?'],
    CoachCue.behind: ['I think I\'m winning? Am I winning?'],
    CoachCue.idle: [
      'Why does the horse move like that? It\'s so weird. I love it.',
      'Is the castle allowed to jump? No? Okay.',
    ],
    CoachCue.thinking: [
      'Hmmm. Pickles says wait.',
      'Okay, I\'m thinking really hard. Like, REALLY hard.',
      'Eeny, meeny. No, wait, I have to think properly.',
      'Pickles and I are having a meeting.',
      'Give me a minute! This is the hard part.',
      'I\'m making my thinking face. See?',
    ],
    CoachCue.win: ['You won! Again tomorrow? Please?'],
    CoachCue.loss: ['I WON? I won! I\'m telling my whole street!'],
  },
  PracticeOpponent.kai: {
    CoachCue.start: [
      'Aaaand the crowd goes wild! Live from the cafeteria!',
      'Ladies and gentlemen, the match of the century!',
    ],
    CoachCue.great: [
      'OHHH! The challenger lands a big one! The crowd is stunned!',
    ],
    CoachCue.blunder: [
      'And it\'s a TURNOVER! What a fumble by the challenger!',
    ],
    CoachCue.theirBlunder: [
      'A shocking error by the champion! Replay! Replay!',
    ],
    CoachCue.ahead: ['The champion is on the ropes, folks! Ropes!'],
    CoachCue.behind: ['Kai is in total control! Experts are amazed!'],
    CoachCue.idle: [
      'Quick word from our sponsors: chocolate milk.',
      'The challenger is thinking. Very slowly. Folks, get snacks.',
    ],
    CoachCue.thinking: [
      'A tense pause at the board, folks! You could hear a pin drop!',
      'Kai is in deep thought! The crowd holds its breath!',
      'A short timeout while Kai studies the board!',
      'The clock ticks, the tension builds!',
      'Silence in the cafeteria! Genius at work!',
      'Kai stares down the position! What will he do?',
    ],
    CoachCue.win: ['An upset for the ages! Kai demands a rematch!'],
    CoachCue.loss: ['KAI WINS! KAI WINS! The cafeteria erupts!'],
  },
  PracticeOpponent.noah: {
    CoachCue.start: [
      'Slow chess? Fine. I usually play one-minute games, so, good luck.',
      'Don\'t take forever. I\'ve got a match online after this.',
    ],
    CoachCue.great: ['Okay, that was a real move. Weird.'],
    CoachCue.blunder: ['Free piece. Thanks, kid.'],
    CoachCue.theirBlunder: ['I\'m used to premoving. That doesn\'t count.'],
    CoachCue.ahead: ['You\'ve been practicing. Don\'t tell my brother.'],
    CoachCue.behind: ['This is why my username says grandmaster.'],
    CoachCue.idle: [
      'In bullet this game would be over by now.',
      'My rating went up 80 points last night. Just so you know.',
    ],
    CoachCue.thinking: [
      'Okay, this one\'s actually tricky. Don\'t look at me.',
      'I\'d have premoved this in bullet. Give me a sec.',
      'Slow chess is weird. Hold on.',
      'I\'m not lagging, I\'m thinking.',
      'My hand wants to move. My brain says wait.',
      'Give me five seconds. Okay, ten.',
    ],
    CoachCue.win: ['Fine. You win this one. Bullet rematch?'],
    CoachCue.loss: ['GG. Don\'t tell my brother. Actually, I will.'],
  },
  PracticeOpponent.aisha: {
    CoachCue.start: [
      'I just read a chapter on the center. Want to test it out?',
      'Let\'s make it an interesting one!',
    ],
    CoachCue.great: ['Oh! That\'s the kind of move from my book!'],
    CoachCue.blunder: ['Hmm, I think the book would say that was a slip.'],
    CoachCue.theirBlunder: ['Oh no, I forgot to check what was undefended.'],
    CoachCue.ahead: [
      'You\'re playing like chapter twelve. I\'m on chapter four.',
    ],
    CoachCue.behind: ['I think my plan is actually working? Interesting!'],
    CoachCue.idle: [
      'I wonder whose pieces are happier right now. Yours look busy.',
      'Isn\'t it cool how one pawn move changes the whole board?',
    ],
    CoachCue.thinking: [
      'Hold on, I think there\'s a chapter about this exact moment.',
      'Let me think. I want to do this the way the book says.',
      'Making a list of options, like the book says.',
      'Ooh, this needs some real thinking.',
      'Give me a moment to work it out.',
      'Checking what\'s undefended first. Chapter two.',
    ],
    CoachCue.win: ['You won! Can we go over it at lunch tomorrow?'],
    CoachCue.loss: ['Good game! Want to try that opening again?'],
  },
  PracticeOpponent.jun: {
    CoachCue.start: [
      'Hey! Quick game before the light goes?',
      'Let\'s go. No pressure, just vibes.',
    ],
    CoachCue.great: ['No way. That was sick.'],
    CoachCue.blunder: ['Ohh, bailed on that one. Happens.'],
    CoachCue.theirBlunder: ['Aw man, I totally wiped out there.'],
    CoachCue.ahead: ['You\'re on fire right now.'],
    CoachCue.behind: ['I\'m kinda landing everything today.'],
    CoachCue.idle: [
      'Chess is like skating. You fall a lot first.',
      'Take your time. No rush.',
    ],
    CoachCue.thinking: [
      'Hang on, reading the line. Like a rail.',
      'Chill, I\'m figuring it out.',
      'Lining it up. Gotta land this one.',
      'Give me a sec, scouting the spot.',
      'No rush, right? Cool.',
      'Hmm. Looking for the clean line.',
    ],
    CoachCue.win: ['Sick game. Respect.'],
    CoachCue.loss: ['GG! Run it back tomorrow?'],
  },
  PracticeOpponent.bea: {
    CoachCue.start: [
      'Shake hands. Clocks on. Write your moves down.',
      'This counts for the ladder. Play seriously.',
    ],
    CoachCue.great: ['Good. That\'s a real move.'],
    CoachCue.blunder: ['Noted. And taken.'],
    CoachCue.theirBlunder: ['That\'s going in my notebook. Ugh.'],
    CoachCue.ahead: ['Fine. You\'re playing well. I\'m not done.'],
    CoachCue.behind: ['Captain\'s advantage.'],
    CoachCue.idle: ['Remember to write it down.', 'Clock\'s running.'],
    CoachCue.thinking: [
      'Quiet, please. I\'m calculating.',
      'Clock\'s on me. I know.',
      'Checking every capture first. Club rules.',
      'Don\'t distract the captain.',
      'Thinking. That\'s allowed.',
      'Give me a moment. This one counts.',
    ],
    CoachCue.win: ['Good game. You\'re on the team list.'],
    CoachCue.loss: ['Good game. Practice your endgames.'],
  },
  PracticeOpponent.okafor: {
    CoachCue.start: [
      'Alright, let\'s see some patience today. Count before you capture!',
      'Ready? Remember: no move is free. Let\'s begin.',
    ],
    CoachCue.great: ['Lovely! That\'s some careful counting.'],
    CoachCue.blunder: [
      'Hmm. Let\'s just say the numbers didn\'t add up there.',
    ],
    CoachCue.theirBlunder: [
      'Well! Even teachers miscount. Don\'t tell the class.',
    ],
    CoachCue.ahead: ['You\'re ahead, and you earned it.'],
    CoachCue.behind: ['Patience is a strategy too. I\'m feeling good.'],
    CoachCue.idle: [
      'Sixty-four squares, thirty-two pieces. So many possibilities.',
      'Take your time. Good thinking isn\'t rushed.',
    ],
    CoachCue.thinking: [
      'Counting, counting. A good teacher checks twice.',
      'Patience. I\'m practicing what I preach.',
      'Let me count the attackers and defenders.',
      'I always tell my students to slow down here.',
      'A careful moment. Bear with me.',
      'One more check before I commit.',
    ],
    CoachCue.win: ['Beautifully done. Gold star.'],
    CoachCue.loss: ['Good effort. Let\'s look at the tricky part together.'],
  },
  PracticeOpponent.nadia: {
    CoachCue.start: [
      'A blank canvas. Let\'s paint something wild.',
      'Ready? I like games with lots of color.',
    ],
    CoachCue.great: ['Ooh, that move has a nice shape to it.'],
    CoachCue.blunder: ['Hmm, that brushstroke went outside the lines.'],
    CoachCue.theirBlunder: ['Oops. I painted myself into a corner.'],
    CoachCue.ahead: ['Your picture\'s coming together better than mine.'],
    CoachCue.behind: ['I like how my side of the canvas looks.'],
    CoachCue.idle: [
      'Look how the pieces lean. It\'s like a mural.',
      'The subway\'s late again. Perfect, more time.',
    ],
    CoachCue.thinking: [
      'Give me a moment. I\'m mixing the right color.',
      'Shh, I\'m sketching this out in my head.',
      'Every canvas needs a pause.',
      'I\'m looking for the right brushstroke.',
      'Hold on, the composition isn\'t finished.',
      'Let me step back and look at the whole picture.',
    ],
    CoachCue.win: ['Beautiful game. I might paint it.'],
    CoachCue.loss: ['Good game! Your colors were nice, mine were louder.'],
  },
  PracticeOpponent.marcus: {
    CoachCue.start: [
      'Welcome to the library club! Quiet voices, loud moves.',
      'Fun fact before we start: the oldest chess book is from 1497.',
    ],
    CoachCue.great: ['Oh, that\'s a classic idea. Morphy would approve.'],
    CoachCue.blunder: ['Ah, that one goes in the overdue pile. I\'ll take it.'],
    CoachCue.theirBlunder: ['Well, that\'s a chapter I\'d like to rewrite.'],
    CoachCue.ahead: [
      'You\'re writing a good story here. I\'m a side character.',
    ],
    CoachCue.behind: ['I think I\'m checking out the better position.'],
    CoachCue.idle: [
      'This reminds me of an old game from 1912. Ask me later.',
      'Shh. The bishops are reading.',
    ],
    CoachCue.thinking: [
      'One moment, I\'m flipping through the card catalog up here.',
      'Hmm, this needs a reference book. Mentally.',
      'Shh. Library rules. Thinking quietly.',
      'I\'ve seen something like this before. Where was it?',
      'Give me a moment to find the right page.',
      'Checking my notes. My mental notes.',
    ],
    CoachCue.win: ['Great game! I\'m putting it on the club board.'],
    CoachCue.loss: ['Good game! Want to borrow a book on endgames?'],
  },
  PracticeOpponent.zeke: {
    CoachCue.start: [
      'Chat, we got a new victim. Say hi, chat.',
      'Stream\'s live! Don\'t embarrass yourself, I got 40 viewers.',
    ],
    CoachCue.great: ['Chat\'s spamming "W" for you. Traitors.'],
    CoachCue.blunder: ['CHAT. CHAT. Did you see that?? Clip it!'],
    CoachCue.theirBlunder: ['That was for content, chat. Totally planned.'],
    CoachCue.ahead: ['Chat says I\'m throwing. Chat\'s wrong.'],
    CoachCue.behind: ['Easy W incoming, chat. Easy.'],
    CoachCue.idle: [
      'Chat\'s asking if you\'re AFK.',
      'Thanks for the follow! Anyway, your move.',
    ],
    CoachCue.thinking: [
      'Chat, don\'t backseat. I\'m thinking.',
      'Big brain time, chat. Stay with me.',
      'Chat, if you know, don\'t say it.',
      'Buffering. On purpose.',
      'Chat says I\'m stalling. Chat is right.',
      'Okay chat, this is a real think.',
    ],
    CoachCue.win: ['Stream\'s over. Technical difficulties.'],
    CoachCue.loss: ['GG EZ! Chat, hit the like button!'],
  },
  PracticeOpponent.tony: {
    CoachCue.start: [
      'Twenty years at this table, kid. Sit down, take your lesson.',
      'You\'re at Tony\'s table now. Show some respect.',
    ],
    CoachCue.great: ['Hey! Who taught you that? Not bad, not bad.'],
    CoachCue.blunder: ['Ha! Forget about it. That piece is mine.'],
    CoachCue.theirBlunder: ['The sun was in my eyes. Doesn\'t count.'],
    CoachCue.ahead: ['Okay, you\'re hot today. Don\'t get comfortable.'],
    CoachCue.behind: ['This is why they call it Tony\'s table.'],
    CoachCue.idle: [
      'I beat a guy from TV once at this table. True story.',
      'Pigeons got more patience than you.',
    ],
    CoachCue.thinking: [
      'Hold your horses. Tony\'s thinking.',
      'Don\'t rush the master, kid.',
      'Twenty years at this table and I still take my time.',
      'Patience, kid. The pigeons can wait.',
      'Let me look at this the old way.',
      'Easy. Good moves don\'t come out of a vending machine.',
    ],
    CoachCue.win: ['Alright, alright. You got me. Same time tomorrow.'],
    CoachCue.loss: ['Another one for Big Tony! Next!'],
  },
  PracticeOpponent.hoffmann: {
    CoachCue.start: [
      'Every piece is a process. Let us see if yours run together.',
      'Sit. We play properly, or we do not play.',
    ],
    CoachCue.great: ['Precise. I approve.'],
    CoachCue.blunder: ['One unchecked input. The whole server goes down.'],
    CoachCue.theirBlunder: ['Tsk. My hands are not what they were.'],
    CoachCue.ahead: ['Hm. Your system runs clean today.'],
    CoachCue.behind: ['Patience. Small fixes keep big systems up.'],
    CoachCue.idle: [
      'Forty years keeping servers up. Chess is the same: check, then check again.',
      'Time is the only piece nobody can take back.',
    ],
    CoachCue.thinking: [
      'A moment. Good work is not hurried.',
      'I am reading every line, like a log file.',
      'Running the checks. All of them.',
      'One careful pass before deployment.',
      'Patience. Systems fail when rushed.',
      'I review before I commit.',
    ],
    CoachCue.win: ['Well built. Like good code.'],
    CoachCue.loss: ['Too hasty. Come back when you are slower.'],
  },
  PracticeOpponent.benny: {
    CoachCue.start: [
      'Clock\'s ticking, clock\'s ticking, let\'s go let\'s go!',
      'Three minutes, no takebacks, no crying. Go!',
    ],
    CoachCue.great: ['Whoa, whoa, okay, you got hands!'],
    CoachCue.blunder: ['THANK you! Bang! Next!'],
    CoachCue.theirBlunder: ['Speed kills. Sometimes me.'],
    CoachCue.ahead: ['Okay okay okay, you\'re fast. I\'m faster.'],
    CoachCue.behind: ['Feel that clock? That\'s the sound of losing.'],
    CoachCue.idle: [
      'Move! Move! The clock doesn\'t wait!',
      'Tick tock, tick tock!',
    ],
    CoachCue.thinking: [
      'Wait, I\'m THINKING? Me? Weird. Okay, hold on.',
      'Ugh, slow position. Give me two seconds.',
      'Two seconds! Okay, three!',
      'This never happens in blitz.',
      'Thinking burns clock. I hate it.',
      'Hold on, hold on, hold on.',
    ],
    CoachCue.win: ['Fine! Run it back, right now!'],
    CoachCue.loss: ['Bang! Next customer!'],
  },
  PracticeOpponent.ingrid: {
    CoachCue.start: [
      'Good evening. Please press the clock with the hand that moved.',
      'Shall we? Touch-move rules apply, of course.',
    ],
    CoachCue.great: ['That was a strong move. Well done.'],
    CoachCue.blunder: ['Oh. I will accept that, thank you.'],
    CoachCue.theirBlunder: ['Hm. That was not accurate of me.'],
    CoachCue.ahead: ['You are playing very correctly tonight.'],
    CoachCue.behind: ['I believe I have the better position. Politely.'],
    CoachCue.idle: [
      'Please remember to record your move.',
      'Tea is in the back room, after the game.',
    ],
    CoachCue.thinking: [
      'Excuse me, I\'d like a moment to consider.',
      'Pardon the delay. This deserves care.',
      'Forgive me, I am weighing my options.',
      'A moment\'s reflection, if you don\'t mind.',
      'Thank you for your patience.',
      'I prefer not to hurry in positions like this.',
    ],
    CoachCue.win: ['A well-deserved win. I will record the result.'],
    CoachCue.loss: ['Thank you for the game. Please sign the scoresheet.'],
  },
  PracticeOpponent.professor: {
    CoachCue.start: [
      'Every system tends toward disorder. Let us see whose does first.',
      'Sit. Consider your initial conditions.',
    ],
    CoachCue.great: ['Elegant. Minimal energy, maximum effect.'],
    CoachCue.blunder: ['Entropy wins again.'],
    CoachCue.theirBlunder: ['A rounding error on my part.'],
    CoachCue.ahead: ['Your momentum is considerable.'],
    CoachCue.behind: ['Potential energy, slowly becoming kinetic.'],
    CoachCue.idle: [
      'Forces in balance. For now.',
      'Newton played chess, you know. Badly.',
    ],
    CoachCue.thinking: [
      'Allow me to run the numbers.',
      'Hmm. Several variables in play.',
      'A quick thought experiment.',
      'Let me consider the forces at work.',
      'Even physics takes time to settle.',
      'One moment. Testing a hypothesis.',
    ],
    CoachCue.win: ['Well argued. Your thesis holds.'],
    CoachCue.loss: ['The experiment concludes. Try again.'],
  },
  PracticeOpponent.lupe: {
    CoachCue.start: [
      'Sit, sit. I brought cookies for after. First, we play.',
      'Don\'t worry, I go easy. Maybe.',
    ],
    CoachCue.great: ['Oh, very nice. Very nice indeed.'],
    CoachCue.blunder: ['Oh, sweetheart. Thank you, I\'ll take it.'],
    CoachCue.theirBlunder: ['Oh, my eyes! The pigeons distracted me.'],
    CoachCue.ahead: ['You\'re beating the old lady. Shame on you. Good job.'],
    CoachCue.behind: ['The old lady still has some tricks, hm?'],
    CoachCue.idle: [
      'The pigeons are watching you. They\'re nervous.',
      'I played by mail for forty years. I can wait.',
    ],
    CoachCue.thinking: [
      'Oh, let an old lady think a little.',
      'Hold on, sweetheart. I\'m remembering something.',
      'In my mail games I had a week for this. Give me a minute.',
      'My glasses, my glasses. Okay, thinking.',
      'Patience, dear. Cookies are for after.',
      'Let me look at it properly, sweetheart.',
    ],
    CoachCue.win: ['You beat me! Here, take a cookie. You earned it.'],
    CoachCue.loss: ['Don\'t be sad. Come back, I\'ll be here.'],
  },
  PracticeOpponent.rahul: {
    CoachCue.start: [
      'Let\'s play, then analyze it after? I brought my laptop.',
      'Nice! I\'ve been wanting to test some ideas.',
    ],
    CoachCue.great: ['Oh, that\'s strong. I want to look at that later.'],
    CoachCue.blunder: ['Hm, I think the engine won\'t love that. Sorry!'],
    CoachCue.theirBlunder: ['Ugh, I calculated that wrong. Classic me.'],
    CoachCue.ahead: ['You\'re better here, I think. Nicely played.'],
    CoachCue.behind: ['I think my structure is holding up. Interesting game!'],
    CoachCue.idle: [
      'So many ideas in this position. Both of us have plans.',
      'This is going in the spreadsheet either way.',
    ],
    CoachCue.thinking: [
      'Okay, calculating. This one\'s spicy.',
      'Give me a sec, I\'ve got three ideas here.',
      'Running the lines in my head. No laptop allowed.',
      'This is going to be a fun one to analyze later.',
      'Hmm, two of my ideas just cancelled out.',
      'Let me double check my math.',
    ],
    CoachCue.win: ['Great game! Analysis? Please say analysis.'],
    CoachCue.loss: ['Good game! Let\'s find the turning point together.'],
  },
  PracticeOpponent.tomasz: {
    CoachCue.start: [
      'Ah, a new challenger. How sweet.',
      'Three-time club champion. Just so you know.',
    ],
    CoachCue.great: ['Hm. Even a broken clock.'],
    CoachCue.blunder: ['Thank you. As expected.'],
    CoachCue.theirBlunder: ['Deliberate. To make it interesting for you.'],
    CoachCue.ahead: ['Enjoy it. These moments are rare for you.'],
    CoachCue.behind: ['This is what champions look like.'],
    CoachCue.idle: [
      'My trophy is bigger than your rating.',
      'Take your time. You\'ll need it.',
    ],
    CoachCue.thinking: [
      'Even champions take their time. Watch and learn.',
      'Do not mistake care for doubt.',
      'A champion savors the moment.',
      'I am deciding how to win most elegantly.',
      'Silence. The champion is working.',
      'I already know my move. I am letting you hope.',
    ],
    CoachCue.win: ['Lucky. Rematch next club night.'],
    CoachCue.loss: ['Four-time champion soon. Thank you for helping.'],
  },
  PracticeOpponent.meilin: {
    CoachCue.start: ['Hi.', '*opens gummy bears* Okay.'],
    CoachCue.great: ['Oh. Good.'],
    CoachCue.blunder: ['*eats a gummy bear*'],
    CoachCue.theirBlunder: ['Oops.'],
    CoachCue.ahead: ['Hm. You\'re good.'],
    CoachCue.behind: ['*doesn\'t look up*'],
    CoachCue.idle: ['Want a gummy bear?', '*kicks feet under the chair*'],
    CoachCue.thinking: [
      '*chews thoughtfully*',
      'Hm. Wait.',
      '*stares at the board*',
      '*taps the table*',
      '*opens another gummy bear*',
      'Hmm.',
    ],
    CoachCue.win: ['Good game. Again?'],
    CoachCue.loss: ['Good game. I have homework now.'],
  },
  PracticeOpponent.lucas: {
    CoachCue.start: [
      'Hi! FM Lucas. F. M. You can call me Lucas.',
      'Let\'s make this fast, I have a simul at six.',
    ],
    CoachCue.great: ['Wow. Okay, okay. You studied.'],
    CoachCue.blunder: ['Thank you! A gift for the FM.'],
    CoachCue.theirBlunder: ['Even titled players have bad days. Rarely.'],
    CoachCue.ahead: ['Okay, you\'re playing like a title. A small one.'],
    CoachCue.behind: ['This is why I have the title.'],
    CoachCue.idle: [
      'Did I mention I\'m an FM?',
      'My students play faster than this.',
    ],
    CoachCue.thinking: [
      'Hold on. Even FMs think sometimes.',
      'This is a real position. Give me a moment.',
      'I\'m calculating. It\'s an FM thing.',
      'My students should see me think this long.',
      'Give me a sec, I want to be precise.',
      'Fine, you made me think. Happy?',
    ],
    CoachCue.win: ['Huh. Good game. Don\'t tell anyone.'],
    CoachCue.loss: ['Good game! Ask for my autograph after.'],
  },
  PracticeOpponent.sofia: {
    CoachCue.start: ['*removes one earbud* Good luck.', 'Let\'s begin.'],
    CoachCue.great: ['Correct.'],
    CoachCue.blunder: ['*writes it down without expression*'],
    CoachCue.theirBlunder: ['*pauses* Inaccurate.'],
    CoachCue.ahead: ['You are well prepared.'],
    CoachCue.behind: ['*puts the earbud back in*'],
    CoachCue.idle: ['*adjusts posture*', 'Your clock.'],
    CoachCue.thinking: [
      '*closes eyes, calculating*',
      'One moment.',
      '*rests chin on hand*',
      '*pauses the music*',
      'Wait.',
      '*counts quietly*',
    ],
    CoachCue.win: ['Well played. Sincerely.'],
    CoachCue.loss: ['Good game. Study the middlegame.'],
  },
  PracticeOpponent.kofi: {
    CoachCue.start: [
      'Welcome, my friend. Whatever happens, let us enjoy this game.',
      'An honor to play you. Shall we?',
    ],
    CoachCue.great: ['Ah! Beautiful. You make an old grandmaster smile.'],
    CoachCue.blunder: ['Ah, my friend. That one will teach you something.'],
    CoachCue.theirBlunder: ['Ha! Even grandmasters are only human.'],
    CoachCue.ahead: ['You are playing a wonderful game. I mean it.'],
    CoachCue.behind: ['Do not give up. The best games are saved, not won.'],
    CoachCue.idle: [
      'My students would love this position. I must show them.',
      'Chess is a long conversation. Take your time.',
    ],
    CoachCue.thinking: [
      'Ah, a rich position. Let me enjoy it a little.',
      'Patience, my friend. Good moves come slowly.',
      'Let me sit with this one.',
      'Chess rewards the patient. Give me a moment.',
      'Ah, so many paths. Let me choose well.',
      'A beautiful moment to think, my friend.',
    ],
    CoachCue.win: ['Magnificent! Let me shake your hand properly.'],
    CoachCue.loss: ['Thank you for a fine game. You will be strong.'],
  },
  PracticeOpponent.rooke: {
    CoachCue.start: [
      'BEEP. OPPONENT DETECTED. WIN PROBABILITY: 99.7%.',
      'GREETINGS, HUMAN. PREPARE FOR OPTIMAL PLAY.',
    ],
    CoachCue.great: ['RECALCULATING. RECALCULATING.'],
    CoachCue.blunder: ['ERROR DETECTED. NOT MINE. HA. HA. HA.'],
    CoachCue.theirBlunder: ['*BZZT* COSMIC RAY BIT FLIP. NOT MY FAULT.'],
    CoachCue.ahead: ['WIN PROBABILITY DROPPING. THIS IS FINE. THIS IS FINE.'],
    CoachCue.behind: ['HUMAN STRUGGLE DETECTED. AMUSING.'],
    CoachCue.idle: [
      'HUMAN THINKING DETECTED. PLEASE HURRY. I HAVE OTHER GAMES.',
      'DID YOU KNOW I CALCULATE 70 MILLION POSITIONS PER SECOND. BRAG.',
    ],
    CoachCue.thinking: [
      'CALCULATING. PLEASE STAND BY.',
      'PROCESSING. DO NOT UNPLUG.',
      'SEARCHING 70 MILLION POSITIONS. ALMOST DONE.',
      'LOADING. LOADING. LOADING.',
      'FAN SPEED INCREASING. HUMAN, BE PATIENT.',
      'SEARCH DEPTH INCREASING. THIS IS NORMAL.',
    ],
    CoachCue.win: ['IMPOSSIBLE. REBOOTING. REMATCH REQUESTED.'],
    CoachCue.loss: ['CHECKMATE. AS PREDICTED. BEEP BOOP.'],
  },
};
