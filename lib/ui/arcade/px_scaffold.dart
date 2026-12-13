import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/arcade/px_loader.dart';

import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_icons.dart';
import 'package:chessdex/ui/arcade/px_keys.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/feedback/music_system.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/update_dialog.dart';

/// Screen chrome: ink stage with a cached dither + scanline backdrop.
class PxScaffold extends StatelessWidget {
  const PxScaffold({
    super.key,
    required this.child,
    this.top,
    this.showMute = true,
    this.corner,
    this.keyboard = true,
    this.onBack,
  });

  final Widget child;

  /// Optional HUD/top bar pinned above [child].
  final Widget? top;
  final bool showMute;

  /// Extra key shown left of the mute button (e.g. settings).
  final Widget? corner;

  /// Wrap the screen in [PxKeyScope] (off where a screen reads keys itself).
  final bool keyboard;

  /// What Esc does; defaults to the [PxTopBar]'s back key.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final back =
        onBack ??
        switch (top) {
          final PxTopBar bar => bar.onBack,
          _ => null,
        };
    final screen = _screen();
    return keyboard ? PxKeyScope(onBack: back, child: screen) : screen;
  }

  Widget _screen() {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const RepaintBoundary(
            child: CustomPaint(painter: _BackdropPainter()),
          ),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ?top,
                Expanded(child: child),
              ],
            ),
          ),
          if (showMute)
            Positioned(
              right: 16,
              bottom: 16,
              child: SafeArea(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (corner != null) ...[corner!, const SizedBox(width: 8)],
                    const PxUpdateButton(),
                    const SizedBox(width: 8),
                    const PxMusicButton(),
                    const SizedBox(width: 8),
                    const PxMuteButton(),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = false;
    canvas.drawRect(Offset.zero & size, paint..color = AppColors.background);

    // Sparse 2px dither dots on an 8px lattice, offset every other row.
    final dots = Path();
    for (var y = 0.0; y < size.height; y += 8) {
      final shift = ((y / 8).floor().isEven) ? 0.0 : 4.0;
      for (var x = shift; x < size.width; x += 8) {
        dots.addRect(Rect.fromLTWH(x, y, 2, 2));
      }
    }
    canvas.drawPath(dots, paint..color = Colors.white.withValues(alpha: 0.025));

    final lines = Path();
    for (var y = 0.0; y < size.height; y += 3) {
      lines.addRect(Rect.fromLTWH(0, y, size.width, 1));
    }
    canvas.drawPath(lines, paint..color = Colors.black.withValues(alpha: 0.12));

    // Vignette bands at top/bottom keep focus mid-screen without gradients.
    final band = math.min(size.height * 0.08, 48.0);
    for (var i = 0; i < 4; i++) {
      final h = band * (1 - i / 4);
      final c = Colors.black.withValues(alpha: 0.06);
      canvas.drawRect(Rect.fromLTWH(0, 0, size.width, h), paint..color = c);
      canvas.drawRect(
        Rect.fromLTWH(0, size.height - h, size.width, h),
        paint..color = c,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BackdropPainter oldDelegate) => false;
}

/// Checks GitHub Releases for a newer ChessDex build.
class PxUpdateButton extends StatefulWidget {
  const PxUpdateButton({super.key});

  @override
  State<PxUpdateButton> createState() => _PxUpdateButtonState();
}

class _PxUpdateButtonState extends State<PxUpdateButton> {
  bool _checking = false;

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Tooltip(
        message: 'Checking for updates',
        child: SizedBox(
          width: 40,
          height: 40,
          child: PxLoader(label: null, block: 4),
        ),
      );
    }
    return PxIconButton(
      icon: PxIcons.download,
      tooltip: 'Check for updates',
      onPressed: () {
        setState(() => _checking = true);
        checkForAppUpdate(
          context,
          quiet: false,
          onChecked: () {
            if (mounted) setState(() => _checking = false);
          },
        );
      },
    );
  }
}

/// Global sound toggle bound to [FeedbackSystem.settings].
class PxMuteButton extends StatelessWidget {
  const PxMuteButton({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = FeedbackSystem.instance.settings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final on = settings.sfxEnabled;
        return PxIconButton(
          icon: on ? PxIcons.soundOn : PxIcons.soundOff,
          tooltip: on ? 'Sound on (V)' : 'Sound off (V)',
          onPressed: settings.toggleMute,
        );
      },
    );
  }
}

/// Global music toggle, next to [PxMuteButton]. Hovering it while music
/// plays shows the song's name scrolling by.
class PxMusicButton extends StatefulWidget {
  const PxMusicButton({super.key});

  @override
  State<PxMusicButton> createState() => _PxMusicButtonState();
}

