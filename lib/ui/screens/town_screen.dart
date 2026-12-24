import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/ui/arcade/px_keys.dart';
import 'package:chessdex/ui/arcade/px_loader.dart';
import 'package:chessdex/ui/arcade/px_pressable.dart';
import 'package:chessdex/ui/arcade/px_scaffold.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/main_menu.dart';
import 'package:chessdex/ui/widgets/settings_dialog.dart';

/// The town backdrop's size in art pixels.
const _w = 192.0;
const _h = 108.0;

/// A building on the map, in art pixels.
typedef _Place = ({MenuPlace place, String name, Rect at});

List<_Place> _places() => [
  (
    place: MenuPlace.practice,
    name: tr('Chess Club'),
    at: const Rect.fromLTRB(68, 4, 124, 50),
  ),
  (
    place: MenuPlace.puzzles,
    name: tr('Puzzle Corner'),
    at: const Rect.fromLTRB(12, 28, 52, 56),
  ),
  (
    place: MenuPlace.online,
    name: tr('Arena'),
    at: const Rect.fromLTRB(148, 66, 188, 98),
  ),
  (
    place: MenuPlace.playback,
    name: tr("Coach's Office"),
    at: const Rect.fromLTRB(60, 64, 94, 94),
  ),
  (
    place: MenuPlace.database,
    name: tr('Library'),
    at: const Rect.fromLTRB(138, 20, 182, 57),
  ),
];

/// Title screen as a small pixel town: each building opens what the
/// classic menu would. Turned on in Settings, off by default.
class TownScreen extends ConsumerStatefulWidget {
  const TownScreen({super.key});

  @override
  ConsumerState<TownScreen> createState() => _TownScreenState();
}

