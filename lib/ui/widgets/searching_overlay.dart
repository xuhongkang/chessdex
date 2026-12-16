import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_pressable.dart';
import 'package:chessdex/ui/arcade/px_sprite.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_motion.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/i18n/i18n.dart';

/// Matchmaking screen: a marquee of pieces marching across, blinking
/// status, and a cancel key.
class SearchingOverlay extends StatefulWidget {
  const SearchingOverlay({super.key, required this.onCancel, this.timeLabel});

  final VoidCallback onCancel;
  final String? timeLabel;

  @override
  State<SearchingOverlay> createState() => _SearchingOverlayState();
}

class _SearchingOverlayState extends State<SearchingOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.seekPulse * 4,
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.background.withValues(alpha: 0.94),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 320,
              height: 48,
              child: ClipRect(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) =>
                      CustomPaint(painter: _MarqueePainter(_controller.value)),
                ),
              ),
            ),
            const SizedBox(height: 28),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tr('SEARCHING'),
                  style: AppType.display(size: 24, color: AppColors.accent),
                ),
                PxBlink(
                  child: Text(
                    '...',
                    style: AppType.display(size: 24, color: AppColors.accent),
                  ),
                ),
              ],
            ),
            if (widget.timeLabel != null) ...[
              const SizedBox(height: 12),
              Text(widget.timeLabel!.toUpperCase(), style: AppType.label()),
            ],
            const SizedBox(height: 32),
            PxButton(
              title: tr('Cancel'),
              dense: true,
              expand: false,
              accent: AppColors.accentHot,
              autofocus: true,
              onPressed: widget.onCancel,
            ),
          ],
        ),
      ),
    );
  }
}

class _MarqueePainter extends CustomPainter {
  _MarqueePainter(this.t);

  final double t;

  static const _keys = ['wP', 'bN', 'wB', 'bR', 'wQ', 'bK', 'wN', 'bP'];

  @override
  void paint(Canvas canvas, Size size) {
    const sprite = 32.0;
    const gap = 16.0;
    const stride = sprite + gap;
    final span = stride * _keys.length;
    // 4px steps so the march reads as sprite motion.
    final offset = ((t * span) / 4).floor() * 4.0;
    for (var i = 0; i < _keys.length * 2; i++) {
      final x = i * stride - offset;
      final wrapped = x < -sprite ? x + span * 2 : x;
      if (wrapped > size.width) continue;
      final hop = ((t * 32).floor() + i).isEven ? 0.0 : 4.0;
      PxSprites.paint(
        canvas,
        _keys[i % _keys.length],
        Rect.fromLTWH(wrapped, size.height - sprite - hop, sprite, sprite),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MarqueePainter old) => old.t != t;
}
