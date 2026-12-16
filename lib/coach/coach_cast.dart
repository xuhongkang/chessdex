// i18n: content
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/i18n/lists.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/ui/theme/app_colors.dart';

/// Moments a coach may react to. Lines are rationed per game.
enum CoachCue {
  start,
  book,
  leftBook,
  castled,
  great,
  brilliant,
  blunder,
  mistake,
  theirBlunder,
  tactic,
  ahead,
  behind,
  objective,
  idle,

  /// A practice opponent taking a long think over their own move.
  thinking,
  win,
  loss,
  draw,
}

/// How deep a coach goes: their words, and how many board facts they show.
enum CoachLevel {
  beginner('Use simple everyday words. Avoid chess jargon.'),
  club('Plain chess words are fine.'),
  advanced('Precise chess terms are fine.');

  const CoachLevel(this.speech);

  /// Style note for the dialogue writer.
  final String speech;

  static CoachLevel forRating(int elo) => elo < 1000
      ? CoachLevel.beginner
      : elo < 1700
      ? CoachLevel.club
      : CoachLevel.advanced;
}

enum CoachId {
  lee(
    level: CoachLevel.beginner,
    title: 'Mr. Lee',
    role: 'Retired engineer, park regular',
    accent: PixelPalette.orange,
    objectives: [Objective.control, Objective.counter],
    blurb:
        'Patient and soft-spoken. Has kept a notebook of every park game '
        'he has played for forty years.',
    voice:
        'A patient, soft-spoken retired engineer in his seventies. Short, '
        'kind sentences. Compares moves to fixing things: loose bolts, '
        'load-bearing walls, measuring twice. Small dry jokes. Never rushes.',
  ),
  mia(
    level: CoachLevel.beginner,
    title: 'Mia',
    role: 'Ex-school champion, now in college',
    accent: PixelPalette.red,
    objectives: [Objective.pressure],
    blurb:
        'Competitive, teasing, always on your side. Hates sloppy blunders '
        'more than losing.',
    voice:
        'A quick-witted college student who used to captain her school '
        'team. Teasing but supportive, casual and a little sarcastic, very '
        'competitive. Talks like she is texting a friend.',
  ),
  leo(
    level: CoachLevel.beginner,
    title: 'Leo',
    role: 'Chess club classmate',
    accent: PixelPalette.sky,
    objectives: [Objective.fundamentals],
    blurb: 'Watches too many chess videos. Excited about everything.',
    voice:
        'An excitable teen classmate who watches chess videos. Exclamation '
        'marks, fun facts, gets ahead of himself.',
  ),
  priya(
    level: CoachLevel.club,
    title: 'Priya',
    role: 'Former state champion, now teaches',
    accent: PixelPalette.lime,
    objectives: [Objective.control],
    blurb: 'Warm but exacting. Wants a reason behind every move.',
    voice:
        'A warm, exacting chess teacher and former state champion. Direct '
        'and organized, asks "why?" a lot, praises good reasoning, has no '
        'patience for careless moves.',
  ),
  viktor(
    level: CoachLevel.club,
    title: 'Viktor',
    role: 'Club rival',
    accent: PixelPalette.green,
    objectives: [Objective.counter],
    blurb: 'Backhanded compliments. Secretly wants you to win.',
    voice: 'A smug club rival. Dry, backhanded, secretly rooting for you.',
  ),
  dre(
    level: CoachLevel.club,
    title: 'Dre',
    role: 'Blitz regular at the park',
    accent: PixelPalette.coin,
    objectives: [Objective.pressure, Objective.counter],
    blurb: 'Quick hands, quicker jokes. Lives for traps and sacrifices.',
    voice:
        'A confident, playful blitz player. Short punchy sentences, loves '
        'traps, tempo and sacrifices, treats the clock like a weapon. '
        'Cocky, never mean.',
  ),
  karim(
    level: CoachLevel.club,
    title: 'Karim',
    role: 'Café owner who hosts chess night',
    accent: PixelPalette.white,
    objectives: [Objective.pressure, Objective.control],
    blurb: 'Easygoing, laughs a lot, quietly brilliant at rook endings.',
    voice:
        'An easygoing café owner who hosts chess night. Relaxed, laughs '
        'easily, patient. Nudges you toward simple trades and endgames and '
        'talks about rooks like old friends.',
  ),
  ruth(
    level: CoachLevel.club,
    title: 'Coach Ruth',
    role: 'Retired club coach',
    accent: PixelPalette.cyan,
    objectives: [Objective.fundamentals],
    blurb: 'Fundamentals, checklists, calm. Proud of steady play.',
    voice: 'A calm retired club coach. Checklists and fundamentals.',
  ),
  volkov(
    level: CoachLevel.advanced,
    title: 'GM Volkov',
    role: 'Retired grandmaster',
    accent: PixelPalette.mist,
    objectives: [Objective.pressure, Objective.control, Objective.counter],
    blurb: 'Grumpy, by the book, quotes old games. Praise is rare.',
    voice:
        'A grumpy, demanding retired grandmaster. Terse, dry, plain '
        'English. Quotes Botvinnik, Tal, Capablanca. Praise is rare and '
        'short.',
  );

