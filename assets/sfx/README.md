# Sound effects

Tones synthesized for ChessDex by `tool/gen_sfx.py` (sine, pulse,
triangle and noise voices). Public domain: free to use, remix, and
redistribute with no attribution required.

Regenerate after editing the note tables:

```bash
python3 tool/gen_sfx.py
```

| File | Intent (via FeedbackSystem) |
|---|---|
| `soft_press.wav` | `keywordHover` |
| `select.wav` | `uiHover` |
| `click.wav` | `uiPress` |
| `whoosh_open.wav` | `questOpen` |
| `whoosh_close.wav` | `questClose` |
| `soft_engage.wav` / `soft_release.wav` | `keywordBoardEngage` / `keywordBoardClear` |
| `confirm.wav` | `questConfirm` |
| `notify.wav` | `notify` |
| `badge.wav` | `badgeEarn` |
| `move.wav` | `move` (several moves at once, playback jumps) |
| `move_pawn/knight/bishop/rook/queen/king.wav` | `movePawn` to `moveKing` (quiet move by piece) |
| `capture.wav` | `capture` |
| `capture_heavy.wav` | `captureHeavy` (a rook or queen taken) |
| `check.wav` | `check` (low tritone stab; replaces the move's own sound) |
| `castle.wav` | `castle` (king sets down, rook slides in) |
| `lift.wav` | `pieceLift` (piece picked up by drag or tap) |
| `promote.wav` | `promote` |
| `game_start.wav` | `gameStart` |
| `win.wav` / `lose.wav` / `draw.wav` | `gameWin` / `gameLose` / `gameDraw` |
| `low_time.wav` | `lowTime` |
| `illegal.wav` | `illegal` |
| `tick.wav` | `tick` (keyboard menu navigation) |
| `tactic.wav` | `tactic` (fork / pin / skewer call-out) |
| `brilliant.wav` | `gradeBrilliant` (!! and !) |
| `blunder.wav` | `gradeBlunder` (? and ??) |
| `grade_up_1/2/3.wav` | `accuracyUp1/2/3` (letter up one, two, three+ steps) |
| `grade_down_1/2/3.wav` | `accuracyDown1/2/3` (letter down one, two, three+ steps) |
| `objective.wav` | `objectiveDone` |
| `coach.wav` | `coachSpeak` (soft two-note "mm-hm") |

Frequent UI sounds (hover, keyword hover, click, tick, board preview) are
sine-based, soft-attacked and low-passed so they stay warm and quiet;
chiptune voices are reserved for game events and rewards.

Do not play these from widgets directly — emit `FeedbackIntent`s.
