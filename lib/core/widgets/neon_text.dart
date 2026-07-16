import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

class NeonText extends StatelessWidget {
  final String text;
  final double fontSize;
  final FontWeight fontWeight;
  final Color color;
  final TextAlign textAlign;

  const NeonText(
    this.text, {
    super.key,
    this.fontSize = 24,
    this.fontWeight = FontWeight.w800,
    this.color = AppColors.neonBlue,
    this.textAlign = TextAlign.center,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: textAlign,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        shadows: [
          Shadow(color: color.withOpacity(0.8), blurRadius: 12),
          Shadow(color: color.withOpacity(0.4), blurRadius: 30),
        ],
      ),
    );
  }
}