import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/folksart_ui.dart';
import 'public_info_page.dart';

class LandingPage extends StatelessWidget {
  const LandingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 700;
    return Scaffold(
      body: Stack(
        children: [
          const FolksartMeshBackground(),
          CustomScrollView(
            slivers: [
              const PublicTopNavBar(currentPath: '/'),
              SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: narrow ? 16 : 24,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(height: narrow ? 24 : 44),
                          const _HeroSplitSection(),
                          const SizedBox(height: 36),
                          const _HighlightsBar(),
                          SizedBox(height: narrow ? 48 : 64),
                          const _FeaturesGrid(),
                          SizedBox(height: narrow ? 48 : 64),
                          const PublicFooter(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroSplitSection extends StatelessWidget {
  const _HeroSplitSection();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 940;
        final left = _HeroCopy(centered: !wide);
        const right = _PlatformPreview();

        if (!wide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              left,
              const SizedBox(height: 32),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: right,
                ),
              ),
            ],
          );
        }

        return const Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(flex: 11, child: _HeroCopy(centered: false)),
            SizedBox(width: 40),
            Expanded(flex: 9, child: right),
          ],
        );
      },
    );
  }
}

class _HeroCopy extends StatelessWidget {
  const _HeroCopy({required this.centered});

  final bool centered;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final align = centered ? CrossAxisAlignment.center : CrossAxisAlignment.start;
    final textAlign = centered ? TextAlign.center : TextAlign.left;
    final headlineSize = width >= 940 ? 46.0 : (width >= 600 ? 40.0 : 32.0);

    return Column(
      crossAxisAlignment: align,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerHigh,
            border: Border.all(color: AppColors.outlineVariant),
            borderRadius: BorderRadius.circular(100),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.verified, size: 16, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                'Humane Governance Philosophy',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        RichText(
          textAlign: textAlign,
          text: TextSpan(
            style: Theme.of(context).textTheme.displayLarge?.copyWith(
              fontSize: headlineSize,
              height: 1.12,
              fontWeight: FontWeight.w800,
            ),
            children: const [
              TextSpan(text: 'Centralized Identity.\n'),
              TextSpan(
                text: 'Simplified for Everyone.',
                style: TextStyle(color: AppColors.primary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Text(
            'Secure Single Sign-On, quarantined KYC verification, and multi-device session control. Designed with clarity to eliminate cognitive overload and strengthen enterprise trust.',
            textAlign: textAlign,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: AppColors.onSurfaceVariant,
              fontSize: 15.5,
              height: 1.55,
            ),
          ),
        ),
        const SizedBox(height: 28),
        Wrap(
          alignment: centered ? WrapAlignment.center : WrapAlignment.start,
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton(
              onPressed: () => context.push('/register'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(156, 50),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Get Started'),
                  SizedBox(width: 8),
                  Icon(Icons.arrow_forward, size: 18),
                ],
              ),
            ),
            OutlinedButton(
              onPressed: () => context.push('/login'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(168, 50),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('Sign In to Dashboard'),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Wrap(
          alignment: centered ? WrapAlignment.center : WrapAlignment.start,
          spacing: 16,
          runSpacing: 8,
          children: const [
            _HeroTrustItem(
              icon: Icons.lock_outline,
              label: 'Opaque Token + BFF',
            ),
            _HeroTrustItem(
              icon: Icons.key_outlined,
              label: 'Passkeys & Step-Up MFA',
            ),
            _HeroTrustItem(
              icon: Icons.devices_outlined,
              label: '4-Device Session Cap',
            ),
          ],
        ),
      ],
    );
  }
}

class _HeroTrustItem extends StatelessWidget {
  const _HeroTrustItem({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppColors.primary),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppColors.secondary,
          ),
        ),
      ],
    );
  }
}

