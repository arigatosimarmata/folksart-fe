import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/widgets/folksart_ui.dart';

enum PublicInfoSection { product, solutions, developers, pricing }

class PublicTopNavBar extends StatelessWidget {
  const PublicTopNavBar({super.key, required this.currentPath});

  final String currentPath;

  static const _navItems = [
    ('/product', 'Product'),
    ('/solutions', 'Solutions'),
    ('/developers', 'Developers'),
    ('/pricing', 'Pricing'),
  ];

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 860;
    final showCreate = width >= 540;

    return SliverAppBar(
      pinned: true,
      toolbarHeight: 68,
      automaticallyImplyLeading: false,
      backgroundColor: Colors.white.withValues(alpha: 0.96),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1, color: AppColors.surfaceContainerHigh),
      ),
      titleSpacing: width < 700 ? 16 : 24,
      title: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Row(
            children: [
              if (wide) ...[
                FolksartBrandMark(onTap: () => context.go('/')),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final item in _navItems)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                              ),
                              child: AnimatedContainer(
                                duration: AppMotion.duration(
                                  context,
                                  AppMotion.micro,
                                ),
                                curve: AppMotion.standardCurve,
                                decoration: BoxDecoration(
                                  color: currentPath == item.$1
                                      ? AppColors.primary.withValues(
                                          alpha: 0.08,
                                        )
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: TextButton(
                                  onPressed: () => context.go(item.$1),
                                  style: TextButton.styleFrom(
                                    foregroundColor: currentPath == item.$1
                                        ? AppColors.primary
                                        : AppColors.onSurfaceVariant,
                                    backgroundColor: Colors.transparent,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: Text(
                                    item.$2,
                                    style: TextStyle(
                                      fontWeight: currentPath == item.$1
                                          ? FontWeight.w700
                                          : FontWeight.w500,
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
              ] else
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: FolksartBrandMark(onTap: () => context.go('/')),
                    ),
                  ),
                ),
              TextButton(
                onPressed: () => context.go('/login'),
                child: const Text('Sign In'),
              ),
              if (showCreate) ...[
                const SizedBox(width: 6),
                FilledButton(
                  onPressed: () => context.go('/register'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  child: const Text('Create Account'),
                ),
              ],
              if (!wide) ...[
                const SizedBox(width: 4),
                PopupMenuButton<String>(
                  tooltip: 'Navigation menu',
                  icon: const Icon(
                    Icons.menu_rounded,
                    color: AppColors.onSurface,
                  ),
                  onSelected: context.go,
                  itemBuilder: (_) => [
                    for (final item in _navItems)
                      PopupMenuItem(value: item.$1, child: Text(item.$2)),
                    if (!showCreate)
                      const PopupMenuItem(
                        value: '/register',
                        child: Text('Create Account'),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class PublicFooter extends StatelessWidget {
  const PublicFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.surfaceContainerHigh)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 20,
        runSpacing: 14,
        children: [
          const FolksartBrandMark(
            boxedIcon: false,
            iconSize: 19,
            fontSize: 14,
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              TextButton(
                onPressed: () => context.go('/product'),
                child: const Text('Product'),
              ),
              TextButton(
                onPressed: () => context.go('/solutions'),
                child: const Text('Solutions'),
              ),
              TextButton(
                onPressed: () => context.go('/developers'),
                child: const Text('Developers'),
              ),
              TextButton(
                onPressed: () => context.go('/pricing'),
                child: const Text('Pricing'),
              ),
            ],
          ),
          Text(
            '© 2026 Folksart. Humane Governance.',
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: AppColors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class PublicInfoPage extends StatelessWidget {
  const PublicInfoPage({super.key, required this.section});

  final PublicInfoSection section;

  @override
  Widget build(BuildContext context) {
    final routePath = switch (section) {
      PublicInfoSection.product => '/product',
      PublicInfoSection.solutions => '/solutions',
      PublicInfoSection.developers => '/developers',
      PublicInfoSection.pricing => '/pricing',
    };
    final spec = _sectionSpec(section);

    return Scaffold(
      body: Stack(
        children: [
          const FolksartMeshBackground(),
          CustomScrollView(
            slivers: [
              PublicTopNavBar(currentPath: routePath),
              SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: MediaQuery.sizeOf(context).width < 700
                            ? 16
                            : 24,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 36),
                          Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(100),
                                border: Border.all(
                                  color: AppColors.outlineVariant,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    spec.badgeIcon,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    spec.badge,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            spec.title,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.displayMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.onSurface,
                                ),
                          ),
                          const SizedBox(height: 12),
                          Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 660),
                              child: Text(
                                spec.subtitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 15,
                                  height: 1.55,
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 32),
                          if (section == PublicInfoSection.pricing)
                            const _PricingTiersGrid()
                          else ...[
                            _InfoCardsGrid(
                              cards: spec.cards,
                              columns: section == PublicInfoSection.product
                                  ? 2
                                  : 3,
                            ),
                            if (section == PublicInfoSection.developers) ...[
                              const SizedBox(height: 20),
                              const _DeveloperEndpointsCard(),
                            ],
                          ],
                          const SizedBox(height: 32),
                          const _BottomCtaBanner(),
                          const SizedBox(height: 48),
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

class _SectionSpec {
  const _SectionSpec({
    required this.badge,
    required this.badgeIcon,
    required this.title,
    required this.subtitle,
    required this.cards,
  });

  final String badge;
  final IconData badgeIcon;
  final String title;
  final String subtitle;
  final List<_InfoCardSpec> cards;
}

class _InfoCardSpec {
  const _InfoCardSpec({
    required this.icon,
    required this.title,
    required this.description,
    this.tag,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? tag;
}

_SectionSpec _sectionSpec(PublicInfoSection section) => switch (section) {
  PublicInfoSection.product => const _SectionSpec(
    badge: 'Platform Overview',
    badgeIcon: Icons.shield_outlined,
    title: 'Unified CIAM & Workforce IAM',
    subtitle:
        'Manage customer sign-in, multi-device sessions, passkeys, KYC verification, and enterprise governance in one cohesive security suite.',
    cards: [
      _InfoCardSpec(
        icon: Icons.devices_outlined,
        tag: 'CIAM',
        title: 'Customer Sign-In & 4-Device Sessions',
        description:
            'OTP-verified onboarding, Argon2id credentials, and a 4-device active session cap with clear user-controlled device revocation.',
      ),
      _InfoCardSpec(
        icon: Icons.key_outlined,
        tag: 'MFA',
        title: 'Passkeys, TOTP & Step-Up Verification',
        description:
            'WebAuthn biometric passkeys, single-use recovery codes, and Step-Up MFA enforcement before sensitive changes.',
      ),
      _InfoCardSpec(
        icon: Icons.verified_user_outlined,
        tag: 'KYC',
        title: 'Quarantined KYC Document Pipeline',
        description:
            'Signed document uploads routed through antivirus scanning with maker-checker review and transparent status tracking.',
      ),
      _InfoCardSpec(
        icon: Icons.policy_outlined,
        tag: 'IGA',
        title: 'RBAC, CEL Policies & Audit Logs',
        description:
            'Role catalogs, Segregation of Duties (SoD), JIT access approvals, access certifications, and tamper-evident audit trails.',
      ),
    ],
  ),
  PublicInfoSection.solutions => const _SectionSpec(
    badge: 'Solutions',
    badgeIcon: Icons.layers_outlined,
    title: 'Identity Built for Every Team',
    subtitle:
        'Tailored workflows for consumer digital platforms, multi-tenant workforce teams, and compliance-first operations.',
    cards: [
      _InfoCardSpec(
        icon: Icons.smartphone_outlined,
        tag: 'Consumer & Fintech',
        title: 'High-Trust Customer Onboarding',
        description:
            'Anti-enumeration sign-up, instant KYC status visibility, cooling-off guards on contact changes, and safe account closure checks.',
      ),
      _InfoCardSpec(
        icon: Icons.corporate_fare_rounded,
        tag: 'Workforce IAM',
        title: 'Enterprise OIDC & SAML SSO',
        description:
            'Connect Google, Apple, or company IdPs with SCIM provisioning, tenant isolation, and zero-trust session policies.',
      ),
      _InfoCardSpec(
        icon: Icons.gpp_good_outlined,
        tag: 'Governance & Risk',
        title: 'Audit-Ready Access Controls',
        description:
            'Enforce maker-checker recovery approvals, timed JIT role elevation, and periodic entitlement reviews out of the box.',
      ),
    ],
  ),
  PublicInfoSection.developers => const _SectionSpec(
    badge: 'Developer Experience',
    badgeIcon: Icons.code_rounded,
    title: 'Clean APIs & Secure BFF Pattern',
    subtitle:
        'Built around opaque phantom tokens, HttpOnly BFF sessions, idempotency keys, and predictable REST contracts.',
    cards: [
      _InfoCardSpec(
        icon: Icons.http_rounded,
        tag: 'BFF Architecture',
        title: 'Zero Tokens in Browser Storage',
        description:
            'The Web BFF keeps opaque access & refresh tokens server-side and protects mutations with HttpOnly cookies and Origin checks.',
      ),
      _InfoCardSpec(
        icon: Icons.lock_clock_outlined,
        tag: 'Reliability',
        title: 'Step-Up & Idempotent Mutations',
        description:
            'Built-in Idempotency-Key replay safety, 429 Retry-After handling, and 24-hour cooling-off enforcement after contact changes.',
      ),
      _InfoCardSpec(
        icon: Icons.hub_outlined,
        tag: 'Federation',
        title: 'OIDC, SAML & SCIM 2.0 Ready',
        description:
            'Configure per-tenant identity providers and SCIM user sync without altering application authentication code.',
      ),
    ],
  ),
  PublicInfoSection.pricing => const _SectionSpec(
    badge: 'Simple Plans',
    badgeIcon: Icons.payments_outlined,
    title: 'Predictable Pricing as You Scale',
    subtitle:
        'Start free while validating your authentication flows, then scale smoothly into full workforce governance.',
    cards: [],
  ),
};

class _InfoCardsGrid extends StatelessWidget {
  const _InfoCardsGrid({required this.cards, required this.columns});

  final List<_InfoCardSpec> cards;
  final int columns;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final colCount = box.maxWidth >= 900
            ? columns
            : (box.maxWidth >= 600 ? 2 : 1);
        const spacing = 18.0;
        final itemWidth = (box.maxWidth - spacing * (colCount - 1)) / colCount;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final card in cards)
              SizedBox(
                width: itemWidth,
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.outlineSubtle),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.onSurface.withValues(alpha: 0.03),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              card.icon,
                              size: 20,
                              color: AppColors.primary,
                            ),
                          ),
                          const Spacer(),
                          if (card.tag != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(100),
                              ),
                              child: Text(
                                card.tag!,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        card.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        card.description,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.5,
                          color: AppColors.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _DeveloperEndpointsCard extends StatelessWidget {
  const _DeveloperEndpointsCard();

  @override
  Widget build(BuildContext context) {
    const routes = [
      ('POST', '/api/v1/auth/login', 'Opaque session & device-bound login'),
      ('GET', '/api/v1/auth/me', 'Decrypted profile, KYC & active scopes'),
      (
        'POST',
        '/api/v1/auth/contact/change/request',
        'Password + MFA verified OTP contact update',
      ),
      (
        'GET',
        '/api/v1/auth/sso/{provider}/authorize',
        'Tenant OIDC / SAML IdP initiation',
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF141B2B),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.terminal_rounded, size: 18, color: Color(0xFF93C5FD)),
              SizedBox(width: 8),
              Text(
                'Core API Quick Reference',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (final route in routes)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2563EB).withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      route.$1,
                      style: const TextStyle(
                        color: Color(0xFF93C5FD),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    route.$2,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '— ${route.$3}',
                    style: const TextStyle(
                      color: Color(0xFFCBD5E1),
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PricingTiersGrid extends StatelessWidget {
  const _PricingTiersGrid();

  @override
  Widget build(BuildContext context) {
    final tiers = [
      (
        name: 'Starter',
        price: 'Free',
        cadence: 'Up to 1,000 MAU',
        highlight: false,
        features: [
          'Customer CIAM sign-in & OTP',
          '4-device session management',
          'TOTP & WebAuthn Passkeys',
          'Standard audit logging',
        ],
        cta: 'Start Free',
        route: '/register',
      ),
      (
        name: 'Growth',
        price: '\$199',
        cadence: 'per month · up to 25k MAU',
        highlight: true,
        features: [
          'Everything in Starter',
          'Google, Apple & Company SSO',
          'Quarantined KYC + AV scanning',
          'RBAC, SoD rules & JIT approvals',
        ],
        cta: 'Create Account',
        route: '/register',
      ),
      (
        name: 'Enterprise',
        price: 'Custom',
        cadence: 'Dedicated cluster & SLA',
        highlight: false,
        features: [
          'Multi-tenant isolation & kill-switch',
          'SCIM 2.0 & SAML federation',
          'Maker-checker dual control',
          'Signed compliance audit exports',
        ],
        cta: 'Sign In to Portal',
        route: '/login',
      ),
    ];

    return LayoutBuilder(
      builder: (context, box) {
        final colCount = box.maxWidth >= 900 ? 3 : 1;
        const spacing = 18.0;
        final itemWidth = (box.maxWidth - spacing * (colCount - 1)) / colCount;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final tier in tiers)
              SizedBox(
                width: itemWidth,
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: tier.highlight
                          ? AppColors.primary
                          : AppColors.outlineSubtle,
                      width: tier.highlight ? 2 : 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(
                          alpha: tier.highlight ? 0.08 : 0.025,
                        ),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            tier.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.onSurface,
                            ),
                          ),
                          const Spacer(),
                          if (tier.highlight)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(100),
                              ),
                              child: const Text(
                                'Popular',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        tier.price,
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: AppColors.onSurface,
                        ),
                      ),
                      Text(
                        tier.cadence,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.secondary,
                        ),
                      ),
                      const Divider(height: 28),
                      for (final feat in tier.features)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_circle_outline,
                                size: 17,
                                color: AppColors.success,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  feat,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 12),
                      if (tier.highlight)
                        FilledButton(
                          onPressed: () => context.go(tier.route),
                          child: Text(tier.cta),
                        )
                      else
                        OutlinedButton(
                          onPressed: () => context.go(tier.route),
                          child: Text(tier.cta),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _BottomCtaBanner extends StatelessWidget {
  const _BottomCtaBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.surfaceContainerHigh),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 14,
        children: [
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ready to explore FolksArt IAM?',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.onSurface,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Create an account or sign in to test live sessions, KYC, and security controls.',
                style: TextStyle(fontSize: 13.5, color: AppColors.secondary),
              ),
            ],
          ),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => context.go('/login'),
                child: const Text('Sign In'),
              ),
              FilledButton(
                onPressed: () => context.go('/register'),
                child: const Text('Create Account'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
