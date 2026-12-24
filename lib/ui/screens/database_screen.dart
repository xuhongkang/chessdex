import 'package:chess/chess.dart' as ch;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/arcade/px_loader.dart';

import 'package:chessdex/board/board_arrow.dart';
import 'package:chessdex/board/board_lines.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/game/app_controller.dart';
import 'package:chessdex/game/game_phase.dart';
import 'package:chessdex/history/famous_games.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/i18n/notation.dart';
import 'package:chessdex/i18n/opening_names.dart';
import 'package:chessdex/keywords/chess_people.dart';
import 'package:chessdex/keywords/keyword_definition.dart';
import 'package:chessdex/keywords/keyword_registry.dart';
import 'package:chessdex/objectives/models.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/objectives/objectives_controller.dart';
import 'package:chessdex/openings/book_stars.dart';
import 'package:chessdex/openings/opening_repository.dart';
import 'package:chessdex/tactics/move_insight.dart';
import 'package:chessdex/tactics/position_grade.dart';
import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_controls.dart';
import 'package:chessdex/ui/arcade/px_icons.dart';
import 'package:chessdex/ui/arcade/px_panel.dart';
import 'package:chessdex/ui/arcade/px_pressable.dart';
import 'package:chessdex/ui/arcade/px_scaffold.dart';
import 'package:chessdex/ui/arcade/px_sprite.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/coach_panel.dart';
import 'package:chessdex/ui/widgets/material_strip.dart';
import 'package:chessdex/ui/widgets/mini_board.dart';
import 'package:chessdex/ui/widgets/move_marks.dart';
import 'package:chessdex/ui/widgets/opening_cards_panel.dart';
import 'package:chessdex/ui/widgets/settings_dialog.dart';
import 'package:chessdex/ui/widgets/tag_chip.dart';

enum DbSection {
  openings,
  keywords,
  objectives,
  grades,
  coaches,
  famous,
  tips;

  String get label => switch (this) {
    openings => tr('Openings'),
    keywords => tr('Keywords'),
    objectives => tr('Objectives'),
    grades => tr('Grades'),
    coaches => tr('Coaches'),
    famous => tr('Famous'),
    tips => tr('Tips'),
  };
}

/// The collection: every opening position, keyword, objective (with its
/// branches and tasks), grade and coach, browsable outside a game.
class DatabaseScreen extends ConsumerStatefulWidget {
  const DatabaseScreen({super.key, this.initial = DbSection.openings});

  final DbSection initial;

  @override
  ConsumerState<DatabaseScreen> createState() => _DatabaseScreenState();
}

class _DatabaseScreenState extends ConsumerState<DatabaseScreen> {
  late DbSection _section = widget.initial;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    final controller = ref.read(appControllerProvider);
    if (controller.openingsReady) {
      _ready = true;
    } else {
      controller.bootstrap().whenComplete(() {
        if (mounted) setState(() => _ready = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final openings = ref.watch(appControllerProvider).openings;
    final body = switch (_section) {
      DbSection.openings =>
        _ready
            ? _OpeningsSection(openings: openings)
            : PxLoader(label: tr('Loading openings')),
      DbSection.keywords => const _KeywordsSection(),
      DbSection.objectives => const _ObjectivesSection(),
      DbSection.grades => const _GradesSection(),
      DbSection.coaches => const _CoachesSection(),
      DbSection.famous => const _FamousSection(),
      DbSection.tips => const _TipsSection(),
    };
    return PxScaffold(
      dex: DexSize.slim,
      top: PxTopBar(
        title: tr('Database'),
        onBack: () => context.go('/'),
        actions: const [SettingsButton()],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, c) {
                final chips = [
                  for (final s in DbSection.values)
                    PxChip(
                      key: ValueKey('db-${s.name}'),
                      label: s.label,
                      width: 112,
                      focusOnHover: true,
                      selected: s == _section,
                      onPressed: () => setState(() => _section = s),
                    ),
                ];
                if (c.maxWidth >= 900) {
                  return Wrap(spacing: 8, runSpacing: 8, children: chips);
                }
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final chip in chips) ...[
                        chip,
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ shared

/// Board-side panel beside a scrolling list; one scroll on narrow screens.
class _Wide extends StatelessWidget {
  const _Wide({
    required this.side,
    required this.main,
    this.sideWidth = 360,
    this.pin,
  });

  final Widget side;
  final List<Widget> main;
  final double sideWidth;

  /// Stays above the narrow scroll so the current pick remains readable.
  final Widget? pin;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      if (c.maxWidth < 900) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (pin != null) ...[pin!, const SizedBox(height: 8)],
            Expanded(
              child: ListView(
                key: const ValueKey('db-scroll'),
                children: [side, const SizedBox(height: 12), ...main],
              ),
            ),
          ],
        );
      }
      final pane = c.maxWidth >= 1200 ? sideWidth + 60 : sideWidth;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: pane,
            child: SingleChildScrollView(child: side),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: ListView(key: const ValueKey('db-scroll'), children: main),
          ),
        ],
      );
    },
  );
}

