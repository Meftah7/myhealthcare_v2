library;

import 'package:flutter/material.dart';

abstract final class AppFonts {
  static const String display = 'Lexend';
  static const String body = 'Inter';

  static const String mono = 'JetBrainsMono';

  static const String arabic = 'NotoNaskhArabic';
  static const List<String> fallback = [arabic];
}

const List<FontFeature> kTabularFigures = [FontFeature.tabularFigures()];

TextTheme buildTextTheme() {
  return const TextTheme(
    displaySmall: TextStyle(
      fontFamily: AppFonts.display,
      fontSize: 32,
      height: 38 / 32,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.8,
    ),
    headlineMedium: TextStyle(
      fontFamily: AppFonts.display,
      fontSize: 26,
      height: 32 / 26,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.6,
    ),
    headlineSmall: TextStyle(
      fontFamily: AppFonts.display,
      fontSize: 22,
      height: 28 / 22,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.4,
    ),
    titleLarge: TextStyle(
      fontFamily: AppFonts.display,
      fontSize: 20,
      height: 26 / 20,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
    ),
    titleMedium: TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 17,
      height: 24 / 17,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.1,
    ),
    titleSmall: TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 15,
      height: 20 / 15,
      fontWeight: FontWeight.w600,
    ),
    bodyLarge: TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 16,
      height: 24 / 16,
      fontWeight: FontWeight.w400,
    ),
    bodyMedium: TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 14,
      height: 20 / 14,
      fontWeight: FontWeight.w400,
    ),
    bodySmall: TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 12,
      height: 16 / 12,
      fontWeight: FontWeight.w400,
    ),
    labelLarge: TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 15,
      height: 20 / 15,
      fontWeight: FontWeight.w600,
    ),
    labelMedium: TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 13,
      height: 16 / 13,
      fontWeight: FontWeight.w600,
    ),
    labelSmall: TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 11,
      height: 16 / 11,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.5,
    ),
  );
}

abstract final class AppText {
  static Widget clinical(
    String data, {
    TextStyle? style,
    TextAlign? textAlign,
    int? maxLines,
    String? semanticsLabel,
  }) {
    return Builder(
      builder: (context) {
        final base = style ?? Theme.of(context).textTheme.bodyMedium;
        return Text(
          data,
          textAlign: textAlign,
          maxLines: maxLines,
          semanticsLabel: semanticsLabel,
          style: (base ?? const TextStyle()).copyWith(
            fontFeatures: kTabularFigures,
          ),
        );
      },
    );
  }

  static TextStyle clinicalStyle(TextStyle style) =>
      style.copyWith(fontFeatures: kTabularFigures);
}
