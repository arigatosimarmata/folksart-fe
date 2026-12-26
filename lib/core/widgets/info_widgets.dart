import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class InfoFieldTile extends StatefulWidget {
  const InfoFieldTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.accentColor = AppColors.primary,
    this.meta,
    this.badge,
    this.isPlaceholder = false,
    this.onEdit,
    this.editTooltip,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accentColor;
  final String? meta;
  final Widget? badge;
  final bool isPlaceholder;
  final VoidCallback? onEdit;
  final String? editTooltip;

  @override
  State<InfoFieldTile> createState() => _InfoFieldTileState();
}

class _InfoFieldTileState extends State<InfoFieldTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final editable = widget.onEdit != null;
    final activeHover = _hovered && editable;
    final tile = AnimatedContainer(
      duration: AppMotion.duration(context, AppMotion.hover),
      curve: AppMotion.standardCurve,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: activeHover
            ? AppColors.surfaceContainerLow.withValues(alpha: 0.45)
            : AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: activeHover
              ? widget.accentColor.withValues(alpha: 0.35)
              : AppColors.outlineSubtle,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: widget.accentColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: widget.accentColor.withValues(alpha: 0.18),
              ),
            ),
            child: Icon(widget.icon, size: 17, color: widget.accentColor),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.label.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.outline,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ),
                    if (widget.badge != null) ...[
                      const SizedBox(width: 6),
                      widget.badge!,
                    ],
                    if (editable) ...[
                      const SizedBox(width: 4),
                      Tooltip(
                        message: widget.editTooltip ?? 'Edit',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: widget.onEdit,
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.edit_outlined,
                              size: 14,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  widget.value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.25,
                    fontWeight: widget.isPlaceholder
                        ? FontWeight.w500
                        : FontWeight.w700,
                    fontStyle: widget.isPlaceholder
                        ? FontStyle.italic
                        : FontStyle.normal,
                    color: widget.isPlaceholder
                        ? AppColors.outline
                        : AppColors.onSurface,
                  ),
                ),
                if (widget.meta != null && widget.meta!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    widget.meta!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.secondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    if (!editable) return tile;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: tile,
    );
  }
}

class InlineAlertBanner extends StatelessWidget {
  const InlineAlertBanner({
    super.key,
    required this.title,
    this.detail,
    required this.color,
    required this.icon,
    this.backgroundColor,
    this.borderColor,
    this.onDismiss,
  });

  final String title;
  final String? detail;
  final Color color;
  final IconData icon;
  final Color? backgroundColor;
  final Color? borderColor;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: backgroundColor ?? color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: borderColor ?? color.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        crossAxisAlignment: detail == null
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                if (detail != null && detail!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    detail!,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onDismiss != null)
            IconButton(
              tooltip: 'Dismiss',
              visualDensity: VisualDensity.compact,
              onPressed: onDismiss,
              icon: const Icon(Icons.close, size: 16),
            ),
        ],
      ),
    );
  }
}
