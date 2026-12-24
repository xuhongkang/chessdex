import 'package:material_ui/material_ui.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/history/game_record.dart';
import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/i18n/notation.dart';
import 'package:chessdex/scouting/game_importer.dart';
import 'package:chessdex/scouting/ghost.dart';
import 'package:chessdex/scouting/opening_tree.dart';
import 'package:chessdex/scouting/scout_service.dart';
import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_controls.dart';
import 'package:chessdex/ui/arcade/px_dialog.dart';
import 'package:chessdex/ui/arcade/px_loader.dart';
import 'package:chessdex/ui/arcade/px_panel.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';

/// Imports a player's public games and shows what they play. Returns their
/// ghost when you choose to spar with it. [site] and [name] start the
/// import straight away.
Future<Ghost?> showScoutDialog(
  BuildContext context, {
  ChessPlatform? site,
  String? name,
}) => showPxDialog<Ghost>(
  context: context,
  builder: (context) => _ScoutDialog(site: site, name: name),
);

class _ScoutDialog extends StatefulWidget {
  const _ScoutDialog({this.site, this.name});

  final ChessPlatform? site;
  final String? name;

  @override
  State<_ScoutDialog> createState() => _ScoutDialogState();
}

class _ScoutDialogState extends State<_ScoutDialog> {
  late ChessPlatform _site = widget.site ?? ChessPlatform.lichess;
  late final _name = TextEditingController(text: widget.name ?? '');
  bool _loading = false;
  String? _error;
  ScoutReport? _report;
  List<({ChessPlatform site, String name, int games, int? rating})> _played =
      const [];

  ScoutService get _scout => ScoutService.instance;

  @override
  void initState() {
    super.initState();
    _scout
        .playedAgainst()
        .then((p) {
          if (mounted) setState(() => _played = p.take(12).toList());
        })
        .catchError((Object e) => debugPrint('Played-against list: $e'));
    if (widget.name != null) _import();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    final name = _name.text.trim();
    if (name.isEmpty || _loading) return;
    setState(() {
      _loading = true;
      _error = null;
      _report = null;
    });
    try {
      await _scout.sync(_site, name);
      final report = await _scout.report(_site, name);
      if (!mounted) return;
      setState(() {
        _report = report;
        if (report.games == 0) {
          _error = tr('No public games found for {name}.', {'name': name});
        }
      });
    } on ImportException catch (e) {
      if (!mounted) return;
      setState(
        () => _error = switch (e.failure) {
          ImportFailure.notFound => tr('No {site} player called {name}.', {
            'site': _site.displayName,
            'name': name,
          }),
          ImportFailure.rateLimited => tr(
            '{site} asked us to slow down. Try again in a minute.',
            {'site': _site.displayName},
          ),
          ImportFailure.network => tr(
            'Could not reach {site}. Check your connection.',
            {'site': _site.displayName},
          ),
        },
      );
    } catch (e) {
      debugPrint('Scouting $name failed: $e');
      if (mounted) {
        setState(() => _error = tr('Could not scout {name}.', {'name': name}));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final ghost = report == null ? null : Ghost.fromReport(report);
    return PxDialogFrame(
      title: tr('Scout a player'),
      accent: AppColors.accentBlue,
      maxWidth: 560,
      actions: [
        PxButton(
          title: tr('Close'),
          dense: true,
          expand: false,
          onPressed: () => Navigator.of(context).pop(),
        ),
        if (ghost != null)
          PxButton(
            key: const ValueKey('scout-spar'),
            title: tr('Spar with the ghost'),
            dense: true,
            expand: false,
            primary: true,
            accent: AppColors.accentBlue,
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(ghost),
          ),
      ],
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr(
                'Reads their public games (no login) and builds a practice '
                'ghost that opens like them, plays at their rating and '
                'thinks at their pace. You play White; the ghost plays '
                'their Black repertoire.',
              ),
              style: pxDialogBody(),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final s in [ChessPlatform.lichess, ChessPlatform.chesscom])
                  PxChip(
                    label: s.displayName,
                    selected: s == _site,
                    onPressed: () => setState(() => _site = s),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: PxTextField(
                    key: const ValueKey('scout-name'),
                    controller: _name,
                    label: tr('Username'),
                    enabled: !_loading,
                    autofocus: widget.name == null,
                    onSubmitted: (_) => _import(),
                  ),
                ),
                const SizedBox(width: 8),
                PxButton(
                  key: const ValueKey('scout-import'),
                  title: tr('Import'),
                  dense: true,
                  expand: false,
                  enabled: !_loading,
                  onPressed: _import,
                ),
              ],
            ),
            if (_played.isNotEmpty && report == null && !_loading) ...[
              const SizedBox(height: 12),
              Text(
                tr('People you have played'),
                style: AppType.label(color: AppColors.accentBlue),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in _played)
                    PxChip(
                      label: p.name,
                      caption: p.rating == null
                          ? p.site.displayName
                          : '${p.site.displayName} · ${p.rating}',
                      selected: false,
                      onPressed: () {
                        _name.text = p.name;
                        setState(() => _site = p.site);
                        _import();
                      },
                    ),
                ],
              ),
            ],
            if (_loading) ...[
              const SizedBox(height: 16),
              PxLoader(
                label: tr('Reading games from {site}', {
                  'site': _site.displayName,
                }),
                accent: AppColors.accentBlue,
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: AppType.bodyPrimary(
                  size: AppType.minBody,
                  color: AppColors.accentHot,
                ),
              ),
            ],
            if (report != null && report.games > 0) ...[
              const SizedBox(height: 12),
              ScoutReportView(report: report),
            ],
          ],
        ),
      ),
    );
  }
}

