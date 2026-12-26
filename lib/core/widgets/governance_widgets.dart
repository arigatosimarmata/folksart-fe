import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';

class GovernanceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const GovernanceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.surfaceContainerHigh),
      boxShadow: [
        BoxShadow(
          color: AppColors.onSurface.withValues(alpha: .025),
          blurRadius: 20,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: child,
  );
}

class GovernancePage extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  const GovernancePage({super.key, required this.child, this.maxWidth = 1440});
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 700 ? 20 : 32),
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: SizedBox(width: double.infinity, child: child),
      ),
    ),
  );
}

class PageHeading extends StatelessWidget {
  final String title, subtitle;
  final List<Widget> actions;
  const PageHeading({
    super.key,
    required this.title,
    required this.subtitle,
    this.actions = const [],
  });
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final text = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.displayMedium),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const TextStyle(
              color: AppColors.secondary,
              fontSize: 14,
              height: 1.6,
            ),
          ),
        ],
      );
      final buttons = Wrap(spacing: 12, runSpacing: 12, children: actions);
      return constraints.maxWidth < 1050
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                text,
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  buttons,
                ],
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: text),
                const SizedBox(width: 24),
                buttons,
              ],
            );
    },
  );
}

class StatusBadge extends StatelessWidget {
  final String label;
  const StatusBadge(this.label, {super.key});
  @override
  Widget build(BuildContext context) {
    final color = switch (label.toLowerCase()) {
      'active' || 'approved' || 'success' => AppColors.success,
      'pending' || 'suspended' || 'warning' => AppColors.warning,
      'banned' || 'revoked' || 'rejected' => AppColors.error,
      'deactivated' => AppColors.secondary,
      _ => AppColors.info,
    };
    return AnimatedContainer(
      duration: AppMotion.duration(context, AppMotion.micro),
      curve: AppMotion.standardCurve,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: color.withValues(alpha: .18)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class MetricCard extends StatelessWidget {
  final String label, value, detail;
  final IconData icon;
  final Color color;
  const MetricCard({
    super.key,
    required this.label,
    required this.value,
    required this.detail,
    required this.icon,
    this.color = AppColors.primary,
  });
  @override
  Widget build(BuildContext context) => GovernanceCard(
    padding: const EdgeInsets.all(20),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.secondary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                detail,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.secondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: .07),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 22, color: color),
        ),
      ],
    ),
  );
}

class ResponsiveMetrics extends StatelessWidget {
  final List<Widget> children;
  const ResponsiveMetrics({super.key, required this.children});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final count = box.maxWidth >= 1000
          ? 4
          : box.maxWidth >= 540
          ? 2
          : 1;
      return Wrap(
        spacing: 16,
        runSpacing: 16,
        children: children
            .map(
              (child) => SizedBox(
                width: (box.maxWidth - (count - 1) * 16) / count,
                child: child,
              ),
            )
            .toList(),
      );
    },
  );
}

class FormSection extends StatelessWidget {
  final String title, subtitle;
  final IconData icon;
  final List<Widget> children;
  const FormSection({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.children,
  });
  @override
  Widget build(BuildContext context) => GovernanceCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: AppColors.primary, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: const TextStyle(
            color: AppColors.secondary,
            fontSize: 13,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 24),
        ...children,
      ],
    ),
  );
}

void showFeedback(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 3500),
        backgroundColor: error ? AppColors.error : AppColors.onSurface,
        content: Text(message),
        showCloseIcon: true,
      ),
      snackBarAnimationStyle: AnimationStyle(
        duration: AppMotion.duration(context, AppMotion.feedback),
        reverseDuration: AppMotion.duration(context, AppMotion.feedback),
      ),
    );
}

Future<T?> showGovernanceDrawer<T>(
  BuildContext context,
  Widget child,
) => Navigator.of(context, rootNavigator: true).push<T>(
  RawDialogRoute<T>(
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
    barrierDismissible: true,
    barrierLabel: 'Close drawer',
    barrierColor: Colors.transparent,
    transitionDuration: AppMotion.duration(context, AppMotion.drawer),
    requestFocus: true,
    pageBuilder: (context, animation, secondary) => child,
    transitionBuilder: (context, animation, secondary, child) => Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
      },
      child: Actions(
        actions: {
          DismissIntent: CallbackAction<DismissIntent>(
            onInvoke: (_) {
              Navigator.pop(context);
              return null;
            },
          ),
        },
        child: FocusScope(
          autofocus: true,
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: ClipRect(
                    child: BackdropFilter(
                      filter: ui.ImageFilter.blur(
                        sigmaX: 2 * animation.value,
                        sigmaY: 2 * animation.value,
                      ),
                      child: ColoredBox(
                        color: Colors.black.withValues(
                          alpha: .35 * animation.value,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: SlideTransition(
                  position: Tween(begin: const Offset(1, 0), end: Offset.zero)
                      .animate(
                        CurvedAnimation(
                          parent: animation,
                          curve: Curves.easeInOutCubic,
                        ),
                      ),
                  child: Material(
                    color: Colors.white,
                    elevation: 20,
                    child: SafeArea(
                      child: SizedBox(
                        width: MediaQuery.sizeOf(context).width.clamp(0, 510),
                        height: double.infinity,
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  ),
);

class DemoNotice extends StatelessWidget {
  const DemoNotice({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(bottom: 20),
    child: Row(
      children: [
        Icon(Icons.science_outlined, size: 15, color: AppColors.secondary),
        SizedBox(width: 6),
        Expanded(
          child: Text(
            'Demo workspace · Changes are kept for this session only.',
            style: TextStyle(fontSize: 12, color: AppColors.secondary),
          ),
        ),
      ],
    ),
  );
}