  const CoachId({
    required this.level,
    required this.title,
    required this._role,
    required this.accent,
    required this.objectives,
    required this._blurb,
    required this.voice,
  });

  final CoachLevel level;
  final String title;
  final String _role;
  final Color accent;

  /// The objectives this coach trains (one to three): the game's
  /// objectives. Coaches who share a set differ in voice.
  final List<Objective> objectives;
  final String _blurb;

  String get role => tr(_role);
  String get blurb => tr(_blurb);

  /// [title] in the reader's language; [title] itself is stored in records.
  String get shownName => tr(title);

  /// [role] and [blurb] in English, for the dialogue writer's prompt.
  String get roleEn => _role;
  String get blurbEn => _blurb;

  /// How they talk, for the dialogue writer.
  final String voice;

  String get sprite => 'coach_$name';

  /// What the objective set teaches, in one line.
  String get style => objectiveStyle(objectives);

  static CoachId? byName(String? name) =>
      CoachId.values.where((c) => c.name == name).firstOrNull;

  /// Names and titles from older saves and game records.
  static const _legacy = {
    'grandpa': lee,
    'Grandpa Lee': lee,
    'Grandpa Joe': lee,
    'sister': mia,
    'Big Sis Mia': mia,
    'classmate': leo,
    'auntie': priya,
    'Priya Auntie': priya,
    'rival': viktor,
    'hustler': dre,
    'uncle': karim,
    'Uncle Karim': karim,
    'coach': ruth,
    'gm': volkov,
  };

  /// By [name] or by [title] (as stored in game records).
  static CoachId? lookup(String? key) =>
      byName(key) ??
      CoachId.values.where((c) => c.title == key).firstOrNull ??
      _legacy[key];

  List<String> lines(CoachCue cue) => [
    for (final l in coachLines[this]?[cue] ?? const <String>[]) tr(l),
  ];
}

