import 'package:material_ui/material_ui.dart';

import 'package:chessdex/ui/theme/app_colors.dart';
import 'package:chessdex/ui/theme/app_type.dart';

abstract final class AppTheme {
  static ThemeData dark() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: AppType.bodyFamily,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      splashColor: Colors.transparent,
    );
    const square = RoundedRectangleBorder(borderRadius: BorderRadius.zero);
    OutlineInputBorder field(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.zero,
      borderSide: BorderSide(color: color, width: 2),
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: const ColorScheme.dark(
        surface: AppColors.surface,
        primary: AppColors.accent,
        secondary: AppColors.accentBlue,
        error: AppColors.danger,
        onPrimary: PixelPalette.ink,
        onSurface: AppColors.textPrimary,
      ),
      textTheme: base.textTheme.apply(
        fontFamily: AppType.bodyFamily,
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.accent,
        selectionColor: AppColors.accent.withValues(alpha: 0.35),
        selectionHandleColor: AppColors.accent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.background,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 14,
        ),
        border: field(AppColors.border),
        enabledBorder: field(AppColors.border),
        disabledBorder: field(AppColors.surfaceElevated),
        focusedBorder: field(AppColors.accent),
        labelStyle: AppType.bodySecondary(size: AppType.minBody),
        floatingLabelStyle: AppType.label(color: AppColors.accent),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: const BoxDecoration(
          color: PixelPalette.ink,
          border: Border.fromBorderSide(
            BorderSide(color: AppColors.accent, width: 2),
          ),
        ),
        textStyle: AppType.bodyPrimary(size: AppType.minBody),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        waitDuration: const Duration(milliseconds: 350),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceElevated,
        contentTextStyle: AppType.bodyPrimary(size: AppType.minBody),
        shape: const RoundedRectangleBorder(
          side: BorderSide(color: AppColors.accent, width: 2),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.surface,
        shape: square,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(AppColors.border),
        radius: Radius.zero,
        thickness: WidgetStateProperty.all(4),
      ),
    );
  }
}