/// A scout report: rating, pace, results and openings by colour.
class ScoutReportView extends StatelessWidget {
  const ScoutReportView({super.key, required this.report});

  final ScoutReport report;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final dim = AppType.bodySecondary(size: AppType.minBody);
    final body = AppType.bodyPrimary(size: AppType.minBody);
    final facts = [
      trn(r.games, '{n} game', '{n} games'),
      if (r.rating != null) tr('Rated {rating}', {'rating': r.rating}),
      if (r.mainSpeed != null)
        tr('Mostly {speed}', {'speed': _speed(r.mainSpeed!)}),
      tr('Scores {percent}%', {'percent': (r.score * 100).round()}),
      if (r.secondsPerMove != null)
        tr('{seconds}s a move', {
          'seconds': r.secondsPerMove!.toStringAsFixed(1),
        }),
    ];
    return PxPanel(
      key: const ValueKey('scout-report'),
      title: '${r.name} · ${r.site.displayName}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(facts.join('  ·  '), style: body),
          const SizedBox(height: 10),
          _Openings(
            title: tr('As White'),
            first: _moves(r.asWhite.after(const []), const []),
            openings: r.whiteOpenings,
          ),
          const SizedBox(height: 10),
          _Openings(
            title: tr('As Black'),
            first: [
              for (final first in ['e2e4', 'd2d4'])
                if (r.repliesTo(first).isNotEmpty)
                  '${_san(const [], first)}: '
                      '${_moves(r.repliesTo(first), [first]).join(', ')}',
            ],
            openings: r.blackOpenings,
          ),
          const SizedBox(height: 6),
          Text(
            tr(
              'From their last {n} public games. Opening names come from '
              'the site.',
              {'n': r.games},
            ),
            style: dim,
          ),
        ],
      ),
    );
  }

  /// The top few moves, as "e4 62%".
  static List<String> _moves(List<TreeMove> moves, List<String> before) {
    final total = moves.fold<int>(0, (a, m) => a + m.games);
    return [
      for (final m in moves.take(3))
        '${_san(before, m.uci)} ${(100 * m.games / total).round()}%',
    ];
  }

  static String _san(List<String> before, String uci) {
    final san = sanFromUci([...before, uci])?.last ?? uci;
    return Notation.san(san);
  }
}

class _Openings extends StatelessWidget {
  const _Openings({
    required this.title,
    required this.first,
    required this.openings,
  });

  final String title;
  final List<String> first;
  final List<({String name, int games, double score})> openings;

  @override
  Widget build(BuildContext context) {
    final dim = AppType.bodySecondary(size: AppType.minBody);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.toUpperCase(),
          style: AppType.label(color: AppColors.accent),
        ),
        if (first.isNotEmpty)
          Text(
            first.join('   '),
            style: AppType.bodyPrimary(size: AppType.minBody),
          ),
        for (final o in openings.take(4))
          Text(
            tr('{opening}: {n} games, {percent}%', {
              'opening': o.name,
              'n': o.games,
              'percent': (o.score * 100).round(),
            }),
            style: dim,
          ),
      ],
    );
  }
}

/// A time control's name as the sites label it.
String _speed(String id) => switch (id) {
  'ultraBullet' => tr('ultrabullet'),
  'bullet' => tr('bullet'),
  'blitz' => tr('blitz'),
  'rapid' => tr('rapid'),
  'classical' => tr('classical'),
  'daily' || 'correspondence' => tr('daily'),
  _ => id,
};