/// Database tags use the app-wide chip.
class _Tag extends StatelessWidget {
  const _Tag(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => TagChip(text, color: color);
}

String _tagLabel(OpeningTag t) => switch (t) {
  OpeningTag.gambit => tr('GAMBIT'),
  OpeningTag.aggressive => tr('AGGRESSIVE'),
  OpeningTag.trappy => tr('TRAPPY'),
  OpeningTag.solid => tr('SOLID'),
  OpeningTag.positional => tr('POSITIONAL'),
  OpeningTag.counterGambit => tr('COUNTER GAMBIT'),
  OpeningTag.kingSafetyCritical => tr('KING SAFETY CRITICAL'),
  OpeningTag.openGame => tr('OPEN GAME'),
  OpeningTag.closed => tr('CLOSED'),
  OpeningTag.semiOpen => tr('SEMI OPEN'),
};

Color _tagColor(OpeningTag t) => switch (t) {
  OpeningTag.gambit || OpeningTag.counterGambit => AppColors.accentHot,
  OpeningTag.aggressive || OpeningTag.trappy => AppColors.accent,
  OpeningTag.kingSafetyCritical => AppColors.danger,
  _ => AppColors.accentBlue,
};

/// Objectives as chips, all of them.
class _ObjectiveTags extends StatelessWidget {
  const _ObjectiveTags(this.objectives);
  final List<Objective> objectives;

  @override
  Widget build(BuildContext context) =>
      TagRow([for (final c in objectives) objectiveChip(c)], wrap: true);
}

TextStyle _bodyOf(BuildContext context) => AppType.bodyPrimary(
  size: AppType.readingSize(MediaQuery.sizeOf(context).width),
  height: 1.25,
);
TextStyle _dimOf(BuildContext context) => AppType.bodySecondary(
  size: AppType.readingSize(MediaQuery.sizeOf(context).width),
  height: 1.25,
);

// ---------------------------------------------------------------- openings

class _OpeningsSection extends StatefulWidget {
  const _OpeningsSection({required this.openings});
  final OpeningRepository openings;

  @override
  State<_OpeningsSection> createState() => _OpeningsSectionState();
}

class _OpeningsSectionState extends State<_OpeningsSection> {
  final _query = TextEditingController();
  List<String> _uci = [];
  List<String> _san = [];

  OpeningRepository get _book => widget.openings;

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
    BookStars.instance.addListener(_onStars);
  }

  void _onStars() => setState(() {});

  @override
  void dispose() {
    BookStars.instance.removeListener(_onStars);
    _query.dispose();
    super.dispose();
  }

  void _push(OpeningCard c) => setState(() {
    _uci = [..._uci, c.uci];
    _san = [..._san, c.moveSan];
  });

  void _jump(int plies) => setState(() {
    _uci = _uci.sublist(0, plies);
    _san = _san.sublist(0, plies);
  });

  void _open(OpeningLine line) => setState(() {
    _uci = [...line.uci];
    _san = [...line.moves];
    _query.clear();
  });

  String get _fen {
    final b = ch.Chess();
    for (final u in _uci) {
      b.move({
        'from': u.substring(0, 2),
        'to': u.substring(2, 4),
        if (u.length > 4) 'promotion': u[4],
      });
    }
    return b.fen;
  }

  @override
  Widget build(BuildContext context) {
    final line = _book.deepestLine(_uci);
    final here = _book.currentLine(_uci);
    final tags = _book.tagsFor(_uci);
    final plan = _book.planFor(_uci);
    final trap = _book.trapFor(_uci);
    final next = _book.nextMoves(_uci, starred: BookStars.instance.paths);
    final hits = _book.search(_query.text);

    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MiniBoard(
          key: const ValueKey('db-board'),
          fen: _fen,
          lastMove: _uci.isEmpty ? null : _uci.last,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            PxIconButton(
              icon: PxIcons.back,
              tooltip: tr('Back one move'),
              enabled: _uci.isNotEmpty,
              onPressed: () => _jump(_uci.length - 1),
            ),
            const SizedBox(width: 8),
            PxButton(
              title: tr('Start'),
              dense: true,
              expand: false,
              onPressed: _uci.isEmpty ? null : () => _jump(0),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final (i, san) in _san.indexed)
              PxPressable(
                onPressed: () => _jump(i + 1),
                builder: (context, s) => Text(
                  '${i.isEven ? '${i ~/ 2 + 1}.' : ''}${Notation.san(san)}',
                  style: AppType.mono(
                    color: i == _san.length - 1
                        ? AppColors.accent
                        : s.active
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
          ],
        ),
      ],
    );

    final info = PxBox(
      key: const ValueKey('db-position'),
      fill: PixelPalette.ink,
      edge: AppColors.accent,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _uci.isEmpty
                ? tr('STARTING POSITION')
                : switch (here?.name ?? line?.name) {
                    final name? => OpeningNames.display(name),
                    null => tr('Off the named lines'),
                  },
            style: AppType.bodyPrimary(
              size: AppType.questTitle,
              color: AppColors.textPrimary,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (here != null || line != null)
                _Tag((here ?? line)!.eco, AppColors.textSecondary),
              for (final t in {...tags, ...?plan?.tags})
                _Tag(_tagLabel(t), _tagColor(t)),
              if (trap != null)
                _Tag(
                  trap.severity == TrapSeverity.avoid ? tr('TRAP') : tr('WARN'),
                  AppColors.accentHot,
                ),
            ],
          ),
          if (plan != null) ...[
            const SizedBox(height: 10),
            for (final white in const [true, false])
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 64,
                      child: Text(
                        white ? tr('WHITE') : tr('BLACK'),
                        style: AppType.label(),
                      ),
                    ),
                    _Tag(
                      plan.forSide(white).label.toUpperCase(),
                      planColor(plan.forSide(white)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(plan.explain(white), style: _dimOf(context)),
                    ),
                  ],
                ),
              ),
            if (plan.structure.isNotEmpty)
              Text(
                tr('Structure: {structure}', {
                  'structure': plan.structure.replaceAll('_', ' '),
                }),
                style: _dimOf(context),
              ),
          ],
          if (trap != null && trap.rationale.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(trap.shownRationale, style: _bodyOf(context)),
          ],
        ],
      ),
    );

    final main = <Widget>[
      PxTextField(
        controller: _query,
        label: tr('Search openings (name or ECO)'),
      ),
      if (hits.isNotEmpty) ...[
        const SizedBox(height: 8),
        for (final l in hits.take(12))
          _LineRow(line: l, onPressed: () => _open(l)),
        const SizedBox(height: 8),
      ],
      const SizedBox(height: 12),
      info,
      const SizedBox(height: 12),
      PxHeader(
        next.isEmpty
            ? tr('End of book')
            : tr('Book moves ({count})', {'count': next.length}),
        accent: AppColors.accent,
      ),
      const SizedBox(height: 8),
      for (final c in next)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: _NextMoveRow(
            card: c,
            plan: _book.planAfter(_uci, c.uci),
            whiteToMove: _uci.length.isEven,
            onPressed: () => _push(c),
          ),
        ),
    ];

    final pin = PxBox(
      key: const ValueKey('db-pin'),
      fill: PixelPalette.ink,
      edge: AppColors.accent,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Text(
        _uci.isEmpty
            ? tr('STARTING POSITION')
            : switch (here?.name ?? line?.name) {
                final name? => OpeningNames.display(name),
                null => tr('Off the named lines'),
              },
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppType.bodyPrimary(
          size: AppType.minBody,
          weight: FontWeight.w700,
        ),
      ),
    );

    return _Wide(side: side, main: main, sideWidth: 380, pin: pin);
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line, required this.onPressed});
  final OpeningLine line;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => PxPressable(
    onPressed: onPressed,
    builder: (context, s) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Text(line.eco, style: AppType.mono(color: AppColors.accent)),
          ),
          Expanded(
            child: Text(
              OpeningNames.display(line.name),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: s.active ? _bodyOf(context) : _dimOf(context),
            ),
          ),
        ],
      ),
    ),
  );
}

