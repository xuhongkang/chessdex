import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/puzzles/puzzle.dart';
import 'package:chessdex/puzzles/puzzle_board.dart';
import 'package:chessdex/puzzles/puzzle_progress.dart';
import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_controls.dart';
import 'package:chessdex/ui/arcade/px_icons.dart';
import 'package:chessdex/ui/arcade/px_loader.dart';
import 'package:chessdex/ui/arcade/px_panel.dart';
import 'package:chessdex/ui/arcade/px_scaffold.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/settings_dialog.dart';

/// Offline puzzles: a rated stream at your level, or one theme at a time.
class PuzzleScreen extends StatefulWidget {
  const PuzzleScreen({super.key, this.bank});

  /// For tests; the bundled set otherwise.
  final PuzzleBank? bank;

  @override
  State<PuzzleScreen> createState() => _PuzzleScreenState();
}

enum _Outcome { solved, failed }

class _PuzzleScreenState extends State<PuzzleScreen> {
  static const _replyDelay = Duration(milliseconds: 450);

  final _progress = PuzzleProgress.instance;
  final _focus = FocusNode(debugLabel: 'puzzles');
  PuzzleBank? _bank;

  /// 0 rated, 1 themes.
  int _mode = 0;
  String? _theme;

  PuzzleRun? _run;
  String? _shownFen;
  String? _hint;
  String? _flash;
  bool _hinted = false;
  bool _recorded = false;
  _Outcome? _outcome;
  int? _delta;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    _progress.addListener(_changed);
    final given = widget.bank;
    if (given != null) {
      _bank = given;
      _next();
    } else {
      PuzzleBank.load().then((b) {
        if (!mounted) return;
        _bank = b;
        _next();
      });
    }
  }

  @override
  void dispose() {
    _token++;
    _progress.removeListener(_changed);
    _focus.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  bool get _picking => _mode == 1 && _theme == null;

  void _next() {
    final bank = _bank;
    if (bank == null || _picking) return;
    final puzzle = bank.next(
      rating: _progress.rating,
      theme: _theme,
      seen: _progress.seen,
    );
    final token = ++_token;
    setState(() {
      _run = puzzle == null ? null : PuzzleRun(puzzle);
      _shownFen = puzzle?.fen;
      _hint = _flash = null;
      _hinted = _recorded = false;
      _outcome = null;
      _delta = null;
    });
    if (puzzle == null) return;
    Future.delayed(const Duration(milliseconds: 600), () {
      if (!mounted || token != _token) return;
      _run!.setUp();
      FeedbackSystem.instance.emit(FeedbackIntent.move);
      setState(() => _shownFen = _run!.fen);
    });
  }

  void _record({required bool solved}) {
    final run = _run;
    if (run == null || _recorded) return;
    _recorded = true;
    _delta = _progress.record(
      id: run.puzzle.id,
      puzzleRating: run.puzzle.rating,
      themes: run.puzzle.themes,
      solved: solved,
      rated: !_hinted,
    );
  }

  void _onMove(String from, String to) {
    final run = _run;
    if (run == null || !run.solverToMove) return;
    final want = run.expected!;
    final promo = run.promotes(from, to)
        ? (want.startsWith('$from$to') && want.length == 5 ? want[4] : 'q')
        : '';
    final step = run.play('$from$to$promo');
    switch (step) {
      case PuzzleStep.illegal:
        return;
      case PuzzleStep.wrong:
        FeedbackSystem.instance.emit(FeedbackIntent.illegal);
        _record(solved: false);
        setState(() {
          _flash = to;
          _outcome = _Outcome.failed;
        });
        final token = _token;
        Future.delayed(const Duration(milliseconds: 700), () {
          if (mounted && token == _token) setState(() => _flash = null);
        });
      case PuzzleStep.correct:
        FeedbackSystem.instance.emit(FeedbackIntent.move);
        setState(() {
          _hint = null;
          _shownFen = run.fen;
        });
        _reply();
      case PuzzleStep.solved:
        FeedbackSystem.instance.emit(FeedbackIntent.badgeEarn);
        _record(solved: true);
        setState(() {
          _hint = null;
          _shownFen = run.fen;
          _outcome ??= _Outcome.solved;
        });
    }
  }

  void _reply() {
    final token = _token;
    Future.delayed(_replyDelay, () {
      if (!mounted || token != _token) return;
      if (_run!.reply() != null) {
        FeedbackSystem.instance.emit(FeedbackIntent.move);
        setState(() => _shownFen = _run!.fen);
      }
    });
  }

  void _showHint() {
    final run = _run;
    if (run == null || !run.solverToMove) return;
    setState(() {
      _hinted = true;
      _hint = run.expected!.substring(0, 2);
    });
  }

  Future<void> _showSolution() async {
    final run = _run;
    if (run == null || !run.started || run.done) return;
    _record(solved: false);
    setState(() => _outcome = _Outcome.failed);
    final token = _token;
    while (mounted && token == _token && !run.done) {
      if (run.solverToMove) {
        run.playExpected();
      } else {
        run.reply();
      }
      FeedbackSystem.instance.emit(FeedbackIntent.move);
      setState(() {
        _hint = null;
        _shownFen = run.fen;
      });
      await Future<void>.delayed(_replyDelay);
    }
  }

  void _setMode(int mode) {
    if (mode == _mode) return;
    setState(() {
      _mode = mode;
      _theme = null;
      _run = null;
    });
    _token++;
    if (mode == 0) _next();
  }

  void _pickTheme(String? theme) {
    setState(() => _theme = theme);
    if (theme == null) {
      _token++;
      setState(() => _run = null);
    } else {
      _next();
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.keyN && (_run?.done ?? false)) {
      _next();
    } else if (k == LogicalKeyboardKey.keyH) {
      _showHint();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return PxScaffold(
      dex: DexSize.slim,
      top: PxTopBar(
        title: tr('Puzzles'),
        onBack: () => context.go('/'),
        actions: const [SettingsButton()],
      ),
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: LayoutBuilder(
            builder: (context, c) {
              if (_bank == null) return const PxLoader();
              final wide = c.maxWidth >= 900;
              final side = _panel();
              if (_picking) {
                if (wide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 340,
                        child: SingleChildScrollView(child: side),
                      ),
                      const SizedBox(width: 16),
                      Expanded(child: ListView(children: [_themes()])),
                    ],
                  );
                }
                return ListView(
                  children: [side, const SizedBox(height: 16), _themes()],
                );
              }
              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: Center(child: _board())),
                    const SizedBox(width: 16),
                    SizedBox(
                      width: c.maxWidth >= 1200 ? 400 : 340,
                      child: SingleChildScrollView(child: side),
                    ),
                  ],
                );
              }
              return ListView(
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: _board(),
                  ),
                  const SizedBox(height: 16),
                  side,
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _board() {
    final run = _run;
    if (run == null || _shownFen == null) {
      return Text(
        tr('No puzzles here yet.'),
        style: AppType.bodySecondary(size: AppType.body),
      );
    }
    return PuzzleBoard(
      key: ValueKey('puzzle-${run.puzzle.id}'),
      fen: _shownFen!,
      whiteBottom: run.puzzle.solverWhite,
      lastMove: run.lastMove,
      hint: _hint,
      flash: _flash,
      enabled: run.solverToMove,
      onMove: _onMove,
    );
  }

  Widget _panel() {
    final p = _progress;
    final run = _run;
    final themes = {for (final t in puzzleThemes()) t.id: t};
    final picked = _theme == null ? null : themes[_theme];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PxTabs(
          labels: [tr('Rated'), tr('Themes')],
          index: _mode,
          onChanged: _setMode,
        ),
        const SizedBox(height: 12),
        Row(
          children:
              [
                    _Stat(
                      key: const ValueKey('puzzle-rating'),
                      label: tr('RATING'),
                      value: p.provisional ? '${p.rating}?' : '${p.rating}',
                      color: AppColors.accent,
                      delta: _delta,
                    ),
                    _Stat(
                      label: tr('STREAK'),
                      value: '${p.streak}',
                      color: AppColors.accentGreen,
                    ),
                    _Stat(label: tr('BEST'), value: '${p.bestStreak}'),
                    _Stat(
                      label: tr('TODAY'),
                      value: '${p.solvedOn(DateTime.now())}',
                      color: PixelPalette.cyan,
                    ),
                    _Stat(
                      label: tr('DAYS'),
                      value: '${p.dayStreak}',
                      color: AppColors.accentHot,
                    ),
                  ]
                  .expand((w) => [Expanded(child: w), const SizedBox(width: 6)])
                  .toList()
                ..removeLast(),
        ),
        if (!_picking && run != null) ...[
          const SizedBox(height: 12),
          if (picked != null)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                PxChip(
                  key: const ValueKey('puzzle-theme-back'),
                  label: picked.label,
                  caption: tr('Change theme'),
                  selected: true,
                  accent: AppColors.accentGreen,
                  onPressed: () => _pickTheme(null),
                ),
                if (databaseSectionFor(picked.id) case final section?)
                  PxChip(
                    key: const ValueKey('puzzle-theme-learn'),
                    label: tr('Learn'),
                    caption: tr('In the Database'),
                    selected: false,
                    accent: AppColors.accentHot,
                    onPressed: () => context.go('/database?section=$section'),
                  ),
              ],
            ),
          const SizedBox(height: 8),
          PxPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _headline(run),
                  key: const ValueKey('puzzle-status'),
                  style: AppType.bodyPrimary(
                    size: AppType.title,
                    weight: FontWeight.w700,
                    color: switch (_outcome) {
                      _Outcome.solved => AppColors.accentGreen,
                      _Outcome.failed when !run.done => AppColors.danger,
                      _ => AppColors.textPrimary,
                    },
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _detail(run),
                  style: AppType.bodySecondary(
                    size: AppType.readingSize(MediaQuery.sizeOf(context).width),
                  ),
                ),
                if (run.done) ...[
                  const SizedBox(height: 8),
                  Text(
                    [
                      tr('Puzzle {rating}', {'rating': run.puzzle.rating}),
                      for (final t in run.puzzle.themes)
                        if (themes[t] case final th?) th.label,
                    ].join(' · '),
                    style: AppType.label(color: AppColors.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (run.done)
            PxButton(
              key: const ValueKey('puzzle-next'),
              title: tr('Next puzzle'),
              primary: true,
              autofocus: true,
              accent: AppColors.accentGreen,
              trailing: const PxIcon(
                PxIcons.play,
                size: 14,
                color: PixelPalette.ink,
              ),
              onPressed: _next,
            )
          else
            Row(
              children: [
                Expanded(
                  child: PxButton(
                    key: const ValueKey('puzzle-hint'),
                    title: tr('Hint'),
                    dense: true,
                    enabled: run.solverToMove && _hint == null,
                    trailing: const PxIcon(
                      PxIcons.bulb,
                      size: 14,
                      color: AppColors.accent,
                    ),
                    onPressed: _showHint,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PxButton(
                    key: const ValueKey('puzzle-solution'),
                    title: tr('Solution'),
                    dense: true,
                    enabled: run.started,
                    accent: AppColors.danger,
                    onPressed: _showSolution,
                  ),
                ),
              ],
            ),
          if (!run.done) ...[
            const SizedBox(height: 8),
            PxButton(
              key: const ValueKey('puzzle-skip'),
              title: tr('Skip'),
              dense: true,
              onPressed: () {
                if (run.started && !_recorded) _record(solved: false);
                _next();
              },
            ),
          ],
          const SizedBox(height: 12),
          Text(
            tr(
              'Puzzles from the Lichess puzzle database (CC0). Hints and '
              'solutions leave your rating alone; a wrong move counts.',
            ),
            style: AppType.bodySecondary(
              size: AppType.readingSize(MediaQuery.sizeOf(context).width),
            ),
          ),
        ],
      ],
    );
  }

  String _headline(PuzzleRun run) {
    if (run.done) {
      return _outcome == _Outcome.solved && !_hinted
          ? tr('Solved!')
          : tr('Puzzle complete');
    }
    if (_outcome == _Outcome.failed) return tr('Not the move.');
    if (!run.started) return tr('Watch their move');
    return run.puzzle.solverWhite ? tr('White to move') : tr('Black to move');
  }

  String _detail(PuzzleRun run) {
    if (run.done) {
      final d = _delta;
      if (d == null || d == 0 || _hinted) {
        return tr('Your rating stays at {rating}.', {
          'rating': _progress.rating,
        });
      }
      return d > 0
          ? tr('+{n} rating. Streak {streak}.', {
              'n': d,
              'streak': _progress.streak,
            })
          : tr('{n} rating. Have another go at the next one.', {'n': d});
    }
    if (_outcome == _Outcome.failed) {
      return tr('Try again, or see the solution.');
    }
    if (!run.started) return tr('The puzzle starts after their move.');
    final left = run.puzzle.length - (run.played.length - 1) ~/ 2;
    return trn(
      left,
      'Find the right move. {n} move to go.',
      'Find the right move. {n} moves to go.',
    );
  }

  Widget _themes() {
    final bank = _bank!;
    final p = _progress;
    final themes = [
      for (final t in puzzleThemes())
        if (bank.count(t.id) > 0) t,
    ];
    return LayoutBuilder(
      key: const ValueKey('puzzle-themes'),
      builder: (context, c) {
        const gap = 10.0;
        final cols = ((c.maxWidth + gap) / 270).floor().clamp(1, 6);
        final width = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final t in themes)
              SizedBox(
                width: width,
                child: PxButton(
                  key: ValueKey('theme-${t.id}'),
                  title: t.label,
                  subtitle: t.blurb,
                  dense: true,
                  accent: AppColors.accentGreen,
                  focusOnHover: true,
                  trailing: _Stars(p.starsIn(t.id), solved: p.solvedIn(t.id)),
                  onPressed: () => _pickTheme(t.id),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Theme mastery: filled stars for each threshold reached.
class _Stars extends StatelessWidget {
  const _Stars(this.n, {required this.solved});

  final int n;
  final int solved;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < PuzzleProgress.stars.length; i++)
            Padding(
              padding: const EdgeInsets.only(left: 2),
              child: PxIcon(
                PxIcons.star,
                size: 12,
                color: i < n ? AppColors.accent : AppColors.border,
              ),
            ),
        ],
      ),
      const SizedBox(height: 4),
      Text(
        tr('{n} solved', {'n': solved}),
        style: AppType.label(color: AppColors.textSecondary),
      ),
    ],
  );
}

class _Stat extends StatelessWidget {
  const _Stat({
    super.key,
    required this.label,
    required this.value,
    this.color = AppColors.textPrimary,
    this.delta,
  });

  final String label;
  final String value;
  final Color color;
  final int? delta;

  @override
  Widget build(BuildContext context) {
    final d = delta;
    return PxBox(
      fill: PixelPalette.ink,
      edge: AppColors.border,
      shadowDepth: 0,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: AppType.label(color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(value, style: AppType.display(size: 16, color: color)),
                if (d != null && d != 0) ...[
                  const SizedBox(width: 4),
                  Text(
                    d > 0 ? '+$d' : '$d',
                    style: AppType.label(
                      color: d > 0 ? AppColors.accentGreen : AppColors.danger,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
