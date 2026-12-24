import 'package:material_ui/material_ui.dart';

import 'package:chessdex/i18n/i18n.dart';
import 'package:chessdex/ui/theme/app_colors.dart';

/// Pixel type scale.
///
/// - [display]: Press Start 2P, an 8px-grid font. Sizes snap to multiples
///   of 8 (min 16) so glyph pixels land on whole device pixels.
/// - Body copy: Jersey 10 (single weight; open C vs O, plain digits). Its
///   pixel is 1/18.67 em, so sizes snap to half-steps of [_bodyGrid] — whole
///   device pixels on 2x screens. Emphasis is color, never synthetic bold.
///
/// Chinese and Russian body copy (and Chinese display text) use Fusion Pixel,
/// a 12px-grid font with Han and Cyrillic glyphs; sizes snap to multiples of
/// 6 so its pixels stay whole on 2x screens.
abstract final class AppType {
  static const displayFamily = 'PressStart2P';
  static const bodyFamily = 'Jersey10';
  static const pixelSC = 'FusionPixelSC';
  static const pixelTC = 'FusionPixelTC';

  static AppLanguage get _language => I18n.instance.language;

  static String get _pixel =>
      _language == AppLanguage.zhHant ? pixelTC : pixelSC;

  /// Body family for the current language.
  static String get bodyFont =>
      _language == AppLanguage.en ||
          _language == AppLanguage.fr ||
          _language == AppLanguage.es
      ? bodyFamily
      : _pixel;

  /// Display family for the current language.
  static String get displayFont => _language.isChinese ? _pixel : displayFamily;

  /// Glyphs the primary family lacks (names, the AI coach's replies).
  static List<String> get fallback => [_pixel];

  static double _pixelSize(double size) =>
      ((size / 6).round().clamp(2, 8) * 6).toDouble();

  static const double minBody = 14;
  static const double minLabel = 13;
  static const double minCaption = 12;
  static const double body = 16;
  static const double title = 20;
  static const double questTitle = 24;

  /// Reading copy: [body] on a wide pane, [minBody] on a phone.
  static double readingSize(double width) => width >= 900 ? body : minBody;

  static const double _bodyGrid = 1400 / 75;

  /// Requested logical size → nearest crisp Jersey size (≥ one grid).
  static double bodySize(double size) {
    if (bodyFont != bodyFamily) return _pixelSize(size * 1.1);
    final steps = (size * 1.2 / (_bodyGrid / 2)).round().clamp(2, 12);
    return steps * _bodyGrid / 2;
  }

  static TextStyle display({
    double size = 16,
    Color? color,
    double height = 1.25,
    List<Shadow>? shadows,
  }) {
    final snapped = displayFont == displayFamily
        ? (size / 8).round().clamp(2, 12) * 8.0
        : _pixelSize(size * 1.1);
    return TextStyle(
      fontFamily: displayFont,
      fontFamilyFallback: fallback,
      fontSize: snapped,
      height: height,
      letterSpacing: 0,
      color: color ?? AppColors.textPrimary,
      shadows: shadows,
    );
  }

  /// Tiny 8px-grid labels: board coordinates, ECO codes.
  static TextStyle mono({double size = 8, Color? color, double height = 1.5}) =>
      TextStyle(
        fontFamily: displayFamily,
        fontSize: (size / 8).round().clamp(1, 12) * 8.0,
        height: height,
        letterSpacing: 0,
        color: color ?? AppColors.textSecondary,
      );

  /// Small all-caps label (HUD headers, tags).
  static TextStyle label({
    double size = minLabel,
    Color? color,
    FontWeight weight = FontWeight.w400,
  }) => _body(
    size: size.clamp(minCaption, 20),
    height: 1.1,
    color: color ?? AppColors.textSecondary,
  ).copyWith(letterSpacing: 1);

  static TextStyle bodySecondary({
    double? size,
    FontWeight weight = FontWeight.w400,
    double height = 1.2,
    TextDecoration? decoration,
    Color? color,
  }) => _body(
    size: (size ?? body).clamp(minCaption, 32),
    height: height,
    decoration: decoration,
    color: color ?? AppColors.textSecondary,
  );

  static TextStyle bodyPrimary({
    double? size,
    FontWeight weight = FontWeight.w400,
    double height = 1.2,
    TextDecoration? decoration,
    Color? color,
  }) => _body(
    size: (size ?? body).clamp(minLabel, 32),
    height: height,
    decoration: decoration,
    color: color ?? AppColors.textPrimary,
  );

  /// Keep size/height from [base] so inline keywords sit on the same baseline
  /// as surrounding copy — only color/background change.
  static TextStyle keyword({required TextStyle base, required bool lit}) =>
      base.copyWith(
        color: lit ? PixelPalette.ink : AppColors.accent,
        backgroundColor: lit ? AppColors.accent : null,
      );

  static TextStyle _body({
    required double size,
    required double height,
    required Color color,
    TextDecoration? decoration,
  }) => TextStyle(
    fontFamily: bodyFont,
    fontFamilyFallback: fallback,
    fontSize: bodySize(size),
    fontWeight: FontWeight.w400,
    height: height,
    decoration: decoration,
    decorationColor: color,
    color: color,
  );
}
