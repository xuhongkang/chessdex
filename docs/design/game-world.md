# ChessDex game world: design proposal

Status: proposal. The first slice (the town hub behind **Settings → Town map**)
ships in 1.4; everything else here is a direction, not a commitment.

## Why a world at all

ChessDex is a training tool for 1000–2000 online players stuck in the
middlegame. The world is not there to add reasons to keep tapping. It's
there to give the training a shape you can remember:

- **Places** stand for kinds of practice, so "go to the park" means "play
  someone at your level" without reading a menu.
- **People** stand for opponents and coaches you already have, so a rematch
  with Bea feels like seeing someone again, not picking row 7 of a list.
- **Progress** is shown as where you're welcome, not as points.

Rule for every feature below: if it doesn't lead to a better game of chess,
or to coming back to play one, it doesn't go in. No currencies, no daily
chests, no streak punishment.

## The town map

A single pixel-art town seen from slightly above, one screen wide. Each
building is a hotspot that opens an existing screen:

| Place | Opens | Notes |
| --- | --- | --- |
| Chess Club | Practice lobby | The heart of town. Tiers become club ranks (below). |
| Park | Practice lobby, Pawn and Knight tiers pre-selected | Mr. Lee and Dre play here; casual games. |
| Puzzle Corner | Puzzles | A café table with a puzzle book; Karim's café. |
| Library | Database | Openings, keywords, famous games. |
| Arena | Online Play picker | The only door that leaves town; framed as "the big tournament hall". |
| Coach's Office | Coach picker, Playback | Your coach reviews your saved games here. |
| Post Office | Playback (shared links) | Where shared games "arrive". |

The classic menu stays. The town is an alternative skin over the same
routes and is off by default until the art is good enough.

### People in places

Opponents and coaches appear as small standing sprites outside the place
that fits them. Who stands where depends on:

- **Tier**: the Pawn tier is in the Park, Bishop and Rook in the Club,
  Queen and King upstairs in the Club (shown once unlocked).
- **Time of day** (device clock): Blitz Benny and Dre are in the Park in the
  afternoon; Karim's café chess night is in the evening; GM Volkov shows up
  at the Library on weekends.
- **Recent history**: someone you lost to last time stands by the door
  ("rematch?"); a ghost you scouted appears as a translucent figure by the
  Arena.

Tapping a person opens the lobby with that opponent selected. Nothing is
locked behind the map: every person is also in the lobby list.

## Social Agnes

Today Agnes (the optional AI key) mostly comments on the board. Board talk
is the thing the built-in lines already do well and cheaply, and it's where
an LLM is most likely to be confidently wrong. So Agnes moves toward the
social side:

- **Greetings** when you arrive in town or sit down: who's around, what
  they've been up to, in the opponent's or coach's voice.
- **Memory of your last game together**: "You got me with that knight on
  e5 last week." Built from the saved record (opening, result, the move the
  coach flagged), not from re-analysing the game.
- **Club gossip and rivalries**: Viktor is annoyed that you passed him in
  the ladder; Ms. Okafor's students are entering a tournament.
- **Invitations**: a rematch offer after a loss, a nudge to try a
  theme in Puzzle Corner that matches a tactic you missed.

Board-specific talk stays in the built-in, tested lines (coach director,
grades, tactics). Agnes gets the facts from the app (result, opening name,
flagged moves) and only writes the social framing. Without a key, people
use short built-in greetings, so nothing depends on it.

## Club progression

The existing tiers (Pawn → King) become **club ranks**. Beating two people
in a rank already unlocks the next; in town that's shown as:

- a new room in the Club opening (the Bishop room, the Rook room, the
  upstairs for Queen and King);
- your name on the club ladder board inside the Club (the beaten opponents,
  in order);
- a pin on your player card (the tier emblem already exists).

Puzzles feed the same feeling without mixing ratings: the Puzzle Corner
board shows your puzzle rating and theme stars. Ghosts never count toward
ranks, since they aren't club members.

## Art budget

Everything is made with the existing pipeline, so one person can keep it
consistent:

- **`tool/gen_sprites.py`**: ASCII sprite sheets → SVG and Dart pixel data.
  Add a `town.txt` sheet for buildings (about 48×40 each, seven of them),
  props (benches, lamps, trees, about 16×16), and a 24×32 standing-figure
  template.
- **`tool/gen_portraits.py`** already turns painted blueprints into 48px
  portraits for every coach and opponent. Standing figures reuse each
  person's palette from their portrait so they read as the same character.
- **Backdrop**: one 320×180 tile map (ground, paths, water) scaled by whole
  pixels; two palettes (day and evening) rather than a lighting system.
- **Motion**: the stepped animation already used on the title screen
  (2–4 frame idle bob, blinking windows). No skeletal animation.

Rough size: 7 buildings, ~20 props, 30 standing figures (one template plus
per-character palettes and a hat or hair layer each), 2 backdrop palettes.
That's what decides when the town is good enough to be the default.

## Later: a walkable overworld

The town could become walkable (move a pawn avatar between places, as in
Pokémon-style hubs). Not now, because:

- it adds travel time between the things you came to do;
- keyboard and touch movement plus collision is a real chunk of engine work;
- the clickable map already shows whether people like the metaphor.

If they do, the same map, hotspots and sprites carry over; walking is a
layer on top, not a rewrite.

## First slice (1.4)

- `TownScreen`: one pixel backdrop drawn in code and five hotspots (Chess
  Club, Puzzle Corner, Arena, Coach's Office for Playback, Library), each
  focusable with arrows or Tab and opened with Enter or a click, routing to
  the same places as the classic menu. Hover or focus shows the place name
  and what it's for. The Park and Post Office wait for the art.
- **Settings → Town map** switches the title screen between the town and
  the classic menu. Off by default.
- No people on the map yet, no Agnes changes yet.
