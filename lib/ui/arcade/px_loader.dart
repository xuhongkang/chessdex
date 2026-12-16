import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/i18n/i18n.dart';

/// The one loading indicator: a row of pixel blocks with a lit block
/// marching across, and a label. Use it for every wait the player sees.
class PxLoader extends StatefulWidget {
  const PxLoader({
    super.key,
    this.label = _loading,
    this.accent = AppColors.accent,
    this.block = 8,
    this.center = true,
  });

  static const _loading = 'Loading';

  final String? label;
  final Color accent;

  /// Side of one block in logical pixels.
  final double block;

  /// Centered in the space it gets (false: just its own size).
  final bool center;

  @override
  State<PxLoader> createState() => _PxLoaderState();
}

class _PxLoaderState extends State<PxLoader> {
  static const _blocks = 5;
  static const _step = Duration(milliseconds: 120);
  Timer? _timer;
  int _lit = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_step, (_) {
      if (mounted) setState(() => _lit = (_lit + 1) % (_blocks + 2));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.block;
    final label = widget.label == PxLoader._loading
        ? tr('Loading')
        : widget.label;
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < _blocks; i++) ...[
          if (i > 0) SizedBox(width: b / 2),
          Container(
            width: b,
            height: b,
            color: i == _lit
                ? widget.accent
                : (i == _lit - 1
                      ? widget.accent.withValues(alpha: 0.45)
                      : AppColors.surfaceElevated),
          ),
        ],
      ],
    );
    final body = Column(
      key: const ValueKey('px-loader'),
      mainAxisSize: MainAxisSize.min,
      children: [
        row,
        if (label != null) ...[
          SizedBox(height: b),
          Text(
            label.toUpperCase(),
            style: AppType.label(color: AppColors.textSecondary),
          ),
        ],
      ],
    );
    return Semantics(
      label: label ?? tr('Loading'),
      liveRegion: true,
      child: widget.center ? Center(child: body) : body,
    );
  }
}