class _TownScreenState extends ConsumerState<TownScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _tick = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  MenuPlace _active = MenuPlace.practice;
  bool _busy = false;

  @override
  void dispose() {
    _tick.dispose();
    super.dispose();
  }

  Future<void> _open(MenuPlace place) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await openMenuPlace(context, ref, place);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final places = _places();
    final entry = menuEntries().firstWhere((e) => e.place == _active);
    final name = places.firstWhere((p) => p.place == _active).name;
    return PxScaffold(
      dex: DexSize.full,
      corner: const SettingsButton(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 900;
            final map = Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  final fit = math.min(c.maxWidth / _w, c.maxHeight / _h);
                  final scale = fit >= 2 ? fit.floorToDouble() : fit;
                  final labels = scale >= 3.5;
                  return Center(
                    child: SizedBox(
                      key: const ValueKey('town-map'),
                      width: _w * scale,
                      height: _h * scale,
                      child: FocusTraversalGroup(
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned.fill(
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: _TownPainter(
                                    scale: scale,
                                    tick: _tick,
                                  ),
                                ),
                              ),
                            ),
                            for (final p in places)
                              _Hotspot(
                                key: ValueKey('town-${p.place.name}'),
                                place: p,
                                scale: scale,
                                accent: menuEntries()
                                    .firstWhere((e) => e.place == p.place)
                                    .accent,
                                label: labels || p.place == _active,
                                autofocus: p.place == MenuPlace.practice,
                                enabled: !_busy,
                                onActive: () =>
                                    setState(() => _active = p.place),
                                onPressed: () => _open(p.place),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            );
            final info = PxBox(
              key: const ValueKey('town-info'),
              fill: PixelPalette.ink,
              edge: entry.accent,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${name.toUpperCase()}  ·  ${entry.title}',
                          style: AppType.label(color: entry.accent),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          entry.subtitle,
                          style: AppType.bodySecondary(
                            size: AppType.readingSize(box.maxWidth),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_busy) const PxLoader(center: false),
                ],
              ),
            );
            final hints = PxKeyHints([
              tr('ARROWS / TAB WALK'),
              tr('ENTER GO IN'),
              tr('SETTINGS: CLASSIC MENU'),
            ]);
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  map,
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 280,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [info, const Spacer(), hints],
                    ),
                  ),
                ],
              );
            }
            return Column(
              children: [
                map,
                const SizedBox(height: 12),
                info,
                const SizedBox(height: 10),
                hints,
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Hotspot extends StatelessWidget {
  const _Hotspot({
    super.key,
    required this.place,
    required this.scale,
    required this.accent,
    required this.label,
    required this.autofocus,
    required this.enabled,
    required this.onActive,
    required this.onPressed,
  });

  final _Place place;
  final double scale;
  final Color accent;
  final bool label;
  final bool autofocus;
  final bool enabled;
  final VoidCallback onActive;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final r = place.at;
    return Positioned(
      left: r.left * scale,
      top: r.top * scale,
      width: r.width * scale,
      height: r.height * scale,
      child: MouseRegion(
        onEnter: (_) => onActive(),
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: (f) {
            if (f) onActive();
          },
          child: PxPressable(
            autofocus: autofocus,
            enabled: enabled,
            focusOnHover: true,
            tooltip: place.name,
            onPressed: onPressed,
            builder: (context, s) => Stack(
              clipBehavior: Clip.none,
              children: [
                if (s.active)
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: accent,
                          width: math.max(2, scale.floorToDouble()),
                        ),
                      ),
                    ),
                  ),
                if (label || s.active)
                  Positioned(
                    left: -40,
                    right: -40,
                    bottom: -(scale * 3 + 18),
                    child: Center(
                      child: PxBox(
                        fill: PixelPalette.ink,
                        edge: s.active ? accent : AppColors.border,
                        shadowDepth: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Text(
                          place.name.toUpperCase(),
                          maxLines: 1,
                          style: AppType.label(
                            color: s.active ? accent : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The town, drawn as whole art pixels with the app palette.
class _TownPainter extends CustomPainter {
  _TownPainter({required this.scale, required this.tick})
    : super(repaint: tick);

  final double scale;
  final Animation<double> tick;

  static const _grass = PixelPalette.green;
  static const _grassDark = Color(0xFF2C9455);
  static const _road = PixelPalette.mist;
  static const _roadDark = PixelPalette.slate;
  static const _wood = Color(0xFF7A4B3A);

  late Canvas _c;
  final _paint = Paint()..isAntiAlias = false;

  void _px(double x, double y, double w, double h, Color color) {
    _c.drawRect(
      Rect.fromLTWH(x * scale, y * scale, w * scale, h * scale),
      _paint..color = color,
    );
  }

  /// A roof that narrows toward its top row.
  void _roof(double x, double y, double w, double h, Color color, Color edge) {
    for (var i = 0.0; i < h; i++) {
      final inset = (h - i) * (w / 2) / h;
      _px(x + inset, y + i, w - inset * 2, 1, i == h - 1 ? edge : color);
    }
  }

  void _tree(double x, double y) {
    _px(x - 1, y + 3, 2, 4, _wood);
    _px(x - 4, y - 2, 8, 6, PixelPalette.teal);
    _px(x - 3, y - 4, 6, 2, PixelPalette.teal);
    _px(x - 2, y - 3, 3, 2, PixelPalette.lime);
    _px(x - 3, y - 1, 2, 1, PixelPalette.lime);
  }

  void _lamp(double x, double y, bool lit) {
    _px(x, y, 1, 7, PixelPalette.steel);
    _px(x - 1, y - 2, 3, 2, lit ? PixelPalette.coin : PixelPalette.mist);
  }

  void _window(double x, double y, bool lit) {
    _px(x, y, 5, 5, PixelPalette.steel);
    _px(x + 1, y + 1, 3, 3, lit ? PixelPalette.coin : PixelPalette.sky);
  }

  @override
  void paint(Canvas canvas, Size size) {
    _c = canvas;
    final t = tick.value;
    final blink = t < 0.5;

    // Sky, hills, ground.
    _px(0, 0, _w, 18, PixelPalette.navy);
    for (final (x, y) in [(10, 4), (34, 9), (58, 3), (132, 6), (176, 3)]) {
      _px(x.toDouble(), y.toDouble(), 1, 1, PixelPalette.white);
    }
    _px(161, 3, 4, 6, PixelPalette.coin);
    _px(160, 4, 6, 4, PixelPalette.coin);
    _px(163, 5, 1, 1, PixelPalette.mist);
    for (var x = 0.0; x < _w; x += 2) {
      final hill = 3 + 2 * math.sin(x / 13) + math.sin(x / 5);
      _px(x, 18 - hill, 2, hill + 4, PixelPalette.teal);
    }
    _px(0, 22, _w, _h - 22, _grass);
    for (var y = 24.0; y < _h; y += 5) {
      for (var x = (y * 7) % 11; x < _w; x += 11) {
        _px(x, y, 1, 1, _grassDark);
      }
    }

    // Pond.
    for (var i = 0.0; i < 9; i++) {
      final half = 18 * math.sqrt(1 - math.pow((i - 4) / 4.5, 2));
      _px(26 - half, 86 + i, half * 2, 1, PixelPalette.teal);
    }
    _px(14, 88, 24, 4, PixelPalette.blue);
    _px(blink ? 18 : 22, 89, 3, 1, PixelPalette.cyan);
    _px(blink ? 30 : 27, 90, 2, 1, PixelPalette.cyan);

    // Streets.
    _px(0, 57, _w, 6, _road);
    for (var x = 0.0; x < _w; x += 6) {
      _px(x, 59, 3, 1, _roadDark);
    }
    _px(92, 50, 8, 7, _road);
    _px(28, 56, 6, 1, _road);
    _px(74, 63, 6, 3, _road);
    _px(164, 63, 8, 5, _road);

    // Chess Club: the big hall in the middle.
    _px(96, 4, 1, 9, PixelPalette.steel);
    _px(97, 4, blink ? 6 : 5, 3, PixelPalette.coin);
    _roof(68, 12, 56, 12, PixelPalette.red, PixelPalette.plum);
    _px(72, 24, 48, 26, PixelPalette.white);
    _px(72, 48, 48, 2, PixelPalette.mist);
    for (final x in [76.0, 84.0, 106.0, 112.0]) {
      _window(x, 28, true);
    }
    for (final x in [76.0, 112.0]) {
      _window(x, 38, !blink || x == 76);
    }
    _px(86, 37, 20, 4, PixelPalette.ink);
    for (var i = 0.0; i < 8; i++) {
      _px(
        87 + i * 2,
        38 + (i.toInt().isEven ? 0 : 1),
        2,
        1,
        PixelPalette.white,
      );
    }
    _px(92, 42, 8, 8, PixelPalette.steel);
    _px(93, 43, 6, 7, _wood);

    // Puzzle Corner: a café with a striped awning.
    _roof(12, 28, 40, 8, PixelPalette.plum, PixelPalette.ink);
    _px(14, 36, 36, 20, PixelPalette.coin);
    for (var x = 12.0; x < 52; x += 4) {
      _px(x, 36, 2, 4, PixelPalette.red);
      _px(x + 2, 36, 2, 4, PixelPalette.white);
    }
    _px(17, 43, 14, 8, PixelPalette.steel);
    for (var i = 0.0; i < 4; i++) {
      for (var j = 0.0; j < 2; j++) {
        _px(
          18 + i * 3,
          44 + j * 3,
          3,
          3,
          (i + j).toInt().isEven ? AppColors.boardLight : AppColors.boardDark,
        );
      }
    }
    _px(36, 44, 8, 12, _wood);
    _px(42, 50, 1, 1, PixelPalette.coin);

    // Library: columns and a pediment.
    _roof(138, 20, 44, 10, PixelPalette.steel, PixelPalette.ink);
    _px(140, 30, 40, 24, PixelPalette.slate);
    for (var x = 143.0; x < 180; x += 7) {
      _px(x, 32, 3, 20, PixelPalette.white);
    }
    _px(157, 42, 6, 12, PixelPalette.ink);
    _px(138, 54, 44, 3, PixelPalette.mist);

    // Arena: a domed hall by the road out of town.
    for (var i = 0.0; i < 14; i++) {
      final half = 18 * math.sqrt(1 - math.pow((14 - i) / 14, 2));
      _px(168 - half, 66 + i, half * 2, 1, PixelPalette.blue);
    }
    _px(160, 70, 3, 2, PixelPalette.sky);
    _px(150, 80, 36, 16, PixelPalette.sky);
    _px(150, 80, 36, 2, PixelPalette.white);
    _px(164, 86, 8, 10, PixelPalette.ink);
    _px(153, 84, 4, 8, blink ? PixelPalette.orange : PixelPalette.red);
    _px(179, 84, 4, 8, blink ? PixelPalette.red : PixelPalette.orange);

    // Coach's Office: a small house with a lit desk lamp.
    _roof(60, 64, 34, 8, PixelPalette.blue, PixelPalette.navy);
    _px(62, 72, 30, 22, PixelPalette.mist);
    _window(66, 76, true);
    _window(82, 76, blink);
    _px(73, 82, 8, 12, _wood);
    _px(71, 73, 12, 3, PixelPalette.ink);

    // Trees and lamps.
    for (final (x, y) in [
      (60.0, 38.0),
      (130.0, 42.0),
      (6.0, 72.0),
      (110.0, 80.0),
      (132.0, 92.0),
      (186.0, 40.0),
      (48.0, 98.0),
    ]) {
      _tree(x, y);
    }
    for (final x in [8.0, 56.0, 128.0, 184.0]) {
      _lamp(x, 49, !blink || x != 128);
    }
  }

  @override
  bool shouldRepaint(_TownPainter old) => old.scale != scale;
}