class _NextMoveRow extends StatelessWidget {
  const _NextMoveRow({
    required this.card,
    required this.plan,
    required this.whiteToMove,
    required this.onPressed,
  });

  final OpeningCard card;
  final PlanInfo? plan;
  final bool whiteToMove;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final side = plan?.forSide(whiteToMove);
    final edge = card.isMistake
        ? AppColors.danger
        : card.isPunish
        ? AppColors.accent
        : card.isTrap
        ? AppColors.accentHot
        : null;
    final trapName = card.trap?.shownName ?? '';
    final row = PxPressable(
      key: ValueKey('db-move-${card.uci}'),
      onPressed: onPressed,
      focusOnHover: true,
      builder: (context, s) => PxBox(
        fill: s.active ? AppColors.surfaceElevated : AppColors.surface,
        edge: edge ?? (s.active ? AppColors.accent : AppColors.border),
        pressed: s.pressed,
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        child: Row(
          children: [
            SizedBox(
              width: 64,
              child: Text(
                Notation.san(card.moveSan),
                style: AppType.display(
                  size: 14,
                  color: card.isMistake
                      ? AppColors.textPrimary
                      : AppColors.accent,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    card.isPunish && trapName.isNotEmpty
                        ? tr('Springs {trap}', {'trap': trapName})
                        : card.isMistake && trapName.isNotEmpty
                        ? tr('Falls into {trap}', {'trap': trapName})
                        : OpeningNames.display(card.name),
                    style: _bodyOf(context),
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      if (card.eco.isNotEmpty)
                        _Tag(card.eco, AppColors.textSecondary),
                      if (side != null)
                        _Tag(side.label.toUpperCase(), planColor(side)),
                      for (final t in card.tags.take(2))
                        _Tag(_tagLabel(t), _tagColor(t)),
                      if (card.isPunish)
                        _Tag(tr('CAUGHT YA'), AppColors.accent)
                      else if (card.trap != null)
                        _Tag(
                          card.trap!.severity == TrapSeverity.avoid
                              ? tr('TRAP')
                              : tr('WARN'),
                          edge ?? AppColors.accentHot,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (card.starred)
              const PxIcon(PxIcons.star, size: 12, color: AppColors.accent),
          ],
        ),
      ),
    );
    final why = card.trap?.rationale ?? '';
    return why.isEmpty ? row : Tooltip(message: why, child: row);
  }
}

// ---------------------------------------------------------------- keywords

const _startFen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

class _KeywordsSection extends StatefulWidget {
  const _KeywordsSection();

  @override
  State<_KeywordsSection> createState() => _KeywordsSectionState();
}

class _KeywordsSectionState extends State<_KeywordsSection> {
  int _index = 0;

  /// A person picked instead of a keyword.
  ChessPerson? _person;

  static const _personAccent = AppColors.accent;

  void _showKeyword(int i) => setState(() {
    _index = i;
    _person = null;
  });

  void _pickKeyword(String id) {
    final i = KeywordRegistry.all.indexWhere((k) => k.id == id);
    if (i >= 0) _showKeyword(i);
  }

  Widget _personTag(ChessPerson p) => PxChip(
    key: ValueKey('kw-person-${p.nameEn}'),
    label: p.name,
    selected: _person == p,
    accent: _personAccent,
    onPressed: () => setState(() => _person = p),
  );

  Widget _keywordTag(String id) => PxChip(
    key: ValueKey('kw-link-$id'),
    label: tr(id),
    selected: false,
    accent: AppColors.accentGreen,
    onPressed: () => _pickKeyword(id),
  );

  Widget _links(String head, Color accent, List<Widget> tags) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 10),
      Text(head, style: AppType.label(color: accent)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 8, children: tags),
    ],
  );

