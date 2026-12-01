import 'package:flutter/material.dart';

class AppTheme {
  static const Color primary = Color(0xFF194D3B);
  static const Color background = Color(0xFFF5F7F6);
  static const Color income = Color(0xFF28784E);
  static const Color expense = Color(0xFFB45449);

  static ThemeData get light {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
      ),
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: primary,
        elevation: 0,
        centerTitle: false,
      ),
    );
  }
}