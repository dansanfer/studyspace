import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  // Fundos & Cards
  static const Color bgPaper = Color(0xFFEEEAE1);
  static const Color cardCream = Color(0xFFF8F5EE);
  static const Color cardPetroleum = Color(0xFF15221F);
  static const Color navBarDark = Color(0xFF1F2D29);

  // Textos
  static const Color textDark = Color(0xFF25332E);
  static const Color textEyebrow = Color(0xFF84918B);
  static const Color textLight = Color(0xFFF5F2EA);
  static const Color textMutedLight = Color(0xFFB3BCB8);

  // Acentos & Tags
  static const Color terracotta = Color(0xFFE5A06D);
  static const Color terracottaDeep = Color(0xFFB76D4D);
  static const Color sageGreen = Color(0xFF78A693);
  static const Color softLilac = Color(0xFFA98BC1);
  static const Color pillBeige = Color(0xFFEEE9DF);
  static const Color dangerRed = Color(0xFFB84A39);
}

class AppTypography {
  static TextStyle eyebrow({Color color = AppColors.textEyebrow}) {
    return GoogleFonts.dmMono(
      fontSize: 10,
      fontWeight: FontWeight.w500,
      letterSpacing: 1.4,
      color: color,
    );
  }

  static TextStyle serifTitle({double size = 24, Color color = AppColors.textDark}) {
    return GoogleFonts.playfairDisplay(
      fontSize: size,
      fontWeight: FontWeight.w700,
      color: color,
    );
  }

  static TextStyle timerDigits() {
    return GoogleFonts.dmMono(
      fontSize: 44,
      fontWeight: FontWeight.w500,
      letterSpacing: -1.0,
      color: AppColors.textLight,
    );
  }

  static TextStyle body({
    double size = 13,
    FontWeight weight = FontWeight.w500,
    Color color = AppColors.textDark,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: size,
      fontWeight: weight,
      color: color,
    );
  }
}