  Widget _personPreview(ChessPerson p) => Column(
    key: ValueKey('kw-person-card-${p.nameEn}'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        p.full.toUpperCase(),
        style: AppType.display(size: 16, color: _personAccent),
      ),
      const SizedBox(height: 6),
      Text(p.known, style: _dimOf(context)),
      const SizedBox(height: 10),
      Text(tr('ABOUT'), style: AppType.label(color: _personAccent)),
      const SizedBox(height: 4),
      Text(
        p.about,
        key: const ValueKey('kw-person-about'),
        style: _bodyOf(context),
      ),
      const SizedBox(height: 10),
      Text(tr('IDEAS'), style: AppType.label(color: _personAccent)),
      const SizedBox(height: 4),
      Text(
        p.ideas,
        key: const ValueKey('kw-person-ideas'),
        style: _bodyOf(context),
      ),
      _links(tr('KEYWORDS'), AppColors.accentGreen, [
        for (final k in p.keywords) _keywordTag(k),
      ]),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final all = KeywordRegistry.all;
    final def = all[_index];
    final effect = def.example ?? KeywordBoardEffect.none;
    final people = ChessPerson.behind(def.id);

    final preview = switch (_person) {
      final p? => _personPreview(p),
      null => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MiniBoard(
            key: ValueKey('kw-board-${def.id}'),
            fen: effect.demoFen ?? _startFen,
            highlights: effect.highlightSquares,
            arrows: effect.arrows,
          ),
          const SizedBox(height: 10),
          Text(
            def.name.toUpperCase(),
            style: AppType.display(size: 16, color: AppColors.accentGreen),
          ),
          const SizedBox(height: 6),
          Text(def.gloss, style: _bodyOf(context)),
          if (effect.demoCaption != null) ...[
            const SizedBox(height: 6),
            Text(effect.demoCaption!, style: _dimOf(context)),
          ],
          if (def.aliases.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              tr('Also: {aliases}', {'aliases': def.aliases.join(', ')}),
              style: _dimOf(context),
            ),
          ],
          if (people.isNotEmpty)
            _links(tr('PEOPLE'), _personAccent, [
              for (final p in people) _personTag(p),
            ]),
        ],
      ),
    };

    final list = <Widget>[
      Text(
        tr(
          'Hover a keyword to preview it on the board. In games, these words '
          'glow inside objective tasks. Gold tags are the players and '
          'teachers behind the ideas.',
        ),
        style: _dimOf(context),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (i, k) in all.indexed)
            MouseRegion(
              onEnter: (_) => _showKeyword(i),
              child: PxChip(
                key: ValueKey('kw-${k.id}'),
                label: k.name,
                selected: _person == null && i == _index,
                accent: AppColors.accentGreen,
                onPressed: () => _showKeyword(i),
              ),
            ),
        ],
      ),
      const SizedBox(height: 16),
      Text(tr('PEOPLE'), style: AppType.label(color: _personAccent)),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final p in ChessPerson.values)
            MouseRegion(
              onEnter: (_) => setState(() => _person = p),
              child: _personTag(p),
            ),
        ],
      ),
    ];
    final pin = PxBox(
      key: const ValueKey('db-pin'),
      fill: PixelPalette.ink,
      edge: AppColors.accentGreen,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Text(
        (_person?.name ?? def.name).toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppType.label(color: AppColors.accentGreen),
      ),
    );
    return _Wide(side: preview, main: list, sideWidth: 380, pin: pin);
  }
}

// ---------------------------------------------------------------- objectives

class _ObjectivesSection extends StatelessWidget {
  const _ObjectivesSection();

