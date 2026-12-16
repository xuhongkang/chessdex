import 'package:material_ui/material_ui.dart';

/// The fixed 16-color pixel palette (Sweetie 16). Every color on screen
/// should come from here, optionally with alpha.
abstract final class PixelPalette {
  static const ink = Color(0xFF1A1C2C);
  static const plum = Color(0xFF5D275D);
  static const red = Color(0xFFB13E53);
  static const orange = Color(0xFFEF7D57);
  static const coin = Color(0xFFFFCD75);
  static const lime = Color(0xFFA7F070);
  static const green = Color(0xFF38B764);
  static const teal = Color(0xFF257179);
  static const navy = Color(0xFF29366F);
  static const blue = Color(0xFF3B5DC9);
  static const sky = Color(0xFF41A6F6);
  static const cyan = Color(0xFF73EFF7);
  static const white = Color(0xFFF4F4F4);
  static const mist = Color(0xFF94B0C2);
  static const slate = Color(0xFF566C86);
  static const steel = Color(0xFF333C57);

  /// Deepest shade, used for hard drop shadows and outlines.
  static const void_ = Color(0xFF0E0F18);
}

/// Semantic roles mapped onto [PixelPalette].
abstract final class AppColors {
  static const background = PixelPalette.navy;
  static const surface = Color(0xFF242842);
  static const surfaceElevated = PixelPalette.steel;
  static const border = PixelPalette.slate;
  static const shadow = PixelPalette.void_;
  static const textPrimary = PixelPalette.white;
  static const textSecondary = PixelPalette.mist;
  static const accent = PixelPalette.coin;
  static const accentHot = PixelPalette.orange;
  static const accentBlue = PixelPalette.sky;
  static const accentGreen = PixelPalette.lime;
  static const danger = PixelPalette.red;
  static const success = PixelPalette.green;

  static const boardLight = Color(0xFFE6DCC3);
  static const boardDark = Color(0xFF3A7F86);
  static const boardSelected = Color(0x88FFCD75);
  static const boardLastMove = Color(0x66FFCD75);
  static const boardLegal = Color(0x661A1C2C);
  static const boardCheck = Color(0xCCB13E53);
  static const boardKeyword = Color(0x99A7F070);
  static const boardPremove = Color(0x9941A6F6);
  static const highlight = Color(0xAAB13E53);
  static const arrow = Color(0xE641A6F6);
}