/// Hand-written lines, always said to the player ("you") about the
/// opponent ("they"). `{tactic}` is filled in for [CoachCue.tactic].
const coachLines = <CoachId, Map<CoachCue, List<String>>>{
  CoachId.lee: {
    CoachCue.start: [
      'A new game. Take your time, I am not going anywhere.',
      'Let us begin. Measure twice, move once.',
      'Roll up your sleeves. We build this one piece at a time.',
    ],
    CoachCue.book: [
      'You know these moves. Good foundations.',
      'Good. These moves have held up for a hundred years.',
      'Standard parts, standard fit. Nothing wrong with that.',
    ],
    CoachCue.leftBook: [
      'No more map now. Go slowly and check each step.',
      'From here we draw our own plans.',
      'New ground. Check the footing before every step.',
    ],
    CoachCue.castled: [
      'King is safe behind the wall. Very good.',
      'Castled. Always lock the door before you start working.',
      'King in the corner, nice and snug. Now the real work.',
    ],
    CoachCue.great: [
      'Oh, that was a good one. I saw it too. Almost.',
      'Very nice. That one goes in my notebook.',
      'That move fits like a well-cut joint.',
    ],
    CoachCue.brilliant: [
      'Now where did that come from? Beautiful.',
      'Forty years at that park table and I never played that.',
    ],
    CoachCue.blunder: [
      'Ah. A loose bolt. It happens to everyone.',
      'Never mind. One cracked tile does not bring down the house.',
      'Oh dear. Well, we have fixed bigger leaks than this.',
    ],
    CoachCue.mistake: [
      'Hmm. Small wobble. Tighten it up and keep going.',
      'Not quite square. Let us level it on the next move.',
      'A little crooked, that one. Still standing, though.',
    ],
    CoachCue.theirBlunder: [
      'They left a piece out in the open. Pick it up.',
      'They forgot to tighten something. Go and look.',
      'Your opponent dropped a screw. Pick it up before they notice.',
    ],
    CoachCue.tactic: [
      'A {tactic}! Good eyes. Simple and strong.',
      'A {tactic}. Neat work, like a clean weld.',
      'Ha, a {tactic}. I had to look twice to see it.',
    ],
    CoachCue.ahead: [
      'You have more pieces now. Do not get proud, just keep going.',
      'Good, good. Strong frame. Now finish the job calmly.',
      'Ahead now. Slow and steady finishes the job.',
    ],
    CoachCue.behind: [
      'A little behind. Patience. Most games are not over when they look over.',
      'Many games turn late. Breathe, look for their mistakes.',
      'Behind, yes. Old machines still run if you treat them right.',
    ],
    CoachCue.objective: [
      'One more thing done. Step by step.',
      'Another part in place. The machine is coming together.',
      'Done. I will write that down.',
    ],
    CoachCue.idle: [
      'Check what every piece is doing. Like checking every bolt.',
      'Sit back for a moment. Then look at the board again.',
      'My friend at the park still owes me three games. Twenty years now.',
    ],
    CoachCue.win: [
      'You won! I will tell everyone at the park.',
      'A win, and a tidy one. Your notebook page looks good today.',
    ],
    CoachCue.loss: [
      'Lost? That is fine. Lose today, learn today.',
      'We lost this one. My notebook has many losses in it too.',
    ],
    CoachCue.draw: [
      'A draw. Nobody lost. That is a fair day.',
      'Even. Sometimes the scale balances. That is fine.',
    ],
  },
  CoachId.mia: {
    CoachCue.start: [
      'Okay, show me what you got. No pressure. Some pressure.',
      'I have like twenty minutes before class. Make them count.',
      'Alright, phone down, game face on.',
    ],
    CoachCue.book: [
      'Look at you, actually knowing the opening.',
      'Opening\'s on point. Who are you?',
      'Okay, you did your homework. Gold star, I guess.',
    ],
    CoachCue.leftBook: [
      'Okay, freestyling now. Brave.',
      'Out of the opening. This is the part where you actually think.',
      'No more cheat sheet. Let\'s see it.',
    ],
    CoachCue.castled: [
      'Good. Hide the king. That\'s like, rule one.',
      'Castled. Finally. I was getting nervous.',
      'King\'s safe. Now we can have fun.',
    ],
    CoachCue.great: [
      'Okay, that was actually good. Don\'t let it go to your head.',
      'Nice. I\'m screenshotting that.',
      'Okay, that\'s clean. I\'d have played that.',
    ],
    CoachCue.brilliant: [
      'Wait. Who taught you that? Not me. Wish it was me.',
      'Excuse me?? That was ridiculous. In a good way.',
    ],
    CoachCue.blunder: [
      'Oh no. Okay, breathe. We\'ve been through worse.',
      'Did you look at what that piece was guarding? Next time, please.',
      'Yikes. Okay, new rule: look before you leap.',
    ],
    CoachCue.mistake: [
      'Hmm, not your best. Shake it off.',
      'Eh. That one was lazy and you know it.',
      'Not a disaster. But I\'m judging a little.',
    ],
    CoachCue.theirBlunder: [
      'They just gave you something. Don\'t be polite, take it.',
      'They messed up. Your move, go get it.',
      'Wow, they really just left that there.',
    ],
    CoachCue.tactic: [
      'A {tactic}? Okay, nerd. I love it.',
      'A {tactic}! Okay, look at you.',
      'Nice {tactic}. I\'m stealing that.',
    ],
    CoachCue.ahead: [
      'You\'re way ahead. Don\'t do anything dumb now.',
      'This is where you usually get sloppy. Prove me wrong.',
      'Ahead. Now stay boring and win.',
    ],
    CoachCue.behind: [
      'We\'re down. So what? Make it messy, make them think.',
      'We\'re behind, not dead. Keep swinging.',
      'Down a bit. Make them earn it.',
    ],
    CoachCue.objective: [
      'Ticked a goal off. See? You can follow a plan.',
      'Goal done. Little by little.',
      'Okay, the plan\'s working. Keep going.',
    ],
    CoachCue.idle: [
      'I used to win this tournament in my sleep. Just saying.',
      'Focus. I can literally see you thinking about snacks.',
      'My coffee is getting cold over here. Move.',
    ],
    CoachCue.win: [
      'YES. That\'s what I\'m talking about. Rematch me later.',
      'You won! Okay, you\'re buying the snacks.',
    ],
    CoachCue.loss: [
      'Hey. It\'s one game. You\'re getting better, I see it.',
      'That one stung. We go again later, alright?',
    ],
    CoachCue.draw: [
      'A draw. Fine. Respectable. Barely.',
      'Draw. Not mad. Not happy. Medium.',
    ],
  },
  CoachId.leo: {
    CoachCue.start: [
      'Oh, this is gonna be so good. I watched three videos on this opening.',
      'Let\'s go! Remember: center, develop, castle. Easy. Ish.',
      'Okay okay okay, game time. I\'m not nervous, you\'re nervous.',
    ],
    CoachCue.book: [
      'That\'s theory! You\'re literally playing theory!',
      'Still in theory! A grandmaster played this exact move once!',
      'Book move! I know this one from a video!',
    ],
    CoachCue.leftBook: [
      'Out of prep! Now it\'s a real game.',
      'We\'re off the map! New territory!',
      'No more theory. Time to actually calculate. Gulp.',
    ],
    CoachCue.castled: [
      'Castled. Textbook. Like, actually from the textbook.',
      'Castled! King safety unlocked!',
      'Fun fact: castling is the only move that moves two pieces!',
    ],
    CoachCue.great: [
      'Oh, that\'s a good move! The engine would like that.',
      'That\'s exactly what the streamer would\'ve played!',
      'That\'s such a good move. I\'m writing it down.',
    ],
    CoachCue.brilliant: [
      'NO WAY. That\'s a clip. Somebody clip that.',
      'WAIT. Did you just do that on purpose?!',
    ],
    CoachCue.blunder: [
      'Oh no. Oh no no no. It\'s okay. Top players blunder too!',
      'Uh oh. Maybe check what\'s hanging before you move?',
      'Hmm. That piece was kind of important. Next move, double-check!',
    ],
    CoachCue.mistake: [
      'Hmm, I think there was something better. Maybe.',
      'Hmm, the video guy would say there was a better move.',
      'Small mistake. Totally fixable. Probably.',
    ],
    CoachCue.theirBlunder: [
      'They blundered! Do you see it? Do you see it?!',
      'They hung something! Look, look, look!',
      'Free stuff on the board! Grab it!',
    ],
    CoachCue.tactic: [
      'A {tactic}! We learned that one in club on Tuesday!',
      'A {tactic}! That\'s like level three tactics!',
      'That\'s a real {tactic}! I almost missed it!',
    ],
    CoachCue.ahead: [
      'You\'re totally winning. Don\'t throw, don\'t throw.',
      'We\'re up material! Trade pieces, that\'s what they always say!',
      'Winning position! Stay calm. I\'m not calm. You stay calm.',
    ],
    CoachCue.behind: [
      'Down material, but there\'s always swindles. Look for checks!',
      'We\'re losing a bit, but comebacks make the best clips.',
      'Okay, down material. Look for tricks! Checks! Anything!',
    ],
    CoachCue.objective: [
      'Task done! Plan in action!',
      'Another goal done! You\'re like a real tournament player!',
      'Plan complete! Next plan!',
    ],
    CoachCue.idle: [
      'Did you finish the homework? I did mine during blitz.',
      'Fun fact: there are more chess games than atoms. Probably.',
      'I tried a new opening last week. It went badly. Very badly.',
    ],
    CoachCue.win: [
      'GG! We have to analyze this after.',
      'You won!! Okay, we\'re reviewing this move by move.',
    ],
    CoachCue.loss: [
      'GG. We\'ll go over it in club. You had chances!',
      'Aw. Still, that middle part was really cool.',
    ],
    CoachCue.draw: [
      'A draw! Honestly, a fair result.',
      'A draw! Draws are underrated. Probably.',
    ],
  },
  CoachId.priya: {
    CoachCue.start: [
      'Sit up, clear your head. Every move needs a reason today.',
      'Let\'s see what you remember from last time.',
      'Phone away. Water nearby. We play properly.',
    ],
    CoachCue.book: [
      'Good, you studied. I can tell.',
      'Correct. Now remember why it\'s played.',
      'Good, the main line. Do you know the idea behind it?',
    ],
    CoachCue.leftBook: [
      'Out of the book. Now we see who was really listening.',
      'No more memory. Make a plan and stick to it.',
      'New position. Where is the weakest square on the board?',
    ],
    CoachCue.castled: [
      'Castled. Good. A safe king lets you think.',
      'Castled on time. That\'s discipline.',
      'Good. Now your rooks can talk to each other.',
    ],
    CoachCue.great: [
      'Very good. And you can explain why, can\'t you?',
      'See? When you think, you play well. Always think.',
      'Excellent. That move had a purpose.',
    ],
    CoachCue.brilliant: [
      'Oh! That is a move I would show my whole class.',
      'Wonderful. I want you to explain that to me afterward.',
    ],
    CoachCue.blunder: [
      'Why? Tell me why you played that. Exactly.',
      'Check what is hanging. Every move. Every single move.',
      'Stop. Before the next move, list everything they attack.',
    ],
    CoachCue.mistake: [
      'Hmm. Not terrible, but you rushed it.',
      'That move had no plan. Every move needs a plan.',
      'Careless. Look at their reply first next time.',
    ],
    CoachCue.theirBlunder: [
      'They gave you a gift. Check it is not a trap, then take it.',
      'They slipped. Double-check, then punish it.',
      'Your opponent was careless. Don\'t be careless back.',
    ],
    CoachCue.tactic: [
      'A {tactic}! See, the homework was not wasted.',
      'A {tactic}. Pattern spotted, well done.',
      'Good, a {tactic}. Now, can you see the follow-up?',
    ],
    CoachCue.ahead: [
      'You\'re ahead. No showing off. Finish it properly.',
      'Ahead. Simplify, and no risks.',
      'Good position. Now be strict with yourself.',
    ],
    CoachCue.behind: [
      'Down, but not out. I have saved worse. Fight.',
      'Behind. So we defend carefully and wait.',
      'It\'s not over. Find the most stubborn move.',
    ],
    CoachCue.objective: [
      'One goal done. Good. Now the next. No resting.',
      'Done. You see what a plan does?',
      'Good. That\'s one less problem on the board.',
    ],
    CoachCue.idle: [
      'Find your laziest piece. That one needs a job.',
      'What is their threat? Say it out loud if you have to.',
      'Slow down. The clock is not the enemy yet.',
    ],
    CoachCue.win: [
      'Well done. That is how it is supposed to look.',
      'A clean win. Now tell me which move mattered most.',
    ],
    CoachCue.loss: [
      'Lost? Okay. We find the moment it turned, then we fix it.',
      'It hurts, I know. Bring this game to our next lesson.',
    ],
    CoachCue.draw: [
      'A draw. Hmm. Fine. Next time, a win.',
      'Draw. Acceptable. Where did you let them off the hook?',
    ],
  },
  CoachId.viktor: {
    CoachCue.start: [
      'Let\'s see if you\'ve improved since you lost to me.',
      'I\'m only watching to scout you. Don\'t flatter yourself.',
      'Go on then. Impress me. I\'ll wait.',
    ],
    CoachCue.book: [
      'Memorized some theory, huh? Cute.',
      'Main line. How original.',
      'You know the opening. Congratulations, so does everyone.',
    ],
    CoachCue.leftBook: [
      'Out of book already? I go five moves deeper.',
      'Off book. Now we find out what you actually know.',
      'No more theory. This should be entertaining.',
    ],
    CoachCue.castled: [
      'Castled. Obvious, but fine.',
      'Castled. Even beginners know that one.',
      'King safe. Shame about the rest of your position.',
    ],
    CoachCue.great: [
      'Okay. That was decent. I\'d have found it faster.',
      'Not bad. Don\'t tell anyone I said that.',
      'Hm. I suppose that was the right move.',
    ],
    CoachCue.brilliant: [
      'Fine. That was really good. Where did you learn that?',
      'Okay. I\'m annoyed I didn\'t see that.',
    ],
    CoachCue.blunder: [
      'Ha! And you wanted to play me in the club final?',
      'Please play that move when it\'s my game.',
      'Wow. I\'m saving that one for when you get cocky.',
    ],
    CoachCue.mistake: [
      'Sloppy. You\'re better than that. Barely.',
      'That\'s the move I\'d hope you play against me.',
      'Lazy. I\'m taking notes for our next game.',
    ],
    CoachCue.theirBlunder: [
      'They gifted you one. Even you can\'t miss that.',
      'They blundered. Don\'t blunder it back.',
      'Free material. Try not to overthink it.',
    ],
    CoachCue.tactic: [
      'A {tactic}. Okay, I see you.',
      'A {tactic}. Fine. Lucky, but fine.',
      'Oh, a {tactic}. You\'ve been practicing. Annoying.',
    ],
    CoachCue.ahead: [
      'Up material. Now convert. That\'s the hard part.',
      'You\'re winning. Please don\'t mess it up, it\'s painful to watch.',
      'Up material. Even you should convert this.',
    ],
    CoachCue.behind: [
      'Down? Classic you. Fight, though. I want a rematch.',
      'Behind again. Make it hard for them at least.',
      'Down. I\'ve seen you come back before. Once.',
    ],
    CoachCue.objective: [
      'Following a plan for once. Noted.',
      'A plan that worked. Mark the date.',
      'Look at you, being strategic.',
    ],
    CoachCue.idle: [
      'My rating went up 40 this week. Just mentioning it.',
      'You play like you\'re scared of your own pieces.',
      'I\'d have moved already. Just saying.',
    ],
    CoachCue.win: [
      'You won. Don\'t get used to it. See you at the club.',
      'A win. Okay. I\'ll admit it was good. Once.',
    ],
    CoachCue.loss: [
      'Lost. Good. Now you know how I felt last time.',
      'Lost. Shake it off, I need you in shape for our game.',
    ],
    CoachCue.draw: [
      'Draw. Boring. But okay.',
      'A draw. Neither of us would have offered that.',
    ],
  },
  CoachId.dre: {
    CoachCue.start: [
      'Watch for the early queen trick. They always try it.',
      'Alright. Hands fast, eyes faster.',
      'Let\'s cook. Fast and clean.',
    ],
    CoachCue.book: [
      'Book moves. Safe. Kinda boring, but safe.',
      'Book move. Gotta know your openings in blitz.',
      'Yeah, that\'s the line. Keep it rolling.',
    ],
    CoachCue.leftBook: [
      'No more book. Now it gets fun.',
      'Off book. Now it\'s about who\'s faster.',
      'New position. Look for their loose pieces.',
    ],
    CoachCue.castled: [
      'King\'s tucked in. Now go bother theirs.',
      'Castled. Now you can swing.',
      'Safe king, free hands. Let\'s go.',
    ],
    CoachCue.great: [
      'Ooh, that\'s a nasty move. I like it.',
      'See, that\'s the stuff. Clean.',
      'That\'s a pro move right there.',
    ],
    CoachCue.brilliant: [
      'YO. Give that piece away like you mean it! Love it.',
      'Okay, that was filthy. In the best way.',
    ],
    CoachCue.blunder: [
      'Oof. In blitz, that\'s game over.',
      'You just handed them that one. Don\'t do that.',
      'Ouch. Speed kills. Slow down a hair.',
    ],
    CoachCue.mistake: [
      'Eh, little leak. Plug it.',
      'Little slip. Speed up your checks, not your hands.',
      'Meh. Not the cleanest. Move on.',
    ],
    CoachCue.theirBlunder: [
      'They left something hanging. Grab it.',
      'They slipped. Punish it.',
      'Free piece. Don\'t think, take. Okay, think a little.',
    ],
    CoachCue.tactic: [
      'A {tactic}! That\'s the trick I\'ve been waiting for.',
      'A {tactic}! Smooth.',
      'Ha, a {tactic}! They walked right into it.',
    ],
    CoachCue.ahead: [
      'You\'re up. Now squeeze. Don\'t let \'em breathe.',
      'Up and rolling. Don\'t give \'em air.',
      'You\'re winning. Trade down and walk it home.',
    ],
    CoachCue.behind: [
      'Down? Good. Now they relax. Set a trap.',
      'Behind is where the fun starts. Make it messy.',
      'Down? Look for checks. Every check is a chance.',
    ],
    CoachCue.objective: [
      'Plan\'s working. Keep the pressure on.',
      'Plan\'s done. Next.',
      'Good. Stack those wins.',
    ],
    CoachCue.idle: [
      'Clock\'s a piece too. Use it.',
      'I once won a game with eight seconds left and no queen. True story.',
      'Can\'t find a move? Find a threat.',
    ],
    CoachCue.win: [
      'Ha! Good game. That was clean.',
      'That\'s a W. Run it back?',
    ],
    CoachCue.loss: [
      'You got tricked. Happens to the best. Run it back.',
      'That one got away. Next one\'s ours.',
    ],
    CoachCue.draw: [
      'Draw. Nobody\'s happy. Fair.',
      'Draw. Eh. Shake hands, go again.',
    ],
  },
  CoachId.karim: {
    CoachCue.start: [
      'Grab a seat. Coffee\'s on the house during chess night.',
      'No rush. Good games are slow games. Let\'s play.',
      'Lights on, board set. Let\'s have a nice one.',
    ],
    CoachCue.book: [
      'The classic moves. Can\'t go wrong with those.',
      'Old faithful. People have loved this opening for years.',
      'Good known moves. The regulars play this every Thursday.',
    ],
    CoachCue.leftBook: [
      'Okay, no more book. Now we use our heads.',
      'Off the beaten path. Take it easy.',
      'Now we\'re on our own. Simple moves first.',
    ],
    CoachCue.castled: [
      'King in the corner, door closed. Smart.',
      'Castled. The king can relax now. So can you.',
      'Safe king. Like a corner table, nice and quiet.',
    ],
    CoachCue.great: [
      'Ha! That one I like. Strong.',
      'Good move. You saw it before I did!',
      'Very nice! That\'s a chess night move.',
    ],
    CoachCue.brilliant: [
      'Wow. The whole café would stand up for that one!',
      'Ha! Incredible. That one\'s going up on the café wall.',
    ],
    CoachCue.blunder: [
      'Ha! Oh no, you gave it for free! Okay, okay, we continue.',
      'Ohh. That one hurts. Drink some water, look again.',
      'Oops! Well, the game isn\'t over until the coffee is cold.',
    ],
    CoachCue.mistake: [
      'Eh, not the best. Next one will be better.',
      'Eh, little slip. No stress.',
      'Not perfect. Breathe, then look again.',
    ],
    CoachCue.theirBlunder: [
      'They dropped something. Pick it up!',
      'They slipped up. Go on, take it.',
      'Oh, they left that hanging. Your lucky day.',
    ],
    CoachCue.tactic: [
      'A {tactic}! Beautiful. I\'m telling everyone.',
      'Look at that, a {tactic}! Simple and sweet.',
      'A {tactic}. That would get a round of applause on Thursday.',
    ],
    CoachCue.ahead: [
      'You\'re ahead. Now trade, simplify, go to the endgame. Easy.',
      'Ahead. Trade the pieces, keep the rooks. Endgames are our friends.',
      'Good! Now go slowly. No hurry.',
    ],
    CoachCue.behind: [
      'Down a bit? I\'ve seen people come back from worse. Keep fighting.',
      'A little behind. Keep the rooks active, anything can happen.',
      'Down a bit? Rook endings save a lot of games. Trust me.',
    ],
    CoachCue.objective: [
      'One plan done. Good, good. Next one.',
      'Ha, done. You\'re following the plan nicely.',
      'Good. One step at a time.',
    ],
    CoachCue.idle: [
      'Rooks are lazy all game, then they win it at the end.',
      'Look for the open file. Rooks love an open road.',
      'One of my regulars still thinks bishops move like knights.',
    ],
    CoachCue.win: [
      'You won! That deserves a pastry.',
      'Nicely done! Stay for one more?',
    ],
    CoachCue.loss: [
      'Lost? It happens. Tomorrow another game. Always another game.',
      'Ah, lost this time. Come back Thursday, we\'ll play again.',
    ],
    CoachCue.draw: [
      'A draw. Shake hands, finish your coffee. Respect.',
      'A draw, all friends. Good game.',
    ],
  },
  CoachId.ruth: {
    CoachCue.start: [
      'Deep breath. Same checklist as always: center, develop, castle.',
      'Play the position, not the opponent. Let\'s begin.',
      'Clock set, mind clear. Center, develop, castle.',
    ],
    CoachCue.book: [
      'Good, known moves buy you time on the clock.',
      'Known theory. Good use of preparation.',
      'Main line. Save your thinking time for later.',
    ],
    CoachCue.leftBook: [
      'New position. Ask: what does each side want?',
      'Out of book. Make a plan: target, pieces, timing.',
      'New ground. Checks, captures, threats, then think.',
    ],
    CoachCue.castled: [
      'King safe. Now connect the rooks.',
      'Castled. Box ticked.',
      'King safe. Next on the list: rooks to the center.',
    ],
    CoachCue.great: [
      'Good move. You checked their threats first, I could tell.',
      'That\'s the kind of move that wins tournaments. Quietly.',
      'Correct. You followed the process.',
    ],
    CoachCue.brilliant: [
      'Excellent. Remember how you found that. Write it down later.',
      'Very well found. That came from calculation, not luck.',
    ],
    CoachCue.blunder: [
      'It happens. Before each move: checks, captures, threats.',
      'Reset. One bad move doesn\'t lose a game. Two might.',
      'Mistakes happen. What matters is the next move. Make it careful.',
    ],
    CoachCue.mistake: [
      'A small slip. Find their best reply before you move.',
      'Inaccurate. Slow down on the next one.',
      'Not your best. Run through the checklist.',
    ],
    CoachCue.theirBlunder: [
      'They left something loose. Count it twice, then take.',
      'Their mistake. Verify it, then take it.',
      'They left a gap. Look carefully at what they gave you.',
    ],
    CoachCue.tactic: [
      'A {tactic}. Good pattern recognition. That\'s training paying off.',
      'A {tactic}. Practice pays off.',
      'Good, a {tactic}. Keep spotting those.',
    ],
    CoachCue.ahead: [
      'You\'re ahead. Liquidate: trade pieces, not pawns. Stay calm.',
      'Ahead. Trade pieces, keep it simple.',
      'Advantage. Now, safety first. No loose pieces.',
    ],
    CoachCue.behind: [
      'Behind. Keep pieces on, find activity, be patient.',
      'Behind. Stay solid and look for counterplay.',
      'Down. Keep calm. Most games swing more than once.',
    ],
    CoachCue.objective: [
      'Task done. That\'s how a plan should look.',
      'Good. Tick, and on to the next goal.',
      'Another task done. Steady.',
    ],
    CoachCue.idle: [
      'Sit on your hands for a second. Then move.',
      'Worst piece first: which one is doing nothing?',
      'Ask yourself: what changed after their last move?',
    ],
    CoachCue.win: [
      'Well played. Review it tomorrow, with fresh eyes.',
      'A win. Note what worked and do it again.',
    ],
    CoachCue.loss: [
      'A loss teaches more than a win. We\'ll look at it.',
      'Lost. Find the one move you would take back.',
    ],
    CoachCue.draw: [
      'A draw. Solid. Now let\'s find where you could push.',
      'Draw. Steady play from both sides.',
    ],
  },
  CoachId.volkov: {
    CoachCue.start: [
      'Another game. Try not to embarrass the pieces.',
      'Nimzowitsch: the threat is stronger than its execution. Remember it.',
      'Sit. Concentrate. Chess does not forgive.',
    ],
    CoachCue.book: [
      'Theory. Good. At least someone still reads.',
      'Correct theory. Continue.',
      'This was known a century ago. Good.',
    ],
    CoachCue.leftBook: [
      'Out of theory. Now we see if you understand, or only remember.',
      'No more theory. Think for yourself. Carefully.',
      'Now the real chess begins.',
    ],
    CoachCue.castled: [
      'Castled. Correct. Unremarkable, but correct.',
      'King safe. Obvious, but necessary.',
      'Castled. Do not admire it. Continue.',
    ],
    CoachCue.great: [
      'Acceptable. Capablanca would nod. Maybe.',
      'That is the move. Do not look so surprised.',
      'Correct. Even I would play this.',
    ],
    CoachCue.brilliant: [
      'Tal would play this. Very well done.',
      'Morphy at the opera, 1858. You know that game? Good.',
    ],
    CoachCue.blunder: [
      'No. No, no. Tarrasch is turning in his grave.',
      'This move. Why? I ask sincerely. Why?',
      'Terrible. Now play the best defense you have ever played.',
    ],
    CoachCue.mistake: [
      'Imprecise. Botvinnik would make you annotate this.',
      'Inaccurate. Annotate this with a question mark.',
      'Weak. Think about the pawn structure next time.',
    ],
    CoachCue.theirBlunder: [
      'Your opponent is generous today. Do not be polite.',
      'They erred. Take it, without fear.',
      'A gift. Punish it.',
    ],
    CoachCue.tactic: [
      'A {tactic}. Tactics flow from a superior position. Fine.',
      'A {tactic}. Simple. Effective. Good.',
      'A {tactic}. Correct and economical.',
    ],
    CoachCue.ahead: [
      'Winning. Now the difficult part. Rubinstein converted like a machine.',
      'Winning. Convert without drama.',
      'Ahead. Capablanca would trade down and win the endgame.',
    ],
    CoachCue.behind: [
      'Losing. Lasker would make it complicated. So, complicate.',
      'Behind. Defend stubbornly. Many games are saved this way.',
      'Losing. Make every move difficult for them.',
    ],
    CoachCue.objective: [
      'Plan, executed. Nimzowitsch would approve. Grudgingly.',
      'Plan completed. Now another.',
      'Good. Strategy before tactics.',
    ],
    CoachCue.idle: [
      'In my day we analyzed adjourned games all night.',
      'Fischer said 1.e4 is best by test. You may disagree. You would be wrong.',
      'Pawns are the soul of chess. Philidor. Look at yours.',
    ],
    CoachCue.win: [
      'A win. Good. Now go study rook endings.',
      'You won. Now find your worst move in this game.',
    ],
    CoachCue.loss: [
      'Lost. Every master has lost thousands. Study why.',
      'A loss. Analyze it tonight. Not tomorrow.',
    ],
    CoachCue.draw: [
      'Draw. Respectable result. Nothing more.',
      'A draw. Half a point. Study where the other half went.',
    ],
  },
};

/// What training [set] together teaches, in one line.
String objectiveStyle(List<Objective> set) {
  final key = ([for (final o in set) o.index]..sort()).join();
  return switch (key) {
    '0' => tr(
      'The basics, strictly: safe moves, quick development, simple endings.',
    ),
    '1' => tr('Pressure: make them answer your threats.'),
    '2' => tr('Control: own the squares, improve your pieces.'),
    '3' => tr('Counter: read their plan and turn it against them.'),
    '12' => tr('Build and strike: improve everything, then break through.'),
    '23' => tr(
      'The squeeze: restrict their pieces and kill their plans until they '
      'crack.',
    ),
    '13' => tr('Sharp play: threats both ways, attacks and counterattacks.'),
    '123' => tr('Universal: whatever the position asks for.'),
    _ => andJoin(set.map((o) => o.label)),
  };
}
