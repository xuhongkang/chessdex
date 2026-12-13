import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/arcade/px_sprites.g.dart';

/// Rasterizes generated sprite data once into tiny [ui.Image]s and draws them
/// with nearest-neighbor scaling, so pixel art stays crisp at any size.
abstract final class PxSprites {
  static final Map<String, ui.Image> _cache = {};

  /// `assets/badges/trap.svg` → `trap`; plain keys pass through.
  static String keyFor(String nameOrPath) {
    final slash = nameOrPath.lastIndexOf('/');
    final base = slash >= 0 ? nameOrPath.substring(slash + 1) : nameOrPath;
    final dot = base.lastIndexOf('.');
    return dot > 0 ? base.substring(0, dot) : base;
  }

  static bool has(String nameOrPath) =>
      kPxSprites.containsKey(keyFor(nameOrPath));

  static ui.Image? image(String nameOrPath) {
    final key = keyFor(nameOrPath);
    final cached = _cache[key];
    if (cached != null) return cached;
    final data = kPxSprites[key];
    if (data == null) return null;
    final side = math.sqrt(data.length).round();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()..isAntiAlias = false;
    for (var i = 0; i < data.length; i++) {
      final argb = data[i];
      if (argb == 0) continue;
      canvas.drawRect(
        Rect.fromLTWH((i % side).toDouble(), (i ~/ side).toDouble(), 1, 1),
        paint..color = Color(argb),
      );
    }
    final picture = recorder.endRecording();
    final img = picture.toImageSync(side, side);
    picture.dispose();
    return _cache[key] = img;
  }

  static void paint(
    Canvas canvas,
    String nameOrPath,
    Rect dst, {
    Color? tint,
    double opacity = 1,
  }) {
    final img = image(nameOrPath);
    if (img == null) return;
    final paint = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false;
    if (tint != null) {
      paint.colorFilter = ColorFilter.mode(tint, BlendMode.srcIn);
    }
    if (opacity < 1) {
      paint.color = Color.fromRGBO(0, 0, 0, opacity.clamp(0.0, 1.0));
    }
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      dst,
      paint,
    );
  }
}

class PxSprite extends StatelessWidget {
  const PxSprite(this.name, {super.key, required this.size, this.tint});

  /// Sprite key or asset path (`wK`, `assets/badges/trap.svg`).
  final String name;
  final double size;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _SpritePainter(name, tint)),
    );
  }
}

class _SpritePainter extends CustomPainter {
  const _SpritePainter(this.name, this.tint);
  final String name;
  final Color? tint;

  @override
  void paint(Canvas canvas, Size size) =>
      PxSprites.paint(canvas, name, Offset.zero & size, tint: tint);

  @override
  bool shouldRepaint(covariant _SpritePainter old) =>
      old.name != name || old.tint != tint;
}
