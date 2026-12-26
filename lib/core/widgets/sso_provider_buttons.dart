import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';

class SsoProviderButton extends StatefulWidget {
  const SsoProviderButton({
    super.key,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.onPressed,
  });

  final Widget badge;
  final String title;
  final String subtitle;
  final VoidCallback? onPressed;

  @override
  State<SsoProviderButton> createState() => _SsoProviderButtonState();
}

class _SsoProviderButtonState extends State<SsoProviderButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final activeHover = _hovered && enabled;
    final duration = AppMotion.duration(context, AppMotion.hover);
    final radius = BorderRadius.circular(12);

    return Semantics(
      button: true,
      enabled: enabled,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: duration,
          curve: AppMotion.standardCurve,
          constraints: const BoxConstraints(minHeight: 56),
          decoration: BoxDecoration(
            color: activeHover
                ? AppColors.surfaceContainerLow.withValues(alpha: 0.48)
                : AppColors.surfaceContainerLowest,
            borderRadius: radius,
            border: Border.all(
              color: activeHover
                  ? AppColors.primary.withValues(alpha: 0.38)
                  : AppColors.outlineSubtle,
            ),
            boxShadow: activeHover
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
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
            child: InkWell(
              borderRadius: radius,
              hoverColor: Colors.transparent,
              splashColor: AppColors.primary.withValues(alpha: 0.08),
              highlightColor: AppColors.primary.withValues(alpha: 0.04),
              onTap: widget.onPressed,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Opacity(
                  opacity: enabled ? 1.0 : 0.55,
                  child: Row(
                    children: [
                      widget.badge,
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.onSurface,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              widget.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.secondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedPadding(
                        duration: duration,
                        curve: AppMotion.standardCurve,
                        padding: EdgeInsets.only(left: activeHover ? 2 : 0),
                        child: Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: activeHover
                              ? AppColors.primary
                              : AppColors.outline,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GoogleBrandBadge extends StatelessWidget {
  const GoogleBrandBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.outlineSubtle),
      ),
      child: const CustomPaint(painter: _GoogleGPainter()),
    );
  }
}

class AppleBrandBadge extends StatelessWidget {
  const AppleBrandBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: const Color(0xFF141B2B),
        borderRadius: BorderRadius.circular(9),
      ),
      child: const Icon(Icons.apple, size: 19, color: Colors.white),
    );
  }
}

class EnterpriseSsoBadge extends StatelessWidget {
  const EnterpriseSsoBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.22)),
      ),
      child: const Icon(
        Icons.corporate_fare_rounded,
        size: 18,
        color: AppColors.primary,
      ),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  const _GoogleGPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    final center = Offset(size.width / 2, size.height / 2);
    final stroke = side * 0.22;
    final radius = (side - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    canvas.drawArc(
      rect,
      -145 * math.pi / 180,
      110 * math.pi / 180,
      false,
      arcPaint(const Color(0xFFEA4335)),
    );
    canvas.drawArc(
      rect,
      145 * math.pi / 180,
      70 * math.pi / 180,
      false,
      arcPaint(const Color(0xFFFBBC05)),
    );
    canvas.drawArc(
      rect,
      35 * math.pi / 180,
      110 * math.pi / 180,
      false,
      arcPaint(const Color(0xFF34A853)),
    );
    canvas.drawArc(
      rect,
      -5 * math.pi / 180,
      43 * math.pi / 180,
      false,
      arcPaint(const Color(0xFF4285F4)),
    );
    canvas.drawLine(
      Offset(center.dx, center.dy),
      Offset(center.dx + radius + stroke * 0.42, center.dy),
      arcPaint(const Color(0xFF4285F4))..strokeWidth = stroke * 0.96,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
