# ChessDex

**A study companion for online chess: play your games on Lichess and Chess.com, and learn theory while you do.**

ChessDex is a cross-platform app (macOS, Windows, Linux, Android, iOS) that puts a pixel-art
board, an opening book, coaches and training objectives around the games you already play
online. It is an educational tool built to support those platforms: the sites stay where the
games happen, and ChessDex adds structure, memory and a bit of personality around them. It
teaches ideas, not moves — the choices on the board are always yours.

Site: [xuhongkang.github.io/ChessDex](https://xuhongkang.github.io/ChessDex/)

## Why it exists

I started as a kid. My grandfather barely knew the rules, but he thought chess might be a fun
game to introduce to me, so he gave me an old, little-known book on how to win at chess. It was
basic stuff, but it hooked me. Before long neither my father nor my grandfather could beat me,
and I was going to the after-school chess club, where we played the old LEGO Chess game for its
capture animations as much as for the chess. It was casual, and that was the fun of it.

We moved a lot when I was a kid, and one move took us very far. A friend gave me a book then: Herman Grooten's
*Chess Strategy for Club Players*, the orange one. Everything around me was new and foreign, and
that book was the familiar thing. I read it until the binding gave out and pages slid loose.
Around the same time, online chess took off for the first time, long before the 2020 boom, and
it kept me connected to the game through every move since. I've enjoyed clubs at every stage
of school, and I've kept improving online as a casual player ever since.

ChessDex comes from two problems I keep running into.

**Getting from beginner to club player takes a long time, and the fun is fragile.** A friend
and I once swapped hobbies: he taught me Hearthstone, I taught him chess, and we both reached a
middling level in about two months. He then didn't touch chess for a long time. Learning that
fast is mostly trial and error, and it isn't much fun. Chess itself has no randomness; its
variety comes from the people across the board. Over-the-board play gives you the
conversation, the post-mortem, the feeling of your opponent's nerves. Online chess made the game
more relevant and more popular than ever, but it loses some of that, and when it's gone people
drift away. Part of what keeps you around for years is the commitment itself: the trip to the
club, the hours you put in.

**Most of us plateau.** After years of playing, plenty of people settle somewhere between 1500
and 2000. I don't lack the motivation to keep playing — a few blitz games are how I check my
own head between work and chores, and my results have been a steady reference through every
stage of my life. What's missing is the pull to get *better*. Clubs show the same thing:
talking through ideas lifts people below the plateau and gently pulls people above it back
down. Real improvement means the unglamorous work: systematic opening study, a training plan,
and an opponent who tests the same ideas consistently. Online play gives endless games, but
not consistent opponents with a consistent repertoire, and not a plan you can stick to.

So ChessDex is about bringing **theory into online chess**: structured objectives, an opening
book that knows your games, practice opponents with real repertoires, and coaches that add a
human element — sometimes superficial, but more than nothing. Lichess is excellent and free,
but its game review is light; Chess.com's deepest review sits behind a subscription. Both are
ahead of the curve, and this is just how the landscape looks. Hopefully ChessDex fills in a few
gaps and is useful to people.

## What it does

- **Objectives:** four directions in learning, each asking one question. Fundamentals
  ("Is it safe?", from Heisman) is the strict, beginner-friendly version of everything, with an optional
  look-before-you-move check. Pressure ("Where are their weaknesses?") covers attack,
  initiative and space. Control ("Which piece is worst?") covers maneuvering, coordination and
  pawn structure. Counter ("What do they want?") covers reading their plan, defending and
  counterattacking. Each is made of live tasks read off the board (outposts, bad bishops,
  entry squares, pawn breaks, mating nets), and each carries its own endgame stage. Every few
  moves a one-click quick check ("open or closed?", "where is their play coming from?")
  steers it. The other three questions are Aagaard's, and every idea borrowed from a player
  or teacher (Nimzowitsch's blockade, Capablanca's pawn islands, Tarrasch's rooks behind
  passed pawns) carries their name; the Database links each person to their ideas.
- **Coaches:** pick an objective, then a coach who trains it: one objective, a pair (build and
  strike, the squeeze, sharp play), or all three of Pressure, Control and Counter. A cast of
  characters who talk to you about the position: trade-offs, plans and
  the questions worth asking. Optional AI-written dialogue with your own API key; built-in
  lines otherwise.
- **Opening book:** about 3,800 named lines from
  [lichess-org/chess-openings](https://github.com/lichess-org/chess-openings) with next-move
  cards, plans, traps and tags.
- **Accuracy letter:** a grade from F to S+ that starts mid-scale and follows your recent form;
  sharp play lifts it quickly, and a big oversight leaves a mark that takes a while to recover.
- **Practice opponents:** Stockfish-backed characters with their own ratings, openings and
  temperaments, for when you want consistent sparring. Between about 1000 and 2100 they
  choose moves with [Maia-2](https://github.com/CSSLab/maia2), a network trained on real
  games, so they err the way players at that rating do; Stockfish still vetoes outright
  blunders their style wouldn't make. The 40 MB model downloads on first use (Settings →
  Human-like opponents); until then, and outside that range, the original built-in picker
  plays.
- **Ghosts:** type a Lichess or Chess.com username (no login) and ChessDex reads their public
  games: openings by colour, rating, usual pace. Then spar with their ghost in practice; it
  opens like them, plays at their rating and thinks about as long as they do. After an
  online game, **Scout opponent** finds who you just played from your own public games;
  Playback offers the same. Scouting is only ever shown after a game, never during one.
- **Puzzles:** about 4,700 puzzles from the
  [Lichess puzzle database](https://database.lichess.org/#puzzles) (CC0), bundled and
  offline. Rated mode keeps a local puzzle rating; Themes mode drills one motif (forks,
  back-rank mates, rook endgames) with stars per theme.
- **Database:** your history, replays with annotations, famous games, and a glossary of the
  ideas used throughout the app.
- **Town map (early):** Settings → Town map swaps the title menu for a small pixel town whose
  buildings lead to the same places. The plan for it is in `docs/design/game-world.md`.
- **Presentation:** pixel-art board and UI, chiptune music, synthesized sound effects.

## Download

| Platform | Practice | Online (Lichess, Chess.com) | Download |
|---|:---:|:---:|---|
| macOS (Apple Silicon + Intel) | ✅ | ✅ | `ChessDex-<version>-macos.dmg` |
| Windows 10/11 (x64) | ✅ | ✅ (WebView2) | `ChessDex-<version>-windows-x64.zip` |
| Linux (x64) — beta | ✅ | ✅ (WPE WebKit) | `ChessDex-<version>-linux-x64.tar.gz` |
| Android (arm64) | ✅ | ✅ | `ChessDex-<version>-android-arm64.apk` |
| iOS | ✅ | ✅ | build from source |

Grab the latest build from [Releases](https://github.com/xuhongkang/ChessDex/releases).

- **macOS:** open the DMG and drag **ChessDex** into **Applications**. Releases are signed
  with Developer ID and notarized, so the app opens without a Gatekeeper warning.
- **Windows** needs the WebView2 runtime (preinstalled on Windows 11 and current Windows 10).
- **Linux** renders the site with WPE WebKit. The release targets Debian 13+, Fedora 42+ and
  Arch; install WPE WebKit first:
  - Debian: `sudo apt install libwpewebkit-2.0-1 libwpebackend-fdo-1.0-1`
  - Fedora: `sudo dnf install wpewebkit`
  - Arch: `sudo pacman -S wpewebkit`

  Ubuntu 24.04 no longer packages WPE WebKit, so the release build doesn't run there.
- **iOS** builds aren't published (they need an Apple signing identity); run it from Xcode or
  `flutter run` on a device.

## Stack

| Layer | Choice |
|---|---|
| App | Flutter 3.50 / Dart 3, one codebase for five platforms |
| State | Riverpod, plus `ChangeNotifier` controllers for the live game |
| Navigation | go_router |
| Rules | the `chess` package for move legality, SAN and FEN |
| Sites | `flutter_inappwebview` (WKWebView, WebView2, Android WebView, WPE WebKit) |
| Practice | Stockfish: a downloaded binary over UCI on desktop, the embedded plugin on phones; Maia-2 via ONNX Runtime (`onnxruntime`) |
| Storage | SQLite (`sqflite` / `sqflite_common_ffi`) for the opening book, history and scouted games; OS keychain via `flutter_secure_storage` for logins |
| Audio | `audioplayers`; music is CC0, sound effects are generated by `tool/gen_sfx.py` |
| Art | hand-drawn pixel sprites compiled to code by `tool/gen_sprites.py`; Press Start 2P and Jersey 10 fonts |
| CI | GitHub Actions: release builds for every platform, and the site deploy |

## Architecture

```mermaid
flowchart LR
  Site["Lichess / Chess.com<br/>(embedded web view)"] <-- "selector packs + JS bridge" --> Session
  Stockfish["Stockfish<br/>(practice)"] <--> Session
  Session["GameSession<br/>(one game, any source)"] --> Board["Pixel board"]
  Session --> Objectives["Objectives engine"]
  Session --> Book["Opening book"]
  Session --> Accuracy["Accuracy watch"]
  Objectives --> Coach["Coach director"]
  Session --> History["History + replays"]
```

The design goal is that **every game looks the same to the rest of the app**. A practice game
against Stockfish and an online game on either site both produce a `GameSession`: the same move
list, clocks and result. The board, objectives, opening book, coaches and accuracy letter only
ever read from the session, so a feature written once works everywhere.

The online connection runs the real site in an embedded web view. A small JavaScript bridge
(`assets/js/bridge.js`) and versioned selector packs (`assets/selectors/`) keep the pixel
board in step with the page — moves, clocks, seeks and results — without depending on a
private API. When a site changes its markup, updating the selector pack is usually enough.

| Folder | What lives there |
|---|---|
| `lib/game/` | `GameSession`, app state, accuracy tracking, keychain storage |
| `lib/automation/` | the site bridge, selector packs and one adapter per site |
| `lib/engine/` | Stockfish installer, UCI and plugin backends, practice strength, Maia-2 (`maia/`) |
| `lib/scouting/` | public-game import, opening trees, scout reports, ghosts |
| `lib/puzzles/` | the puzzle bank, rating, board and screen |
| `lib/objectives/` | objective definitions, board reads, the task engine and its saved progress |
| `lib/openings/` | the SQLite opening book and its stars |
| `lib/coach/`, `lib/practice/` | coach and opponent casts, dialogue and directors |
| `lib/tactics/` | move insight, position grades, the accuracy model |
| `lib/history/` | saved games, famous games, share links |
| `lib/board/` | the board widget, painters, arrows |
| `lib/ui/` | screens, the arcade widget kit, theme, sound and music |
| `tool/` | asset generators, Stockfish fetch, packaging and signing scripts |

Logins are stored only in the OS keychain on your device and go nowhere but the site itself.

## Develop

```bash
flutter pub get
flutter run -d macos   # or windows / linux / an Android or iOS device
```

- **Linux** builds need the WPE WebKit development packages (see the
  `Linux build dependencies` step in `.github/workflows/release.yml`); with WPE WebKit older
  than 2.50, run `tool/patch_linux_plugins.sh` after `flutter pub get`.
- **Android** builds need `tool/patch_android_plugins.sh` after `flutter pub get`.
- **macOS:** run `tool/macos_signing.sh setup` once, so the keychain stops asking for your
  password after every rebuild. It signs with your Developer ID certificate if you have
  one, or creates a self-signed identity if not.
- Regenerate assets with the scripts in `tool/` (`gen_sprites.py`, `gen_sfx.py`,
  `build_openings_json.py --download`, `gen_opening_tags.py`, `build_puzzles.py`).
  `export_maia2_onnx.py` rebuilds the Maia-2 model; it is published separately as the
  `maia2-rapid-v1` pre-release asset, not committed.

Dependencies, build output and generated plugin files are not committed; `flutter pub get`
and the build recreate them. Lock files are committed so builds are reproducible.

### Tests

```bash
flutter analyze
flutter test --exclude-tags visual,manual
flutter test --tags visual test/visual   # renders screens to build/screens/
```

## Releases and site

- **Releases:** **Actions → Release → Run workflow.** The version is a patch bump of the
  latest release (tick **big release** for a minor bump; **dry run** only builds). It analyzes,
  tests, builds every platform and publishes the files listed under [Download](#download).
  macOS builds are signed with the identity in the `MACOS_SIGNING_P12_BASE64` and
  `MACOS_SIGNING_P12_PASSWORD` secrets (`tool/macos_signing.sh export Certificates.p12`
  stores them). With a Developer ID identity the DMG is also notarized using an App Store
  Connect API key in `APPLE_API_KEY_P8_BASE64`, `APPLE_API_KEY_ID` and `APPLE_API_ISSUER_ID`
  (`tool/macos_signing.sh notary-secrets AuthKey_XXXX.p8 KEY_ID ISSUER_ID`). The APK
  is signed with `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`
  and optionally `ANDROID_KEY_PASSWORD`, or a debug key without them.
- **Site:** `docs/` is the landing page. `tool/build_site.py` copies it and bakes in the
  latest release's version and download links, so the page never needs editing for a
  release. It is published to GitHub Pages at the end of every release, and on pushes to
  `main` that change `docs/` (other pushes leave it alone). Run
  `python3 tool/build_site.py /tmp/site` to preview the built page.

## License

ChessDex is free software under the [GNU General Public License v3.0](LICENSE).

It builds on other open work: [Stockfish](https://stockfishchess.org/) (GPL-3.0),
[Maia-2](https://github.com/CSSLab/maia2) by the University of Toronto CSSLab (MIT), run with
[ONNX Runtime](https://onnxruntime.ai/) (MIT), the
[Lichess opening names](https://github.com/lichess-org/chess-openings) (CC0), the
[Lichess puzzle database](https://database.lichess.org/#puzzles) (CC0), music from
[OpenGameArt](https://opengameart.org/) (CC0, see `assets/music/SOURCES.md`), and the
Press Start 2P and Jersey 10 fonts (SIL Open Font License, see `assets/fonts/`).
