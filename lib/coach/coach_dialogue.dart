import 'package:chessdex/coach/agnes_client.dart';
import 'package:chessdex/coach/agnes_key_store.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/coach/coach_reader.dart';
import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/i18n/i18n.dart';

/// What the coach may talk about right now. [points] are ranked and already
/// checked against the board; the director picks one the coach hasn't said.
class CoachBrief {
  const CoachBrief({
    required this.playerWhite,
    required this.phase,
    this.opening,
    this.eval,
    this.points = const [],
  });

  final bool playerWhite;
  final GamePhase phase;
  final String? opening;

  /// Engine (or quick) evaluation in words, e.g. "you are slightly better".
  final String? eval;
  final List<CoachPoint> points;
}

/// Writes a coach's line around one talking point. Returns null when it
/// can't (no key, offline, or the reply broke the rules); the caller then
/// falls back to the coach's own lines.
abstract class CoachDialogue {
  bool get available;
  Future<String?> say(
    CoachId who,
    CoachBrief brief,
    CoachPoint point,
    String moment,
  );
}

class AgnesDialogue implements CoachDialogue {
  AgnesDialogue({AgnesClient? client, AgnesKeyStore? keys})
    : _client = client ?? AgnesClient(),
      _keys = keys ?? AgnesKeyStore.instance;

  final AgnesClient _client;
  final AgnesKeyStore _keys;

  @override
  bool get available => _keys.hasKey;

  @override
  Future<String?> say(
    CoachId who,
    CoachBrief brief,
    CoachPoint point,
    String moment,
  ) async {
    final key = _keys.key;
    if (key == null || key.isEmpty) return null;
    final support = _support(brief, point);
    final raw = await _client.complete(
      apiKey: key,
      system: coachSystemPrompt(who),
      user: coachUserPrompt(brief, point, moment, support),
      temperature: 0.6,
    );
    if (raw == null) return null;
    return guardCoachLine(
      raw,
      allowed: {
        ...squaresIn(point.text),
        for (final s in support) ...squaresIn(s.text),
      },
    );
  }

  static List<CoachPoint> _support(CoachBrief b, CoachPoint point) => [
    for (final p in b.points)
      if (p.text != point.text && p.kind != 'general') p,
  ].take(1).toList();
}

String coachSystemPrompt(CoachId who) =>
    'You are ${who.title}, ${who.roleEn.toLowerCase()}. You are the player\'s '
    'COACH, sitting on their side of the board during their chess game. '
    'Personality: ${who.blurbEn}\n'
    'Voice: ${who.voice}\n'
    'You are given a TALKING POINT that a chess engine has already checked. '
    'Say it to the player in your own words and voice.\n'
    'Point of view (most important):\n'
    '- "You" and "your" always mean the player you coach. The opponent is '
    'always "they" or "them". Never speak as the opponent or to the '
    'opponent.\n'
    '- You are on the player\'s team. Even when you tease or mock, you tease '
    'the player like a friend and want them to win; never cheer for the '
    'opponent\'s pieces or plans.\n'
    '- If the talking point is about the opponent\'s pieces, describe it as '
    'what THEY have or threaten, from the player\'s side.\n'
    'Rules:\n'
    '- One or two short sentences, under 30 words. Plain text only: no '
    'lists, quotes, emojis or markdown.\n'
    '- Only use chess facts written in the talking point or the background. '
    'Do not add anything else about pieces, squares or the position. If '
    'unsure, say less.\n'
    '- Never suggest or name a move, never write move notation, never tell '
    'the player what to play.\n'
    '- Never call a move good or bad, except to react to the moment as '
    'described.\n'
    '- ${who.level.speech}\n'
    '- Stay in character through personality and attitude. Talk like a '
    'normal person in plain English: no accents, dialect, foreign words or '
    'catchphrases.';

String coachUserPrompt(
  CoachBrief b,
  CoachPoint point,
  String moment,
  List<CoachPoint> support,
) {
  final side = b.playerWhite ? 'White' : 'Black';
  return [
    'Moment: $moment',
    'TALKING POINT: ${point.text}',
    'Background (only if it helps): the player you coach is $side, '
        '${b.phase.label.toLowerCase()}'
        '${b.opening == null ? '' : ', ${b.opening}'}'
        '${b.eval == null ? '' : '; ${b.eval}'}.'
        '${support.isEmpty ? '' : ' Also true: ${support.first.text}'}',
    'Your line:',
  ].join('\n');
}

final _sanMove = RegExp(
  r'(?<![A-Za-z])(?:[KQRBN][a-h]?[1-8]?x?[a-h][1-8]|[a-h]x[a-h][1-8]|'
  r'[a-h][1-8]-?[a-h][1-8]|O-O(?:-O)?|0-0(?:-0)?)(?![A-Za-z])',
);

final _moveAdvice = RegExp(
  r'\b(?:to|towards?|into)\s+[a-h][1-8]\b|'
  r'\b(?:play|take|takes|capture|captures|push)\s+(?:on\s+|at\s+)?[a-h][1-8]\b|'
  r'\b(?:best|good|great|bad|right|wrong|winning|strong|correct|only)\s+move\b|'
  r'\bshould\s+(?:move|play|take|capture)\b',
  caseSensitive: false,
);

/// Cleans an LLM reply into one or two short sentences, or null if it
/// slipped into move advice or named a square outside [allowed] (when
/// given), which means it made something up.
String? guardCoachLine(String raw, {Set<String>? allowed}) {
  var text = raw
      .replaceAll(RegExp(r'[*_`#>]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  text = text.replaceAll(RegExp('^["“”\']+|["“”\']+\$'), '').trim();
  if (text.isEmpty) return null;
  if (_sanMove.hasMatch(text) || _moveAdvice.hasMatch(text)) return null;
  if (allowed != null && !allowed.containsAll(squaresIn(text))) return null;
  // The catchphrase list blocks put-on accents in English lines. In Spanish
  // those same words and the opening marks ¿ ¡ are ordinary writing.
  if (I18n.instance.language == AppLanguage.en && soundsPerformative(text)) {
    return null;
  }
  final sentences = RegExp(r'[^.!?。！？]+[.!?。！？]+|[^.!?。！？]+$')
      .allMatches(text)
      .map((m) => m.group(0)!.trim())
      .where((s) => s.isNotEmpty);
  final chinese = I18n.instance.language.isChinese;
  text = sentences.take(2).join(chinese ? '' : ' ');
  if (text.length > 220) {
    final cut = text.substring(0, 220);
    final space = cut.lastIndexOf(' ');
    text = (space > 160 && !chinese ? cut.substring(0, space) : cut)
        .trimRight();
  }
  return text;
}

/// Accent spellings and borrowed catchphrases the cast must not use:
/// characters show personality, not a put-on accent.
final _performative = RegExp(
  r'\b(?:aiya+|habibi|yalla|khalas|mashallah|inshallah|beta|arre|acha|'
  r'shabash|chai|vamos|oye|mij[oa]|eso|abuela|mam[aá]|ay+|nyet|da|'
  r'tovarish|bozhe|obrigado|nossa|amigo|olá|ciao|mamma mia|'
  r'fuggedaboutit|innit)\b|¡|¿',
  caseSensitive: false,
);

bool soundsPerformative(String text) => _performative.hasMatch(text);

/// Squares a line names ("that d5 square").
Set<String> squaresIn(String text) => {
  for (final m in RegExp(
    r'(?<![A-Za-z0-9])([a-h][1-8])(?![A-Za-z0-9])',
  ).allMatches(text))
    m.group(1)!,
};