  @override
  Widget build(BuildContext context) {
    final defaults = [for (final c in defaultObjectives) c.label.toLowerCase()];
    return ListView(
      key: const ValueKey('db-scroll'),
      children: [
        Text(
          tr(
            'Objectives are what you train: Fundamentals, Pressure, Control '
            'and Counter. Each keeps asking one question and looks at the '
            'board through a few lenses that change with the stage of the '
            'game: Pressure attacks and takes the initiative in the '
            'middlegame, and pushes a passer in the endgame. A game trains '
            'your coach\'s objectives, or a set that fits your level without '
            'one ({objectives} at club level). Each lens follows a branch, '
            'picked by your quick check, a one-click read that comes back '
            'every few moves, or by the board when you skip it. Each branch '
            'arms a few live tasks from the position. They tick themselves '
            'off, hand over to the next one, and re-arm if the board undoes '
            'them. After a read the board says, neutrally, how it reads the '
            'position. Tasks are training goals, never engine moves.',
            {
              'objectives': defaults.length == 2
                  ? tr('{first} and {second}', {
                      'first': defaults[0],
                      'second': defaults[1],
                    })
                  : defaults.join(', '),
            },
          ),
          style: _dimOf(context),
        ),
        const SizedBox(height: 12),
        for (final c in Objective.values) ...[
          _ObjectiveDoc(objective: c),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _ObjectiveDoc extends StatelessWidget {
  const _ObjectiveDoc({required this.objective});
  final Objective objective;

  @override
  Widget build(BuildContext context) {
    final accent = objectiveAccent(objective);
    final coaches = [
      for (final c in CoachId.values)
        if (c.objectives.contains(objective)) c.shownName,
    ];
    return PxBox(
      key: ValueKey('db-objective-${objective.name}'),
      fill: PixelPalette.ink,
      edge: accent,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PxSprite(objectiveSprite(objective), size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                objectiveChip(objective),
                const SizedBox(height: 4),
                Text(
                  objective.label,
                  style: AppType.bodyPrimary(
                    size: AppType.questTitle,
                    color: AppColors.textPrimary,
                    height: 1.1,
                  ),
                ),
                Text(
                  objective.credited,
                  style: AppType.bodyPrimary(size: AppType.body),
                ),
                Text(objective.blurb, style: _bodyOf(context)),
                const SizedBox(height: 6),
                Text(objective.theory, style: _dimOf(context)),
                const SizedBox(height: 4),
                for (final p in GamePhase.values)
                  _field(
                    context,
                    accent,
                    p.label.toUpperCase(),
                    objective.lenses(p).map((u) => u.lens.label).join(' · '),
                  ),
                _field(
                  context,
                  accent,
                  tr('COACHES'),
                  coaches.isEmpty ? tr('None yet') : coaches.join(', '),
                ),
                const SizedBox(height: 8),
                for (final l in objective.allLenses)
                  _LensDoc(objective: objective, lens: l, accent: accent),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Widget _field(BuildContext context, Color accent, String label, String text) =>
    Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label  ',
              style: AppType.label(color: accent),
            ),
            TextSpan(text: text, style: _dimOf(context)),
          ],
        ),
      ),
    );

/// One lens of an objective: its own quick check, then its branches.
class _LensDoc extends StatelessWidget {
  const _LensDoc({
    required this.objective,
    required this.lens,
    required this.accent,
  });

  final Objective objective;
  final Lens lens;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final def = lens.def;
    final pins = {
      for (final p in GamePhase.values)
        for (final u in objective.lenses(p))
          if (u.lens == lens && u.pin != null) u.pin!,
    };
    final branches = pins.isEmpty
        ? def.branches
        : [
            for (final b in def.branches)
              if (pins.contains(b.id)) b,
          ];
    return Padding(
      key: ValueKey('db-lens-${objective.name}-${lens.name}'),
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('LENS · {lens}', {'lens': lens.label.toUpperCase()}),
            style: AppType.label(color: accent),
          ),
          Text(lens.blurb, style: _bodyOf(context)),
          if (pins.isEmpty) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  '${tr('QUICK CHECK')}  ',
                  style: AppType.label(color: accent),
                ),
                Flexible(
                  child: Text(
                    def.check.question,
                    style: AppType.bodyPrimary(size: AppType.body),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            TagRow([
              for (final o in def.check.options)
                TagChip(o.label, color: accent),
            ]),
            _field(context, accent, tr('ASKED'), def.check.asks),
            _field(context, accent, tr('BOARD READS'), def.check.boardReads),
          ],
          _field(context, accent, tr('WAKES'), def.wakes),
          const SizedBox(height: 8),
          for (final b in branches)
            _BranchDoc(
              key: ValueKey('db-branch-${objective.name}-${lens.name}-${b.id}'),
              lens: lens,
              branch: b,
              accent: accent,
            ),
        ],
      ),
    );
  }
}

/// One branch: the idea, then each task with why, when it arms, and when it
/// completes.
class _BranchDoc extends StatelessWidget {
  const _BranchDoc({
    super.key,
    required this.lens,
    required this.branch,
    required this.accent,
  });