class _PxMusicButtonState extends State<PxMusicButton> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();

  @override
  Widget build(BuildContext context) {
    final settings = FeedbackSystem.instance.settings;
    final music = MusicSystem.instance.nowPlaying;
    return ListenableBuilder(
      listenable: Listenable.merge([settings, music]),
      builder: (context, _) {
        final on = settings.musicEnabled;
        final playing = on && music.value != null;
        if (!playing && _portal.isShowing) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _portal.hide();
          });
        }
        return CompositedTransformTarget(
          link: _link,
          child: OverlayPortal(
            controller: _portal,
            overlayChildBuilder: _nowPlaying,
            child: MouseRegion(
              onEnter: (_) {
                if (playing) _portal.show();
              },
              onExit: (_) => _portal.hide(),
              child: PxIconButton(
                key: const ValueKey('music-toggle'),
                icon: on ? PxIcons.musicOn : PxIcons.musicOff,
                tooltip: playing ? null : 'Music off (M)',
                onPressed: settings.toggleMusic,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _nowPlaying(BuildContext overlayContext) {
    final box = context.findRenderObject() as RenderBox?;
    final screen = MediaQuery.sizeOf(overlayContext);
    final below =
        box == null || box.localToGlobal(Offset.zero).dy < screen.height / 2;
    return Align(
      alignment: Alignment.topLeft,
      child: CompositedTransformFollower(
        link: _link,
        targetAnchor: below ? Alignment.bottomRight : Alignment.topRight,
        followerAnchor: below ? Alignment.topRight : Alignment.bottomRight,
        offset: Offset(0, below ? 8 : -8),
        child: IgnorePointer(
          child: ValueListenableBuilder<Song?>(
            valueListenable: MusicSystem.instance.nowPlaying,
            builder: (context, song, _) => song == null
                ? const SizedBox.shrink()
                : _NowPlayingCard(song: song),
          ),
        ),
      ),
    );
  }
}

class _NowPlayingCard extends StatelessWidget {
  const _NowPlayingCard({required this.song});

  final Song song;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('now-playing'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: const BoxDecoration(
        color: PixelPalette.ink,
        border: Border.fromBorderSide(
          BorderSide(color: AppColors.accent, width: 2),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'NOW PLAYING  [N]',
            style: AppType.label(color: AppColors.accent),
          ),
          const SizedBox(height: 4),
          PxMarquee(
            text: '${song.title} by ${song.artist}',
            style: AppType.bodyPrimary(size: AppType.minBody),
            width: 200,
          ),
        ],
      ),
    );
  }
}

/// One line of text that scrolls sideways in a loop when it is wider than
/// [width]; still when it fits or the platform asks for reduced motion.
class PxMarquee extends StatefulWidget {
  const PxMarquee({
    super.key,
    required this.text,
    required this.style,
    required this.width,
    this.speed = 36,
  });

  final String text;
  final TextStyle style;
  final double width;

  /// Logical pixels per second.
  final double speed;

  @override
  State<PxMarquee> createState() => _PxMarqueeState();
}

class _PxMarqueeState extends State<PxMarquee>
    with SingleTickerProviderStateMixin {
  static const _gap = 32.0;
  late final _ticker = AnimationController(vsync: this);

  @override
  void didUpdateWidget(PxMarquee old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _ticker.reset();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: widget.text, style: widget.style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final textWidth = painter.width;
    final height = painter.height;
    painter.dispose();
    final still = MediaQuery.disableAnimationsOf(context);
    final line = Text(widget.text, style: widget.style, maxLines: 1);
    if (textWidth <= widget.width || still) {
      _ticker.stop();
      return SizedBox(
        width: math.min(textWidth, widget.width),
        child: Text(
          widget.text,
          style: widget.style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    final lap = textWidth + _gap;
    final period = Duration(milliseconds: (lap / widget.speed * 1000).round());
    if (_ticker.duration != period || !_ticker.isAnimating) {
      _ticker
        ..duration = period
        ..repeat();
    }
    return ClipRect(
      child: SizedBox(
        width: widget.width,
        height: height,
        child: OverflowBox(
          alignment: Alignment.centerLeft,
          maxWidth: double.infinity,
          child: AnimatedBuilder(
            animation: _ticker,
            builder: (context, child) => Transform.translate(
              offset: Offset((-_ticker.value * lap).roundToDouble(), 0),
              child: child,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                line,
                const SizedBox(width: _gap),
                line,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One-row screen header: back key, title, trailing actions, ink rule.
class PxTopBar extends StatelessWidget {
  const PxTopBar({
    super.key,
    required this.title,
    this.onBack,
    this.actions = const [],
    this.titleColor = AppColors.textPrimary,
  });

  final String title;
  final VoidCallback? onBack;
  final List<Widget> actions;
  final Color titleColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: const BoxDecoration(
        color: PixelPalette.ink,
        border: Border(
          bottom: BorderSide(color: AppColors.surfaceElevated, width: 2),
        ),
      ),
      child: Row(
        children: [
          if (onBack != null) ...[
            PxIconButton(
              icon: PxIcons.back,
              tooltip: 'Back (Esc)',
              onPressed: onBack,
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              title.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.display(size: 16, color: titleColor),
            ),
          ),
          for (final a in actions) ...[const SizedBox(width: 8), a],
        ],
      ),
    );
  }
}

/// Big title logo: chunky display type with a hard 2-step drop. [tail]
/// is set in a second colour so the two halves of a name read apart.
class PxLogo extends StatelessWidget {
  const PxLogo({super.key, required this.text, this.tail, this.size = 48});

  final String text;
  final String? tail;
  final double size;

  TextStyle _style(Color face, Color edge) {
    final step = size / 8;
    return AppType.display(
      size: size,
      color: face,
      height: 1,
      shadows: [
        Shadow(color: edge, offset: Offset(step / 2, step / 2)),
        Shadow(color: PixelPalette.plum, offset: Offset(step, step)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final logo = Text.rich(
      TextSpan(
        children: [
          TextSpan(text: text),
          if (tail != null)
            TextSpan(
              text: tail,
              style: _style(AppColors.accentHot, PixelPalette.red),
            ),
        ],
      ),
      maxLines: 1,
      softWrap: false,
      style: _style(AppColors.accent, AppColors.accentHot),
    );
    return FittedBox(fit: BoxFit.scaleDown, child: logo);
  }
}
