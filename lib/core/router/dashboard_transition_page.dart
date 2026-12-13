import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';

class DashboardTransitionPage extends CustomTransitionPage<void> {
  DashboardTransitionPage({required LocalKey key, required super.child})
    : super(
        key: key,
        transitionDuration: AppMotion.page,
        reverseTransitionDuration: AppMotion.page,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (MediaQuery.disableAnimationsOf(context)) {
            return ColoredBox(color: AppColors.background, child: child);
          }

          // Give the blurred outgoing page a brief moment before the new
          // content fades in, so the transition remains perceptible.
          final fade = animation.drive(
            CurveTween(
              curve: const Interval(0.15, 1, curve: Curves.easeInOutCubic),
            ),
          );
          return AnimatedBuilder(
            animation: fade,
            child: child,
            builder: (context, child) {
              // Remove the blur after the transition to avoid filtering every
              // frame while the user interacts with the settled page.
              if (fade.value == 1) {
                return ColoredBox(color: AppColors.background, child: child);
              }
              return ClipRect(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    BackdropFilter(
                      filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                      child: ColoredBox(
                        color: AppColors.background.withValues(
                          alpha: 0.1 + 0.9 * fade.value,
                        ),
                      ),
                    ),
                    FadeTransition(opacity: fade, child: child),
                  ],
                ),
              );
            },
          );
        },
      );
}