class _PlatformPreview extends StatelessWidget {
  const _PlatformPreview();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.surfaceContainerHigh),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: .08),
            blurRadius: 36,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.verified_user_outlined,
                  color: AppColors.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Your identity workspace',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              const StatusPill(label: 'Protected', color: AppColors.success),
            ],
          ),
          const SizedBox(height: 16),
          const Row(
            children: [
              Expanded(
                child: _PreviewMetricPill(label: 'Devices', value: '2 / 4'),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _PreviewMetricPill(label: 'MFA', value: 'Passkey'),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _PreviewMetricPill(label: 'KYC', value: 'AV Clean'),
              ),
            ],
          ),
          const Divider(height: 28, color: AppColors.surfaceContainerHigh),
          for (final entry in const [
            (
              Icons.person_outline,
              'One identity',
              'Encrypted PII & clear profile across tenants.',
            ),
            (
              Icons.key_outlined,
              'Scoped permissions',
              'RBAC + CEL policy enforcement at every API edge.',
            ),
            (
              Icons.devices,
              'Connected devices',
              'Inspect active sessions & revoke anytime.',
            ),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(entry.$1, color: AppColors.primary, size: 19),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.$2,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          entry.$3,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.check_circle_outline,
                    size: 18,
                    color: AppColors.success,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PreviewMetricPill extends StatelessWidget {
  const _PreviewMetricPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.outlineSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppColors.outline,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _HighlightsBar extends StatelessWidget {
  const _HighlightsBar();

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.people_outline, 'CIAM + Workforce', 'Single unified control plane'),
      (Icons.corporate_fare_rounded, 'OIDC & SAML 2.0', 'Google, Apple & enterprise IdP'),
      (Icons.fingerprint, 'Step-Up & Passkeys', 'Biometric WebAuthn + TOTP'),
      (Icons.receipt_long_outlined, 'Signed Audit Logs', 'Tamper-evident governance'),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outlineSubtle),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final cols = box.maxWidth >= 860 ? 4 : (box.maxWidth >= 500 ? 2 : 1);
          const spacing = 16.0;
          final itemWidth = (box.maxWidth - spacing * (cols - 1)) / cols;
          return Wrap(
            spacing: spacing,
            runSpacing: 12,
            children: [
              for (final item in items)
                SizedBox(
                  width: itemWidth,
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(
                          item.$1,
                          size: 18,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.$2,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.onSurface,
                              ),
                            ),
                            Text(
                              item.$3,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.secondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _FeaturesGrid extends StatelessWidget {
  const _FeaturesGrid();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        'Core Capabilities',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.displayMedium,
      ),
      const SizedBox(height: 8),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Text(
          'Everything you need to manage customer and workforce access seamlessly across your organization.',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: AppColors.onSurfaceVariant),
        ),
      ),
      const SizedBox(height: 28),
      LayoutBuilder(
        builder: (context, box) {
          final sso = _FeatureCard(
            title: 'Secure Single Sign-On',
            description:
                'Reduce password fatigue with Google, Apple, and enterprise OIDC/SAML entry points.',
            icon: Icons.login,
            actionLabel: 'Explore Product',
            onAction: () => context.go('/product'),
          );
          final kyc = _FeatureCard(
            title: 'Easy KYC Verification',
            description:
                'A guided upload, AV quarantine scan, and review flow with clear status feedback.',
            icon: Icons.how_to_reg,
            isPrimary: true,
            actionLabel: 'See Solutions',
            onAction: () => context.go('/solutions'),
          );
          final devices = _FeatureCard(
            title: 'Multi-device Control',
            description:
                'Enforce session limits, monitor active devices, and revoke compromised tokens instantly.',
            icon: Icons.devices,
            actionLabel: 'Developer APIs',
            onAction: () => context.go('/developers'),
          );

          if (box.maxWidth >= 900) {
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: sso),
                  const SizedBox(width: 20),
                  Expanded(child: kyc),
                  const SizedBox(width: 20),
                  Expanded(child: devices),
                ],
              ),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              sso,
              const SizedBox(height: 16),
              kyc,
              const SizedBox(height: 16),
              devices,
            ],
          );
        },
      ),
    ],
  );
}

class _FeatureCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final bool isPrimary;
  final String actionLabel;
  final VoidCallback onAction;

  const _FeatureCard({
    required this.title,
    required this.description,
    required this.icon,
    this.isPrimary = false,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isPrimary
            ? AppColors.primaryContainer
            : AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPrimary
              ? AppColors.primaryContainer
              : AppColors.outlineVariant.withValues(alpha: 0.25),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.045),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isPrimary
                      ? Colors.white.withValues(alpha: 0.16)
                      : AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: isPrimary ? Colors.white : AppColors.primary,
                  size: 24,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  color: isPrimary ? Colors.white : AppColors.onSurface,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                description,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: isPrimary
                      ? Colors.white.withValues(alpha: 0.9)
                      : AppColors.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onAction,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    actionLabel,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: isPrimary ? Colors.white : AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: isPrimary ? Colors.white : AppColors.primary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
