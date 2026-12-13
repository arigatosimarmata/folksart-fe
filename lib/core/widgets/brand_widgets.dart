import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class FolksartBrandMark extends StatelessWidget {
  const FolksartBrandMark({
    super.key,
    this.label = 'Folksart IAM',
    this.icon = Icons.security,
    this.iconSize = 18,
    this.fontSize = 16,
    this.boxedIcon = true,
    this.centered = false,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final double iconSize;
  final double fontSize;
  final bool boxedIcon;
  final bool centered;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final badge = boxedIcon
        ? Container(
            width: iconSize + 14,
            height: iconSize + 14,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: iconSize, color: AppColors.primary),
          )
        : Icon(icon, size: iconSize, color: AppColors.primary);

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment:
          centered ? MainAxisAlignment.center : MainAxisAlignment.start,
      children: [
        badge,
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            color: AppColors.onSurface,
          ),
        ),
      ],
    );

    if (onTap == null) return content;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: content,
      ),
    );
  }
}

class FolksartMeshBackground extends StatelessWidget {
  const FolksartMeshBackground({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.background,
        gradient: RadialGradient(
          center: Alignment(-0.8, -0.6),
          radius: 1.5,
          colors: [Color(0xFFE9EDFF), Color(0xFFF9FAFB)],
        ),
      ),
      child: child,
    );
  }
}
