import 'package:flutter/material.dart';

const optionColors = <Color>[
  Color(0xFF2563EB), // blue
  Color(0xFF7C3AED), // purple
  Color(0xFFEA580C), // orange
  Color(0xFF0D9488), // teal
];

ThemeData buildTheme() => ThemeData(
      useMaterial3: true,
      colorSchemeSeed: const Color(0xFF2563EB),
      brightness: Brightness.light,
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        isDense: true,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );