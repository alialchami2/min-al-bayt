import 'package:flutter/material.dart';

abstract final class AppDesign {
  static const fontFamily = 'Zain';
  static const pageGutter = 20.0;
  static const maxContentWidth = 600.0;
  static const cardRadius = 16.0;
  static const largeRadius = 24.0;

  static const canvas = Color(0xFFFCF9F2);
  static const card = Color(0xFFFFFFFF);
  static const inset = Color(0xFFF7F6F1);
  static const selectedSurface = Color(0xFFF1EEE7);
  static const outline = Color(0xFFEBE9E3);
  static const ink = Color(0xFF21221B);
  static const mutedInk = Color(0xFF484B43);
  static const brand = Color(0xFF1C5A35);
  static const brandLight = Color(0xFF4A805E);
  static const featured = Color(0xFF904500);
  static const unfilledStar = Color(0xFF85897E);
  static const available = Color(0xFF205634);
  static const availableDot = Color(0xFF558F69);
  static const preorder = Color(0xFFF29A58);
  static const preorderInk = Color(0xFF703902);
  static const reviewAvatar = Color(0xFFCAE8BA);
  static const softGreen = Color(0xFFE6EFDF);
  static const softAmber = Color(0xFFF6E9D9);
  static const softRed = Color(0xFFF6E8E1);
  static const danger = Color(0xFF9B4437);

  static const cardShadow = [
    BoxShadow(color: Color(0x0B0A120C), blurRadius: 3, offset: Offset(0, 1)),
  ];

  static TextStyle arabic(
    double size, {
    double weight = 400,
    Color color = ink,
    double height = 1.15,
  }) => TextStyle(
    fontFamily: fontFamily,
    fontWeight: FontWeight.values[(weight / 100).round().clamp(1, 9) - 1],
    fontSize: size,
    color: color,
    height: height,
  );

  static TextStyle numbers(
    double size, {
    FontWeight weight = FontWeight.w700,
    Color color = ink,
  }) => TextStyle(
    fontFamily: fontFamily,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: 1,
  );
}
