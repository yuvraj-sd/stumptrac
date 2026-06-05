import 'package:flutter/material.dart';
import 'package:stumptrac/theme/app_theme.dart';

class PlayerAvatar extends StatelessWidget {
  final double size;
  final Color? backgroundColor;
  final Color? iconColor;

  const PlayerAvatar({
    super.key,
    this.size = 48,
    this.backgroundColor,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor ?? AppTheme.surfaceBg,
        shape: BoxShape.circle,
        border: Border.all(color: AppTheme.textDarkGrey.withValues(alpha: 0.3), width: 1),
      ),
      child: Icon(
        Icons.person,
        size: size * 0.55,
        color: iconColor ?? AppTheme.textGrey,
      ),
    );
  }
}