  final Lens lens;
  final BranchDef branch;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: accent, width: Px.borderThick),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('BRANCH · {branch}', {'branch': branch.title.toUpperCase()}),
            style: AppType.label(color: accent),
          ),
          const SizedBox(height: 2),
          Text(branch.theory, style: _bodyOf(context)),
          for (final t in branch.tasks)
            Padding(
              key: ValueKey('db-task-${lens.name}-${branch.id}-${t.name}'),
              padding: const EdgeInsets.only(top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      TagChip(
                        t.kind == TaskKind.watch ? tr('Watch') : tr('Goal'),
                        color: t.kind == TaskKind.watch
                            ? AppColors.textSecondary
                            : accent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(t.title, style: _bodyOf(context))),
                    ],
                  ),
                  Text(t.why, style: _dimOf(context)),
                  Text(
                    t.kind == TaskKind.watch
                        ? tr('ARMS {arms}  ·  ALERTS {done}', {
                            'arms': t.arms,
                            'done': t.done,
                          })
                        : tr('ARMS {arms}  ·  DONE {done}', {
                            'arms': t.arms,
                            'done': t.done,
                          }),
                    style: _dimOf(context),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
// ------------------------------------------------------------------ grades

String _gradeRule(MoveGrade g) => switch (g) {
  MoveGrade.brilliant => tr(
    'A sacrifice that wins the material back (or more) by force.',
  ),
  MoveGrade.great => tr('The only move that wins, a strong fork, or mate.'),
  MoveGrade.interesting => tr(
    'A bold sacrifice near the king that does not win back right away.',
  ),
  MoveGrade.dubious => tr(
    'Breaks a principle: an early queen sortie or a king walk.',
  ),
  MoveGrade.mistake => tr(
    'Loses about two points of material when better existed.',
  ),
  MoveGrade.blunder => tr('Loses three or more points, or allows mate in one.'),
  MoveGrade.book => tr('A known opening move from the book.'),
};

String _tacticRule(TacticKind k) => switch (k) {
  TacticKind.fork => tr('One piece attacks two valuable targets at once.'),
  TacticKind.pin => tr(
    'A piece cannot move without exposing something bigger behind it.',
  ),
  TacticKind.skewer => tr(
    'A big piece is attacked and must move, exposing the one behind.',
  ),
  TacticKind.discovered => tr(
    'Moving one piece unmasks an attack from another behind it.',
  ),
  TacticKind.doubleCheck => tr(
    'Two pieces give check at once. Only a king move escapes.',
  ),
  TacticKind.checkmate => tr('The king is in check and has no way out.'),
};

/// Position, squares in danger, and the lines of force (tactic color first,
/// then what sits behind).
typedef _Demo = ({
  String fen,
  Set<String> hit,
  List<String> lines,
  List<String> behind,
});

const _tacticDemo = <TacticKind, _Demo>{
  TacticKind.fork: (
    fen: 'r3k3/2N5/8/8/8/8/8/4K3 b - - 0 1',
    hit: {'a8', 'e8'},
    lines: ['c7a8', 'c7e8'],
    behind: [],
  ),
  TacticKind.pin: (
    fen: 'r3k3/8/2n5/1B6/8/8/8/4K3 w - - 0 1',
    hit: {'c6', 'e8'},
    lines: ['b5c6'],
    behind: ['c6e8'],
  ),
  TacticKind.skewer: (
    fen: '4q3/8/8/4k3/8/8/8/4R1K1 b - - 0 1',
    hit: {'e5', 'e8'},
    lines: ['e1e5'],
    behind: ['e5e8'],
  ),
  TacticKind.discovered: (
    fen: 'k6r/8/8/8/3N4/8/1B6/K7 w - - 0 1',
    hit: {'h8'},
    lines: ['b2h8'],
    behind: ['d4c6'],
  ),
  TacticKind.doubleCheck: (
    fen: '4k3/8/3N4/8/8/8/8/4R1K1 b - - 0 1',
    hit: {'e8'},
    lines: ['d6e8', 'e1e8'],
    behind: [],
  ),
  TacticKind.checkmate: (
    fen: '3R2k1/5ppp/8/8/8/8/8/6K1 b - - 0 1',
    hit: {'g8', 'f7', 'g7', 'h7'},
    lines: ['d8g8'],
    behind: [],
  ),
};

/// Mistakes drawn on the board: the bad move, and what it ignored.
const _errorDemos =
    <({MoveGrade grade, String fen, String bad, List<String> answer})>[
      (
        grade: MoveGrade.blunder,
        fen:
            'r1bqkbnr/pppp1ppp/2n5/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 3 3',
        bad: 'g8f6',
        answer: ['h5f7', 'c4f7'],
      ),
      (
        grade: MoveGrade.dubious,
        fen: 'rnbqkbnr/pppp1ppp/8/4p2Q/4P3/8/PPPP1PPP/RNB1KBNR b KQkq - 1 2',
        bad: 'd1h5',
        answer: ['g8f6', 'b8c6'],
      ),
    ];

/// The caption under each of [_errorDemos], in the reader's piece letters.
String _errorNote(MoveGrade g) => Notation.line(switch (g) {
  MoveGrade.blunder => tr(
    'Nf6?? develops, but ignores two pieces aimed at f7. Qxf7 is mate.',
  ),
  MoveGrade.dubious => tr(
    'Qh5 comes out early. Black develops with tempo, hitting the queen.',
  ),
  _ => '',
});

String _gradeRange(PositionGrade g) => switch (g) {
  PositionGrade.sPlus => tr('accuracy 97+'),
  PositionGrade.s => '92–97',
  PositionGrade.aPlus => '86–92',
  PositionGrade.a => '80–86',
  PositionGrade.b => tr('70–80 (every game starts here)'),
  PositionGrade.c => '60–70',
  PositionGrade.d => '50–60',
  PositionGrade.dMinus => '40–50',
  PositionGrade.f => tr('under 40'),
};

String _accuracyLabel(PositionGrade g) => switch (g) {
  PositionGrade.sPlus => tr('Flawless'),
  PositionGrade.s => tr('Sharp'),
  PositionGrade.aPlus => tr('Strong'),
  PositionGrade.a => tr('Solid'),
  PositionGrade.b => tr('Steady'),
  PositionGrade.c => tr('Shaky'),
  PositionGrade.d => tr('Loose'),
  PositionGrade.dMinus => tr('Rough'),
  PositionGrade.f => tr('Collapsing'),
};

class _GradesSection extends StatelessWidget {
  const _GradesSection();

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        PxHeader(tr('Move grades'), accent: AppColors.accent),
        const SizedBox(height: 8),
        for (final g in MoveGrade.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                GradeCoin(g, size: 24),
                const SizedBox(width: 10),
                SizedBox(
                  width: 120,
                  child: Text(
                    g.label,
                    style: AppType.bodyPrimary(
                      size: AppType.minBody,
                      color: gradeColor(g),
                    ),
                  ),
                ),
                Expanded(child: Text(_gradeRule(g), style: _dimOf(context))),
              ],
            ),
          ),
        const SizedBox(height: 16),
        PxHeader(tr('Tactics'), accent: AppColors.accentHot),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final k in TacticKind.values)
              SizedBox(
                key: ValueKey('db-tactic-${k.name}'),
                width: 200,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MiniBoard(
                      fen: _tacticDemo[k]!.fen,
                      highlights: _tacticDemo[k]!.hit,
                      arrows: [
                        ...arrowsFromUci(_tacticDemo[k]!.lines, tacticColor(k)),
                        ...arrowsFromUci(
                          _tacticDemo[k]!.behind,
                          ArrowTone.threat.withValues(alpha: 0.55),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${k.label}!',
                      style: AppType.display(size: 12, color: tacticColor(k)),
                    ),
                    const SizedBox(height: 2),
                    Text(_tacticRule(k), style: _dimOf(context)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        PxHeader(tr('Reading a mistake'), accent: AppColors.danger),
        const SizedBox(height: 6),
        Text(
          tr(
            'Red is the move that went wrong. Orange is what it ignored, or '
            'how the other side answers.',
          ),
          style: _dimOf(context),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final e in _errorDemos)
              SizedBox(
                width: 216,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MiniBoard(
                      key: ValueKey('db-error-${e.grade.name}'),
                      fen: e.fen,
                      highlights: {e.bad.substring(2, 4)},
                      arrows: [
                        ...arrowsFromUci([e.bad], gradeColor(e.grade)),
                        ...arrowsFromUci(e.answer, AppColors.accentHot),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        GradeCoin(e.grade, size: 16),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            e.grade.label.toUpperCase(),
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.clip,
                            style: AppType.display(
                              size: 12,
                              color: gradeColor(e.grade),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(_errorNote(e.grade), style: _dimOf(context)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        PxHeader(tr('Accuracy letter'), accent: AppColors.accentBlue),
        const SizedBox(height: 6),
        Text(
          tr(
            'The letter next to the material bar is your running accuracy. '
            'Each move is scored by the winning chances it gave up compared '
            'with the best move — a pawn matters more in a level game than '
            'in one already won. It blends your recent form, which bounces '
            'back within a few good moves, with the whole game, which '
            'remembers a real blunder. Book moves and forced moves are not '
            'scored, nor are moves once the game is already lost, and a lost '
            'game ends at C or below. Giving chances away move after move, '
            'the way random moves do, is an F.',
          ),
          style: _dimOf(context),
        ),
        const SizedBox(height: 8),
        for (final g in PositionGrade.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                Container(
                  width: 32,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  color: gradeLetterColor(g),
                  child: Text(
                    g.letter,
                    style: AppType.display(size: 12, color: PixelPalette.ink),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 130,
                  child: Text(_accuracyLabel(g), style: _bodyOf(context)),
                ),
                Expanded(child: Text(_gradeRange(g), style: _dimOf(context))),
              ],
            ),
          ),
      ],
    );
  }
}

// ----------------------------------------------------------------- coaches

class _CoachesSection extends StatelessWidget {
  const _CoachesSection();

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        Text(
          tr(
            'Pick an objective in the lobby, then a coach who trains it. Some '
            'coaches train one objective, some a pair that makes a style of '
            'play, and one trains all three of Pressure, Control and Counter. '
            'Their objectives are yours for the game. They chat a dozen times '
            'a game at most, and you can hide them any time.',
          ),
          style: _dimOf(context),
        ),
        const SizedBox(height: 12),
        for (final c in CoachId.values) ...[
          PxBox(
            fill: PixelPalette.ink,
            edge: c.accent,
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CoachPortrait(coach: c, size: 96),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.shownName.toUpperCase(),
                        style: AppType.label(color: c.accent),
                      ),
                      Text(c.role, style: _dimOf(context)),
                      const SizedBox(height: 4),
                      _ObjectiveTags(c.objectives),
                      const SizedBox(height: 4),
                      Text(c.blurb, style: _bodyOf(context)),
                      const SizedBox(height: 4),
                      Text(c.style, style: _bodyOf(context)),
                      const SizedBox(height: 4),
                      Text(
                        tr('ASKS  {objectives}', {
                          'objectives': c.objectives
                              .map((t) => t.credited)
                              .join(' · '),
                        }),
                        key: ValueKey('db-coach-checks-${c.name}'),
                        style: _dimOf(context),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '“${c.lines(CoachCue.start).first}”',
                        style: _dimOf(context)
                            .copyWith(fontStyle: FontStyle.italic),
                      ),
                      const SizedBox(height: 6),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------ famous games

class _FamousSection extends StatefulWidget {
  const _FamousSection();

  @override
  State<_FamousSection> createState() => _FamousSectionState();
}

class _FamousSectionState extends State<_FamousSection> {
  FamousEra? _era;
  late final Future<void> _ready = warmFamousGames();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _ready,
      builder: (context, snap) =>
          snap.connectionState == ConnectionState.done || famousGamesReady
          ? _list(context)
          : PxLoader(label: tr('Loading famous games')),
    );
  }

  Widget _list(BuildContext context) {
    return ListView(
      key: const ValueKey('db-scroll'),
      children: [
        Text(
          tr(
            'Games every player ends up seeing, from 1750 to the latest world '
            'championship. Open one in Playback and watch it with any coach.',
          ),
          style: _dimOf(context),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PxChip(
              key: const ValueKey('era-all'),
              label: tr('All {count}', {'count': famousGames.length}),
              selected: _era == null,
              accent: AppColors.accentHot,
              onPressed: () => setState(() => _era = null),
            ),
            for (final e in FamousEra.values)
              PxChip(
                key: ValueKey('era-${e.name}'),
                label: '${e.label} · ${e.span}',
                selected: _era == e,
                accent: AppColors.accentHot,
                onPressed: () => setState(() => _era = e),
              ),
          ],
        ),
        const SizedBox(height: 12),
        for (final f in famousGames.where(
          (f) => _era == null || f.era == _era,
        )) ...[
          PxBox(
            key: ValueKey('famous-card-${f.id}'),
            fill: PixelPalette.ink,
            edge: AppColors.accentHot,
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 120,
                  child: MiniBoard(
                    fen: f.finalFen,
                    lastMove: f.record.uci.last,
                    flipped: f.result == '0-1',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        f.title.toUpperCase(),
                        style: AppType.label(color: AppColors.accentHot),
                      ),
                      Text(
                        tr('{white} vs {black} · {event} {year} · {result}', {
                          'white': f.white,
                          'black': f.black,
                          'event': f.event,
                          'year': f.year,
                          'result': f.result,
                        }),
                        style: _dimOf(context),
                      ),
                      const SizedBox(height: 4),
                      Text(f.summary, style: _bodyOf(context)),
                      const SizedBox(height: 4),
                      Text(
                        f.why,
                        style: _dimOf(context)
                            .copyWith(fontStyle: FontStyle.italic),
                      ),
                      const SizedBox(height: 8),
                      PxButton(
                        key: ValueKey('famous-open-${f.id}'),
                        title: tr('Open in playback'),
                        dense: true,
                        expand: false,
                        accent: PixelPalette.cyan,
                        trailing: const PxIcon(
                          PxIcons.play,
                          size: 12,
                          color: AppColors.textPrimary,
                        ),
                        onPressed: () => context.go('/replay?famous=${f.id}'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

// -------------------------------------------------------------------- tips

/// Tips in themed groups: (id, title, sprite, accent, tips). The id is
/// the English title.
List<(String, String, String, Color, List<String>)> _tipGroups() => [
  (
    'Before every move',
    tr('Before every move'),
    'obj_warning',
    PixelPalette.red,
    [
      tr('Checks, captures, threats: for both sides, every move.'),
      tr('Count your loose pieces. A piece with no defender is a target.'),
      tr(
        'Ask what their last move changed: what it hits, what it stopped '
        'guarding.',
      ),
    ],
  ),
  (
    'Objectives & quick checks',
    tr('Objectives & quick checks'),
    'obj_route',
    PixelPalette.green,
    [
      tr(
        'A quick check is one click. Skip it and the objective follows the '
        'board\'s own read until you answer.',
      ),
      tr(
        'Tasks tick themselves off from the board and re-arm if the position '
        'undoes them. You never mark them.',
      ),
      tr(
        'Tap the little replay arrow on an objective card to read the '
        'position again.',
      ),
    ],
  ),
  (
    'Plans that work',
    tr('Plans that work'),
    'obj_sword',
    AppColors.accentHot,
    [
      tr(
        'Open position: bishops and open files. Closed: knights, outposts and '
        'pawn breaks.',
      ),
      tr(
        'Defending is prophylaxis (Nimzowitsch): ask what they want '
        '(Dvoretsky), then cover that square.',
      ),
      tr(
        'Five moves into a plan with a piece still stuck? Fix that piece '
        'first (Aagaard: which piece is worst?).',
      ),
    ],
  ),
  (
    'Pieces & pawns',
    tr('Pieces & pawns'),
    'obj_pawns',
    AppColors.accent,
    [
      tr(
        'A bishop stuck behind its own pawns is a bad bishop. Trade it or free '
        'it.',
      ),
      tr(
        'A bishop that bites on granite stares at a pawn their pawns protect. '
        'Give it another diagonal or break the chain.',
      ),
      tr(
        'Pawns on a bishop\'s color only make it bad if it has no working '
        'diagonal. A long diagonal that runs through their camp is power.',
      ),
      tr('A knight on the rim is dim. Bring it toward the center.'),
      tr(
        'Rooks belong on open files and the 7th rank (Nimzowitsch), or '
        'behind passed pawns (Tarrasch).',
      ),
    ],
  ),
  (
    'Converting',
    tr('Converting'),
    'relic_scales',
    AppColors.accentBlue,
    [
      tr('Ahead? Kill counterplay first, then trade pieces, not pawns.'),
      tr(
        'Behind? Keep pieces on, make threats, look for opposite-colored '
        'bishops.',
      ),
    ],
  ),
  (
    'Using the app',
    tr('Using the app'),
    'mark_book',
    PixelPalette.mist,
    [
      tr('Hover any glowing keyword to see it on the board.'),
      tr(
        'Hover a book move to preview the plan it leads to; star it to pin it '
        'to the top.',
      ),
      tr(
        'The letter grade is a quick read, not an engine. Trust your eyes '
        'first.',
      ),
      tr(
        'In Playback, your saved games replay with their move grades, '
        'tactics and coach lines, and every step plays its move sound.',
      ),
      tr(
        'M toggles music, V toggles sound. Grades, the letter and quick checks can be '
        'turned off in Settings.',
      ),
    ],
  ),
];

/// Tips as themed cards, two columns when there is room.
class _TipsSection extends StatelessWidget {
  const _TipsSection();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 12.0;
        final cols = c.maxWidth >= 900 ? 2 : 1;
        final width = (c.maxWidth - gap * (cols - 1)) / cols;
        return SingleChildScrollView(
          key: const ValueKey('db-scroll'),
          child: Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final (id, title, sprite, accent, tips) in _tipGroups())
                SizedBox(
                  width: width,
                  child: _TipCard(
                    id: id,
                    title: title,
                    sprite: sprite,
                    accent: accent,
                    tips: tips,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _TipCard extends StatelessWidget {
  const _TipCard({
    required this.id,
    required this.title,
    required this.sprite,
    required this.accent,
    required this.tips,
  });

  final String id;
  final String title;
  final String sprite;
  final Color accent;
  final List<String> tips;

  @override
  Widget build(BuildContext context) => PxBox(
    key: ValueKey('db-tips-$id'),
    fill: PixelPalette.ink,
    edge: accent,
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            PxSprite(sprite, size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title.toUpperCase(),
                style: AppType.label(color: accent),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final t in tips)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6, right: 10),
                  child: Container(width: 6, height: 6, color: accent),
                ),
                Expanded(
                  child: Text(
                    t,
                    style: AppType.bodyPrimary(
                      size: AppType.minBody,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
