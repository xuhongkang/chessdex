import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/arcade/px_icons.dart';
import 'package:chessdex/ui/arcade/px_pressable.dart';
import 'package:chessdex/ui/arcade/px_tokens.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';

/// Formats scraped clock text into a single-line display like `1:23` / `0:09.4`.
String formatChessClock(String raw) {
  if (raw.trim().isEmpty) return '--:--';
  if (raw.contains('∞') || raw.toLowerCase() == 'unlimited') return '∞';

  // Scraped DOM often injects newlines between digits / colon ("0\n:\n00").
  final compact = raw.replaceAll(RegExp(r'\s+'), '');

  // Keep digits, colon, dot only.
  final cleaned = compact.replaceAll(RegExp(r'[^\d:.]'), '');
  if (cleaned.isEmpty) return '--:--';

  // Already well-formed.
  if (RegExp(r'^\d{1,2}:\d{2}(\.\d+)?$').hasMatch(cleaned)) {
    return cleaned;
  }

  // "123" or "0123" style — treat last 2 as seconds if no colon survived.
  final digits = cleaned.replaceAll(RegExp(r'[^\d]'), '');
  if (digits.length >= 3 && digits.length <= 5 && !cleaned.contains(':')) {
    final sec = digits.substring(digits.length - 2);
    final min = digits.substring(0, digits.length - 2);
    return '$min:$sec';
  }

  return cleaned;
}

/// Remaining seconds from a scraped clock, or null if unreadable.
double? clockSeconds(String raw) {
  final f = formatChessClock(raw);
  final parts = f.split(':');
  if (parts.length < 2 || parts.length > 3) return null;
  var total = 0.0;
  for (final p in parts) {
    final v = double.tryParse(p);
    if (v == null) return null;
    total = total * 60 + v;
  }
  return total;
}

/// LED-style clock strip. Blinks red under 10 seconds while running.
class ChessClockBar extends StatelessWidget {
  const ChessClockBar({
    super.key,
    required this.label,
    required this.clock,
    required this.active,
    this.compact = false,
    this.accent = AppColors.accent,
  });

  final String label;
  final String clock;
  final bool active;
  final bool compact;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final time = formatChessClock(clock);
    final secs = clockSeconds(clock);
    final low = secs != null && secs < 10;
    final timeColor = low
        ? PixelPalette.red
        : (active ? PixelPalette.ink : AppColors.textSecondary);
    final face = active
        ? (low ? PixelPalette.white : accent)
        : PixelPalette.ink;

    final digits = Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 12,
        vertical: compact ? 6 : 8,
      ),
      color: face,
      child: PxBlink(
        enabled: active && low,
        child: Text(
          time,
          maxLines: 1,
          softWrap: false,
          style: AppType.display(
            size: compact ? 16 : 24,
            color: timeColor,
            height: 1,
          ),
        ),
      ),
    );

    return PxBox(
      fill: active ? AppColors.surfaceElevated : AppColors.surface,
      edge: active ? accent : AppColors.border,
      padding: EdgeInsets.fromLTRB(compact ? 8 : 12, 4, 4, 4),
      child: Row(
        children: [
          SizedBox(
            width: 12,
            child: active
                ? PxBlink(
                    child: PxIcon(PxIcons.cursor, size: 12, color: accent),
                  )
                : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.bodyPrimary(
                size: compact ? AppType.minBody : AppType.body,
                weight: FontWeight.w700,
                color: active ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: Px.unit * 2),
          digits,
        ],
      ),
    );
  }
}
