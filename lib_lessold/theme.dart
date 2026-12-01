import 'package:flutter/material.dart';

const forest = Color(0xFF224C3B);
const sage = Color(0xFFA8C69C);
const cream = Color(0xFFF6EFE0);

ThemeData buildTheme() {
  return ThemeData(
    fontFamily: 'Xolonium',
    colorScheme: ColorScheme.fromSeed(
      seedColor: forest,
      primary: forest,
      secondary: sage,
    ),
    scaffoldBackgroundColor: cream,
  );
}

/// One look for every form field, so they all match.
InputDecoration fieldDecoration(String label, {String? prefix}) {
  OutlineInputBorder border(double width) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: forest, width: width),
      );

  return InputDecoration(
    labelText: label,
    prefixText: prefix,
    border: border(2),
    enabledBorder: border(2),
    focusedBorder: border(3),
  );
}
