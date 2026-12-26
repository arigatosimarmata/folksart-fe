import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';

/// Smoothly expands/collapses conditional UI sections while honoring reduced
/// motion. When [visible] is false, [child] is unmounted so hidden controls
/// cannot receive keyboard focus.
class SmoothExpand extends StatelessWidget {
  const SmoothExpand({
    super.key,
    required this.visible,
    required this.child,
    this.duration = AppMotion.micro,
    this.alignment = Alignment.topCenter,
    this.curve = AppMotion.standardCurve,
  });

  final bool visible;
  final Widget child;
  final Duration duration;
  final AlignmentGeometry alignment;
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    final effective = AppMotion.duration(context, duration);
    if (effective == Duration.zero) {
      return visible ? child : const SizedBox.shrink();
    }
    return ClipRect(
      child: AnimatedSize(
        duration: effective,
        curve: curve,
        alignment: alignment,
        child: visible ? child : const SizedBox(width: double.infinity, height: 0),
      ),
    );
  }
}

/// Fades and applies a subtle vertical glide when switching keyed children.
/// Honors [MediaQuery.disableAnimationsOf].
class SmoothSwitcher extends StatelessWidget {
  const SmoothSwitcher({
    super.key,
    required this.child,
    this.duration = AppMotion.micro,
    this.slideOffset = const Offset(0, 0.02),
    this.alignment = Alignment.topCenter,
  });

  final Widget child;
  final Duration duration;
  final Offset slideOffset;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final effective = AppMotion.duration(context, duration);
    if (effective == Duration.zero) return child;
    return AnimatedSwitcher(
      duration: effective,
      reverseDuration: effective,
      switchInCurve: AppMotion.standardCurve,
      switchOutCurve: AppMotion.standardCurve,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: alignment,
        children: [
          ...previousChildren,
          ?currentChild,
        ],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: slideOffset,
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Reusable subtle hover/selection surface matching FolksArt's card language.
class InteractiveSurface extends StatefulWidget {
  const InteractiveSurface({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(12),
    this.borderRadius,
    this.color,
    this.hoverColor,
    this.borderColor,
    this.hoverBorderColor,
    this.selected = false,
    this.hoverLift = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final BorderRadius? borderRadius;
  final Color? color;
  final Color? hoverColor;
  final Color? borderColor;
  final Color? hoverBorderColor;
  final bool selected;
  final bool hoverLift;

  @override
  State<InteractiveSurface> createState() => _InteractiveSurfaceState();
}

class _InteractiveSurfaceState extends State<InteractiveSurface> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final radius = widget.borderRadius ?? BorderRadius.circular(12);
    final enabled = widget.onTap != null;
    final activeHover = _hovered && enabled;
    final duration = AppMotion.duration(context, AppMotion.hover);

    final bgColor = widget.selected
        ? AppColors.surfaceContainerLow.withValues(alpha: 0.75)
        : (activeHover
              ? (widget.hoverColor ??
                    AppColors.surfaceContainerLow.withValues(alpha: 0.45))
              : (widget.color ?? AppColors.surfaceContainerLowest));

    final strokeColor = widget.selected
        ? AppColors.primary.withValues(alpha: 0.55)
        : (activeHover
              ? (widget.hoverBorderColor ??
                    AppColors.primary.withValues(alpha: 0.32))
              : (widget.borderColor ?? AppColors.surfaceContainerHigh));

    final showShadow = widget.hoverLift && activeHover;

    final container = AnimatedContainer(
      duration: duration,
      curve: AppMotion.standardCurve,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: radius,
        border: Border.all(color: strokeColor),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: AppColors.onSurface.withValues(alpha: 0.055),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ]
            : [
                BoxShadow(
                  color: AppColors.onSurface.withValues(alpha: 0.0),
                  blurRadius: 0,
                  offset: Offset.zero,
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: widget.onTap == null
            ? Padding(padding: widget.padding, child: widget.child)
            : InkWell(
                borderRadius: radius,
                hoverColor: Colors.transparent,
                splashColor: AppColors.primary.withValues(alpha: 0.07),
                highlightColor: AppColors.primary.withValues(alpha: 0.04),
                onTap: widget.onTap,
                child: Padding(padding: widget.padding, child: widget.child),
              ),
      ),
    );

    if (!enabled) return container;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: container,
    );
  }
}
