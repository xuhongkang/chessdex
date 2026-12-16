import 'package:material_ui/material_ui.dart';

import 'package:flutter_animate/flutter_animate.dart';

import 'package:chessdex/game/game_session.dart';
import 'package:chessdex/tactics/accuracy.dart';
import 'package:chessdex/tactics/position_grade.dart';
import 'package:chessdex/ui/settings/app_settings.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/feedback/feedback_intent.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_motion.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/i18n/i18n.dart';

/// Point advantage as a row of pips — kept separate from objectives.
class MaterialStrip extends StatelessWidget {
  const MaterialStrip({super.key, required this.session});

  final GameSession session;

  static const int _maxPips = 9;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([session, AppSettings.instance]),
      builder: (context, _) {
        final snap = session.objectives.materialSnapshot(
          session.chess,
          session.orientationWhite,
        );
        final delta = snap.deltaForPlayer;
        final color = delta > 0
            ? AppColors.accentGreen
            : (delta < 0 ? AppColors.accentHot : AppColors.textSecondary);
        return PxBox(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Builder(
            builder: (context) {
              return Row(
                children: [
                  Flexible(
                    child: Text(
                      tr('MATERIAL'),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.fade,
                      style: AppType.label(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, c) {
                        final fit = (c.maxWidth / 10).floor().clamp(
                          0,
                          _maxPips,
                        );
                        final pips = delta.abs().clamp(0, fit);
                        return Row(
                          children: [
                            for (var i = 0; i < fit; i++)
                              Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.only(right: 2),
                                color: i < pips
                                    ? color
                                    : AppColors.surfaceElevated,
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: Px.unit * 2),
                  Text(
                    delta == 0 ? '=' : (delta > 0 ? '+$delta' : '$delta'),
                    style: AppType.display(size: 16, color: color, height: 1),
                  ),
                  const SizedBox(width: Px.unit * 2),
                  if (AppSettings.instance.positionGrade)
                    _GradeBadge(
                      tracker: session.accuracy.tracker,
                      points: tr('W{white} B{black}', {
                        'white': snap.whitePoints,
                        'black': snap.blackPoints,
                      }),
                    )
                  else
                    Text(
                      tr('W{white} B{black}', {
                        'white': snap.whitePoints,
                        'black': snap.blackPoints,
                      }),
                      style: AppType.label(),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

Color gradeLetterColor(PositionGrade g) => switch (g) {
  PositionGrade.sPlus => PixelPalette.cyan,
  PositionGrade.s => PixelPalette.coin,
  PositionGrade.aPlus => PixelPalette.green,
  PositionGrade.a => PixelPalette.lime,
  PositionGrade.b => PixelPalette.sky,
  PositionGrade.c => PixelPalette.mist,
  PositionGrade.d => PixelPalette.slate,
  PositionGrade.dMinus => PixelPalette.orange,
  PositionGrade.f => AppColors.danger,
};

/// The player's running accuracy letter. When it moves the badge reacts
/// with the change: a small pop for one step, a shimmer and bigger jump for
/// two, a burst for three or more; drops shake, harder the further they go.
class _GradeBadge extends StatefulWidget {
  const _GradeBadge({required this.tracker, required this.points});

  /// Null until a move has been scored.
  final AccuracyTracker? tracker;
  final String points;

  @override
  State<_GradeBadge> createState() => _GradeBadgeState();
}

class _GradeBadgeState extends State<_GradeBadge> {
  /// Letter steps of the latest change: positive up, negative down.
  int _change = 0;
  int _changes = 0;

  PositionGrade? _gradeOf(_GradeBadge w) =>
      w.tracker == null ? null : PositionGrade.fromAccuracy(w.tracker!.score);

  @override
  void didUpdateWidget(_GradeBadge old) {
    super.didUpdateWidget(old);
    final before = _gradeOf(old);
    final now = _gradeOf(widget);
    if (before == null || now == null || before == now) return;
    final steps = before.index - now.index;
    _change = steps;
    _changes++;
    final size = steps.abs().clamp(1, 3);
    FeedbackSystem.instance.emit(switch ((steps > 0, size)) {
      (true, 1) => FeedbackIntent.accuracyUp1,
      (true, 2) => FeedbackIntent.accuracyUp2,
      (true, _) => FeedbackIntent.accuracyUp3,
      (false, 1) => FeedbackIntent.accuracyDown1,
      (false, 2) => FeedbackIntent.accuracyDown2,
      (false, _) => FeedbackIntent.accuracyDown3,
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tracker;
    final grade = PositionGrade.fromAccuracy(t?.score ?? AccuracyTracker.start);
    final color = gradeLetterColor(grade);
    final about = t == null
        ? tr('Accuracy starts at B and moves once you leave the book')
        : tr('Accuracy {score}: recent {recent}, game {game}', {
            'score': t.score.round(),
            'recent': t.form.round(),
            'game': t.game.round(),
          });

    Widget letter = Container(
      constraints: const BoxConstraints(minWidth: 30),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      color: color,
      alignment: Alignment.center,
      child: Text(
        grade.letter,
        style: AppType.display(size: 16, color: PixelPalette.ink, height: 1),
      ),
    );
    final key = ValueKey('grade-change-$_changes');
    final size = _change.abs().clamp(0, 3);
    if (_change > 0) {
      var a = letter
          .animate(key: key)
          .scaleXY(
            begin: 1 + 0.2 * size,
            end: 1,
            duration: AppMotion.slow * (1 + size * 0.5),
            curve: Curves.easeOutBack,
          );
      if (size >= 2) {
        a = a.shimmer(color: PixelPalette.white, duration: (300 * size).ms);
      }
      letter = a;
    } else if (_change < 0) {
      var a = letter
          .animate(key: key)
          .shakeX(
            hz: 6 + 2.0 * size,
            amount: 1.5 * size,
            duration: (220 + 120 * size).ms,
          )
          .tint(
            color: AppColors.danger,
            end: 0,
            begin: 0.25 * size,
            duration: (300 + 150 * size).ms,
          );
      if (size >= 3) {
        a = a.moveY(
          begin: -6,
          end: 0,
          duration: 320.ms,
          curve: Curves.bounceOut,
        );
      }
      letter = a;
    }

    return Tooltip(
      message: '$about\n${tr('Material {points}', {'points': widget.points})}',
      child: Stack(
        key: const ValueKey('position-grade'),
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (_change > 0 && size >= 3)
            _Burst(key: ValueKey('grade-burst-$_changes'), color: color),
          letter,
          if (_change != 0)
            Positioned(
              key: ValueKey('grade-arrows-$_changes'),
              top: _change > 0 ? -12 : null,
              bottom: _change < 0 ? -12 : null,
              child: IgnorePointer(
                child:
                    Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < size; i++)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 1,
                                ),
                                child: RotatedBox(
                                  quarterTurns: _change > 0 ? 0 : 2,
                                  child: CustomPaint(
                                    size: const Size(8, 6),
                                    painter: _TrianglePainter(
                                      _change > 0
                                          ? AppColors.accentGreen
                                          : AppColors.danger,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        )
                        .animate()
                        .moveY(
                          begin: 0,
                          end: _change > 0 ? -8 : 8,
                          duration: (500 + 150 * size).ms,
                        )
                        .fadeOut(
                          delay: (250 + 100 * size).ms,
                          duration: 300.ms,
                        ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A square ring that grows and fades behind a big jump.
class _Burst extends StatelessWidget {
  const _Burst({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) =>
      IgnorePointer(
            child: Container(
              width: 30,
              height: 22,
              decoration: BoxDecoration(
                border: Border.all(color: color, width: Px.border),
              ),
            ),
          )
          .animate()
          .scaleXY(begin: 1, end: 2.4, duration: 520.ms, curve: Curves.easeOut)
          .fadeOut(duration: 520.ms);
}

/// Stepped pixel triangle pointing up.
class _TrianglePainter extends CustomPainter {
  _TrianglePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..isAntiAlias = false;
    final w = size.width;
    final h = size.height;
    for (var row = 0; row < h; row += 2) {
      final inset = (h - row - 2) / h * w / 2;
      canvas.drawRect(
        Rect.fromLTWH(inset, row.toDouble(), w - inset * 2, 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrianglePainter old) => old.color != color;
}
