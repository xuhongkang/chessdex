import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/arcade/px_loader.dart';

import 'package:chessdex/ui/arcade/px_button.dart';
import 'package:chessdex/ui/arcade/px_dex.dart';
import 'package:chessdex/ui/arcade/px_icons.dart';
import 'package:chessdex/ui/arcade/px_keys.dart';
import 'package:chessdex/ui/arcade/px_transitions.dart';
import 'package:chessdex/ui/feedback/feedback_system.dart';
import 'package:chessdex/ui/feedback/music_system.dart';
import 'package:chessdex/ui/settings/app_settings.dart';
import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';
import 'package:chessdex/ui/widgets/update_dialog.dart';
import 'package:chessdex/i18n/i18n.dart';

export 'package:chessdex/ui/arcade/px_dex.dart' show DexSize;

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
    this.dex,
  });

  final Widget child;

  /// Frame the screen in the handheld dex shell; plain when null. A slim
  /// shell is dropped on phones and short windows, where the board needs
  /// every pixel.
  final DexSize? dex;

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
    final size = MediaQuery.sizeOf(context);
    final cramped = size.width < 600 || size.height < 720;
    final kind = dex == DexSize.slim && cramped ? null : dex;
    final screen = kind != null ? _dexScreen(context, kind) : _screen();
    return keyboard ? PxKeyScope(onBack: back, child: screen) : screen;
  }

  Widget _chrome() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (corner != null) ...[corner!, const SizedBox(width: 8)],
      const PxUpdateButton(),
      const SizedBox(width: 8),
      const PxLanguageButton(),
      const SizedBox(width: 8),
      const PxMusicButton(),
      const SizedBox(width: 8),
      const PxMuteButton(),
    ],
  );

  Widget _dexScreen(BuildContext context, DexSize kind) {
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: PixelPalette.void_,
      body: LayoutBuilder(
        builder: (context, box) {
          final size = box.biggest;
          final m = DexMetrics.of(size, kind);
          final screen = m.screen(size, pad);
          return Stack(
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: DexShellPainter(
                      pad: pad,
                      kind: kind,
                      screenPainter: const _BackdropPainter(),
                    ),
                  ),
                ),
              ),
              Positioned.fromRect(
                rect: screen,
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  removeBottom: true,
                  removeLeft: true,
                  removeRight: true,
                  child: ClipPath(
                    clipper: DexScreenClipper(m.screenCut),
                    clipBehavior: Clip.hardEdge,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        DexCreaseGap(
                          width: m.crease > 0 ? m.creaseSize.width : 0,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ?top,
                              Expanded(child: child),
                            ],
                          ),
                        ),
                        const PxWipe(),
                      ],
                    ),
                  ),
                ),
              ),
              if (m.crease > 0)
                Positioned(
                  left: (screen.center.dx - m.creaseSize.width / 2)
                      .roundToDouble(),
                  top: screen.top - m.bezel,
                  width: m.creaseSize.width,
                  height: m.creaseSize.height,
                  child: DexCrease(metrics: m),
                ),
              if (m.hardware) ...[
                Positioned(
                  right: pad.right + m.side,
                  top: pad.top + m.step,
                  height: m.top - m.step,
                  child: Center(child: DexNameplate(size: m.compact ? 14 : 24)),
                ),
                if (showMute)
                  Positioned(
                    right: pad.right + m.side,
                    bottom: pad.bottom + (m.bottom - 56) / 2,
                    child: _chrome(),
                  ),
              ] else if (showMute)
                Positioned(
                  right: size.width - screen.right + 12,
                  bottom: size.height - screen.bottom + 12,
                  child: _chrome(),
                ),
            ],
          );
        },
      ),
    );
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
              child: SafeArea(child: _chrome()),
            ),
          const PxWipe(),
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
    canvas.drawPath(lines, paint..color = Colors.black.withValues(alpha: 0.06));

    // Vignette bands at top/bottom keep focus mid-screen without gradients.
    final band = math.min(size.height * 0.08, 48.0);
    for (var i = 0; i < 4; i++) {
      final h = band * (1 - i / 4);
      final c = Colors.black.withValues(alpha: 0.03);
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
      return Tooltip(
        message: tr('Checking for updates'),
        child: const SizedBox(
          width: 56,
          height: 56,
          child: PxLoader(label: null, block: 4),
        ),
      );
    }
    return PxIconButton(
      icon: PxIcons.download,
      tooltip: tr('Check for updates'),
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

/// Language picker next to [PxMusicButton]. Opens a menu of the shipped
/// languages plus "System".
class PxLanguageButton extends StatefulWidget {
  const PxLanguageButton({super.key});

  @override
  State<PxLanguageButton> createState() => _PxLanguageButtonState();
}

class _PxLanguageButtonState extends State<PxLanguageButton> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();

  void _toggle() {
    setState(() {
      if (_portal.isShowing) {
        _portal.hide();
      } else {
        _portal.show();
      }
    });
  }

  void _pick(String code) {
    AppSettings.instance.update(language: code);
    setState(_portal.hide);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppSettings.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([app, I18n.instance]),
      builder: (context, _) {
        final current = AppLanguage.byCode(app.language);
        final tip = current == null
            ? '${tr('System')} (${AppLanguage.fromSystem().native})'
            : current.native;
        return CompositedTransformTarget(
          link: _link,
          child: OverlayPortal(
            controller: _portal,
            overlayChildBuilder: _menu,
            child: PxIconButton(
              key: const ValueKey('language-toggle'),
              icon: PxIcons.language,
              tooltip: tip,
              active: _portal.isShowing,
              onPressed: _toggle,
            ),
          ),
        );
      },
    );
  }

  Widget _menu(BuildContext overlayContext) {
    final box = context.findRenderObject() as RenderBox?;
    final screen = MediaQuery.sizeOf(overlayContext);
    final below =
        box == null || box.localToGlobal(Offset.zero).dy < screen.height / 2;
    final app = AppSettings.instance;
    final system = AppLanguage.byCode(app.language) == null;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(_portal.hide),
          ),
        ),
        Align(
          alignment: Alignment.topLeft,
          child: CompositedTransformFollower(
            link: _link,
            targetAnchor: below ? Alignment.bottomRight : Alignment.topRight,
            followerAnchor: below ? Alignment.topRight : Alignment.bottomRight,
            offset: Offset(0, below ? 8 : -8),
            child: Material(
              color: Colors.transparent,
              child: Container(
                key: const ValueKey('language-menu'),
                constraints: const BoxConstraints(maxWidth: 220),
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: PixelPalette.ink,
                  border: Border.fromBorderSide(
                    BorderSide(color: AppColors.accentBlue, width: 2),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      tr('Language').toUpperCase(),
                      style: AppType.label(color: AppColors.accentBlue),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        PxChip(
                          key: const ValueKey('settings-language-system'),
                          label:
                              '${tr('System')} (${AppLanguage.fromSystem().native})',
                          selected: system,
                          accent: AppColors.accentBlue,
                          onPressed: () => _pick('system'),
                        ),
                        for (final lang in AppLanguage.values)
                          PxChip(
                            key: ValueKey('settings-language-${lang.code}'),
                            label: lang.native,
                            selected: app.language == lang.code,
                            accent: AppColors.accentBlue,
                            onPressed: () => _pick(lang.code),
                          ),
                      ],
                    ),
                    if (app.appLanguage == AppLanguage.fr ||
                        app.appLanguage == AppLanguage.es ||
                        app.appLanguage == AppLanguage.ru) ...[
                      const SizedBox(height: 8),
                      PxChip(
                        key: const ValueKey('settings-notation'),
                        label: tr('Local piece letters'),
                        selected: app.localNotation,
                        accent: AppColors.accent,
                        onPressed: () =>
                            app.update(localNotation: !app.localNotation),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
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
          tooltip: on ? tr('Sound on (V)') : tr('Sound off (V)'),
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
                tooltip: playing ? null : tr('Music off (M)'),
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
            '${tr('NOW PLAYING')}  [N]',
            style: AppType.label(color: AppColors.accent),
          ),
          const SizedBox(height: 4),
          PxMarquee(
            text: tr('{title} by {artist}', {
              'title': song.title,
              'artist': song.artist,
            }),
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
    final crease = DexCreaseGap.of(context);
    final back = onBack == null
        ? null
        : PxIconButton(
            icon: PxIcons.back,
            tooltip: tr('Back (Esc)'),
            onPressed: onBack,
          );
    final heading = Text(
      title.toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppType.display(size: 16, color: titleColor),
    );
    final trailing = [
      for (final a in actions) ...[const SizedBox(width: 8), a],
    ];
    // The slim shell's nameplate hangs into the center of this bar.
    final row = crease > 0
        ? Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    if (back != null) ...[back, const SizedBox(width: 12)],
                    Expanded(child: heading),
                  ],
                ),
              ),
              SizedBox(width: crease),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: trailing,
                ),
              ),
            ],
          )
        : Row(
            children: [
              if (back != null) ...[back, const SizedBox(width: 12)],
              Expanded(child: heading),
              ...trailing,
            ],
          );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: const BoxDecoration(
        color: PixelPalette.ink,
        border: Border(
          bottom: BorderSide(color: AppColors.surfaceElevated, width: 2),
        ),
      ),
      child: row,
    );
  }
}

/// Big title logo: faux-bold display type with a solid plum drop, matching
/// the site hero. [tail] is set in a second colour so the two halves of a
/// name read apart.
class PxLogo extends StatelessWidget {
  const PxLogo({super.key, required this.text, this.tail, this.size = 48});

  final String text;
  final String? tail;
  final double size;

  TextStyle _style(Color face) {
    final step = size / 8;
    final half = step / 2;
    return AppType.display(
      size: size,
      color: face,
      height: 1,
      shadows: [
        // Drop is widened by the same half-cell as the face so it stays solid.
        Shadow(color: PixelPalette.plum, offset: Offset(step, step)),
        Shadow(color: PixelPalette.plum, offset: Offset(step + half, step)),
        Shadow(color: face, offset: Offset(half, 0)),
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
            TextSpan(text: tail, style: _style(AppColors.accentHot)),
        ],
      ),
      maxLines: 1,
      softWrap: false,
      style: _style(AppColors.accent),
    );
    return FittedBox(fit: BoxFit.scaleDown, child: logo);
  }
}
