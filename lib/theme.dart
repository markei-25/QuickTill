import 'package:flutter/material.dart';

class QuickTillTheme {
  static const canvas = Color(0xFFF4F5F7);
  static const surface = Color(0xFFFFFFFF);
  static const muted = Color(0xFFE5E7EB);
  static const border = Color(0xFFCBD5E1);
  static const text = Color(0xFF0F172A);
  static const secondary = Color(0xFF475569);
  static const cash = Color(0xFF047857);
  static const gcash = Color(0xFF007DFE);
  static const warning = Color(0xFFB45309);
  static const danger = Color(0xFFB91C1C);

  static ThemeData get theme => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: canvas,
        colorScheme: const ColorScheme.light(
          primary: text,
          onPrimary: surface,
          secondary: gcash,
          surface: surface,
          onSurface: text,
          error: danger,
        ),
        textTheme: const TextTheme(
          titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.3, color: text),
          titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: text),
          bodyMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: text),
          bodySmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: secondary),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: border, width: 1.5),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: border, width: 1.5),
          ),
        ),
        cardTheme: const CardThemeData(
          color: surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: border, width: 1.5),
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
      );
}
