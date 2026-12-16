# ChessDex i18n conventions

Languages: English (source), Simplified Chinese (`zh_Hans`), Traditional
Chinese (`zh_Hant`), French (`fr`), Russian (`ru`), Spanish (`es`).

## Runtime

`lib/i18n/i18n.dart`:

- `tr('English text')` returns the current language's text; missing entries
  fall back to English.
- `tr('{who} is thinking', {'who': who})` fills named placeholders.
- `trn(n, '{n} move', '{n} moves')` picks a plural form (`{n}` is filled).
- The English text is the lookup key. Changing English text means changing
  the key, so keep wording stable.

`lib/i18n/notation.dart`:

- `Notation.san('Nf3')` shows one SAN move in the reader's piece letters
  (French and Spanish Cf3, Spanish Ab5, Russian Кf3). `Notation.line(text)` does it for every move in
  running text. Use them wherever a move is *shown*. Never on PGN, engine I/O,
  typed-move parsing or keys.

## What to translate

All text a player reads: labels, buttons, titles, dialogs, snackbars, coach
and opponent speech, lessons, task prompts, reviews, tooltips, error messages
shown on screen.

## What not to translate

- `ValueKey`/`Key` strings, route paths, asset paths, settings/JSON keys,
  enum ids, analytics or log text (`debugPrint`, exceptions never shown).
- DOM selectors, JavaScript, PGN tags and moves, UCI, FEN, engine commands.
- Text sent to the AI coach model as a prompt (stays English; the model is
  told which language to answer in).
- Opening names (handled separately by `OpeningNames`).
- Square names (e4), SAN moves, numbers, ratings, ECO codes.

## How to convert

1. Static text: `Text('Your move')` → `Text(tr('Your move'))`.
   `const` widgets holding converted text lose `const`.
2. Interpolation becomes a whole-sentence template with named placeholders:
   `'$who resigned'` → `tr('{who} resigned', {'who': who})`.
   Placeholder names are lowercase words describing the value
   (`{piece}`, `{square}`, `{san}`, `{count}`, `{name}`).
3. Never build a sentence by joining translated fragments
   (`tr('Your') + ' ' + tr('knight')`). Word order differs between
   languages. Write one template per sentence shape. If a sentence picks
   between a few variants, write each full variant as its own template.
4. Noun phrases that go into a template (piece names like "knight",
   "your light-squared bishop") are translated on their own with `tr()` and
   passed in as placeholder values. Translators keep those in their base
   (nominative) form and phrase the template around them.
5. Plurals: `n == 1 ? '1 move' : '$n moves'` → `trn(n, '{n} move', '{n} moves')`.
6. `.toUpperCase()` on translated text is fine.
7. Fixed content in `const` data classes (lessons, keywords, people, game
   blurbs): keep the English literal in the data, store it in a private
   field, and expose a getter that translates:

   ```dart
   const Lesson({required String title}) : _title = title;
   final String _title;
   String get title => tr(_title);
   ```

   Put `// i18n: content` on its own line near the top of every file whose
   string literals are content, so the extractor collects every prose literal
   in it. Code that compares these strings or uses them as ids must use the
   raw English (`_title` or a dedicated id), never the translated getter.
8. Lists and maps of plain strings used as content in such files are
   translated where they are read (`tr(s)`).
9. A `tr()` argument must be a string literal (adjacent literals are fine),
   so the extractor can find it. Never `tr(variable)` except for content
   fields covered by rule 7 or 8.
10. No ellipsis character anywhere in English text.
