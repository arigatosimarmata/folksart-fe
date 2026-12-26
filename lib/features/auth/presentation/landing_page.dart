import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/widgets/folksart_ui.dart';
import 'public_info_page.dart';

const _navyDeep = Color(0xFF0F2451);

class LandingPage extends StatefulWidget {
  const LandingPage({super.key});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  final _scrollController = ScrollController();
  final _sectionKeys = List.generate(5, (_) => GlobalKey());
  final ValueNotifier<double> _scrollProgress = ValueNotifier(0);
  final ValueNotifier<int> _activeChapter = ValueNotifier(0);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final max = pos.maxScrollExtent;
    final nextProgress = max > 0 ? (pos.pixels / max).clamp(0.0, 1.0) : 0.0;
    if ((nextProgress - _scrollProgress.value).abs() > 0.002) {
      _scrollProgress.value = nextProgress;
    }

    final viewportMid = MediaQuery.sizeOf(context).height * 0.42;
    var bestIndex = 0;
    var bestDistance = double.infinity;
    for (var i = 0; i < _sectionKeys.length; i++) {
      final ctx = _sectionKeys[i].currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject();
      if (box is! RenderBox || !box.hasSize) continue;
      final top = box.localToGlobal(Offset.zero).dy;
      final center = top + box.size.height * 0.3;
      final distance = (center - viewportMid).abs();
      if (distance < bestDistance) {
        bestDistance = distance;
        bestIndex = i;
      }
    }
    if (_activeChapter.value != bestIndex) {
      _activeChapter.value = bestIndex;
    }
  }

  Future<void> _jumpToChapter(int index) async {
    final targetContext = _sectionKeys[index].currentContext;
    if (targetContext == null) return;
    final duration = AppMotion.duration(
      context,
      const Duration(milliseconds: 420),
    );
    await Scrollable.ensureVisible(
      targetContext,
      duration: duration,
      curve: AppMotion.standardCurve,
      alignment: index == 0 ? 0.0 : 0.08,
    );
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _scrollProgress.dispose();
    _activeChapter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isWide = size.width >= 960;
    final showRail = size.width >= 1120;
    final narrow = size.width < 700;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const FolksartMeshBackground(),
          CustomScrollView(
            controller: _scrollController,
            slivers: [
              const PublicTopNavBar(currentPath: '/'),
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    KeyedSubtree(
                      key: _sectionKeys[0],
                      child: _EditorialHeroStage(
                        onExploreFlow: () => _jumpToChapter(1),
                      ),
                    ),
                    _ChaptersOpenerBand(
                      onJumpToChapter: _jumpToChapter,
                    ),
                    _EditorialChapter(
                      sectionKey: _sectionKeys[1],
                      controller: _scrollController,
                      number: '01',
                      eyebrow: 'SINGLE SIGN-ON & BFF',
                      title: 'Authenticate',
                      subtitle:
                          'Frictionless access without exposing tokens to the browser.',
                      narrative:
                          'Connect customer Google and Apple sign-in alongside enterprise OIDC and SAML providers. Every session runs behind a same-origin BFF using opaque HttpOnly cookies and WebAuthn passkeys.',
                      highlights: const [
                        'Google / Apple / OIDC',
                        'SAML 2.0 Enterprise',
                        'Opaque BFF Cookie',
                        'Passkeys & TOTP',
                      ],
                      ctaLabel: 'Explore Product',
                      onCtaTap: () => context.go('/product'),
                      visualFirst: false,
                      visual: const _AuthenticateVisualCard(),
                    ),
                    _EditorialChapter(
                      sectionKey: _sectionKeys[2],
                      controller: _scrollController,
                      number: '02',
                      eyebrow: 'ENCRYPTED KYC PIPELINE',
                      title: 'Verify',
                      subtitle:
                          'Structured identity proofing with automated quarantine scanning.',
                      narrative:
                          'Collect KTP/NIK biodata with explicit consent, encrypt fields at rest with KMS envelope keys, and stream uploaded files through ClamAV quarantine before compliance review.',
                      highlights: const [
                        'NIK 16-Digit Check',
                        'KMS Envelope Encryption',
                        'ClamAV Quarantine Scan',
                        '8 Document Types',
                      ],
                      ctaLabel: 'See Solutions',
                      onCtaTap: () => context.go('/solutions'),
                      visualFirst: true,
                      visual: const _VerifyVisualCard(),
                    ),
                    _EditorialChapter(
                      sectionKey: _sectionKeys[3],
                      controller: _scrollController,
                      number: '03',
                      eyebrow: 'POLICY & MAKER-CHECKER',
                      title: 'Govern',
                      subtitle:
                          'Enforce least privilege, SoD rules, and dual-control approvals.',
                      narrative:
                          'Combine scoped RBAC with dynamic CEL policy evaluation at every API edge. Escalate high-risk verifications and privileged grants to a second checker guarded by fresh Step-Up MFA.',
                      highlights: const [
                        'RBAC + CEL Policies',
                        'Separation of Duties',
                        'L1 + 2nd Checker',
                        'Step-Up MFA < 5m',
                      ],
                      ctaLabel: 'Developer APIs',
                      onCtaTap: () => context.go('/developers'),
                      visualFirst: false,
                      visual: const _GovernVisualCard(),
                    ),
                    _EditorialChapter(
                      sectionKey: _sectionKeys[4],
                      controller: _scrollController,
                      number: '04',
                      eyebrow: 'SESSIONS & AUDITABILITY',
                      title: 'Control',
                      subtitle:
                          'Instant device visibility backed by tamper-evident logs.',
                      narrative:
                          'Track every active session across devices with a strict concurrency cap, revoke suspicious access immediately, and verify platform history using SHA-256 signed audit trails.',
                      highlights: const [
                        '4-Device Session Cap',
                        'Instant Token Revoke',
                        'SHA-256 Signed Audit',
                        'Tenant Kill-Switch',
                      ],
                      ctaLabel: 'View Pricing',
                      onCtaTap: () => context.go('/pricing'),
                      visualFirst: true,
                      visual: const _ControlVisualCard(),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        narrow ? 16 : 24,
                        narrow ? 28 : 48,
                        narrow ? 16 : 24,
                        narrow ? 36 : 56,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1160),
                          child: const _ClosingCtaBand(),
                        ),
                      ),
                    ),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1160),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: narrow ? 16 : 24,
                          ),
                          child: const PublicFooter(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // Signature thin left vertical brand edge strip (desktop)
          if (isWide)
            const Positioned(
              left: 0,
              top: 68,
              bottom: 0,
              width: 6,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        _navyDeep,
                        AppColors.primary,
                        AppColors.primaryContainer,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          // Subtle 2px scroll progress indicator below the pinned navbar
          Positioned(
            left: 0,
            right: 0,
            top: 68,
            height: 2.5,
            child: IgnorePointer(
              child: ValueListenableBuilder<double>(
                valueListenable: _scrollProgress,
                builder: (context, progress, _) => Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: progress <= 0 ? 0.001 : progress,
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            _navyDeep,
                            AppColors.primary,
                            AppColors.primaryContainer,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Floating right chapter rail dock on wide viewports
          if (showRail)
            Positioned(
              right: 20,
              top: 0,
              bottom: 0,
              child: Center(
                child: ValueListenableBuilder<int>(
                  valueListenable: _activeChapter,
                  builder: (context, active, _) => _FloatingChapterRail(
                    activeIndex: active,
                    onSelect: _jumpToChapter,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FloatingChapterRail extends StatelessWidget {
  const _FloatingChapterRail({
    required this.activeIndex,
    required this.onSelect,
  });

  final int activeIndex;
  final ValueChanged<int> onSelect;

  static const _labels = ['00', '01', '02', '03', '04'];
  static const _tooltips = [
    'Overview',
    'Authenticate',
    'Verify',
    'Govern',
    'Control',
  ];

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.duration(context, AppMotion.micro);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: AppColors.outlineSubtle),
        boxShadow: [
          BoxShadow(
            color: AppColors.onSurface.withValues(alpha: 0.07),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < _labels.length; i++) ...[
            Tooltip(
              message: _tooltips[i],
              preferBelow: false,
              child: InkWell(
                borderRadius: BorderRadius.circular(100),
                onTap: () => onSelect(i),
                child: AnimatedContainer(
                  duration: duration,
                  curve: AppMotion.standardCurve,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: activeIndex == i
                        ? AppColors.primary
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Text(
                    _labels[i],
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: activeIndex == i
                          ? Colors.white
                          : AppColors.secondary,
                    ),
                  ),
                ),
              ),
            ),
            if (i < _labels.length - 1) const SizedBox(height: 4),
          ],
        ],
      ),
    );
  }
}

class _EditorialHeroStage extends StatelessWidget {
  const _EditorialHeroStage({required this.onExploreFlow});

  final VoidCallback onExploreFlow;

  @override
  Widget build(BuildContext context) {
    final viewportHeight = MediaQuery.sizeOf(context).height;
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 960;
        final narrow = box.maxWidth < 700;

        if (!wide) {
          return Container(
            color: Colors.white,
            padding: EdgeInsets.fromLTRB(
              narrow ? 16 : 32,
              narrow ? 28 : 44,
              narrow ? 16 : 32,
              narrow ? 32 : 48,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _HeroEditorialCopy(
                  compact: narrow,
                  onExploreFlow: onExploreFlow,
                ),
                const SizedBox(height: 32),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [_navyDeep, AppColors.primary],
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: const _WorkspaceShowcaseCard(),
                ),
              ],
            ),
          );
        }

        final minHeroHeight = math.max(600.0, math.min(760.0, viewportHeight - 68));
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(
              bottom: BorderSide(color: AppColors.surfaceContainerHigh),
            ),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeroHeight),
            child: Stack(
              children: [
                // Right asymmetric geometric cobalt canvas (~34% width)
                const Positioned.fill(
                  child: Row(
                    children: [
                      Expanded(flex: 66, child: SizedBox.shrink()),
                      Expanded(flex: 34, child: _RightCanvasPanel()),
                    ],
                  ),
                ),
                // Foreground editorial copy + overlapping showcase bridging the split
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1220),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(48, 52, 48, 56),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            flex: 56,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 40),
                              child: _HeroEditorialCopy(
                                compact: false,
                                onExploreFlow: onExploreFlow,
                              ),
                            ),
                          ),
                          const Expanded(
                            flex: 44,
                            child: _WorkspaceShowcaseCard(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RightCanvasPanel extends StatelessWidget {
  const _RightCanvasPanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_navyDeep, AppColors.primary, AppColors.primaryContainer],
        ),
      ),
      child: CustomPaint(
        painter: _EditorialGridPainter(),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _EditorialGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.065)
      ..strokeWidth = 1;
    const step = 40.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: 0.14),
          Colors.transparent,
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.72, size.height * 0.22),
          radius: size.width * 0.85,
        ),
      );
    canvas.drawRect(Offset.zero & size, glow);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _HeroEditorialCopy extends StatelessWidget {
  const _HeroEditorialCopy({
    required this.compact,
    required this.onExploreFlow,
  });

  final bool compact;
  final VoidCallback onExploreFlow;

  @override
  Widget build(BuildContext context) {
    final headlineSize = compact ? 34.0 : 54.0;
    final subheadSize = compact ? 18.0 : 22.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: AppColors.surfaceContainerHigh),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.verified, size: 15, color: AppColors.primary),
              SizedBox(width: 7),
              Flexible(
                child: Text(
                  'Unified CIAM & Workforce IAM',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        RichText(
          text: TextSpan(
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: headlineSize,
              height: 1.08,
              fontWeight: FontWeight.w800,
              letterSpacing: compact ? -0.6 : -1.2,
              color: AppColors.onSurface,
            ),
            children: const [
              TextSpan(text: 'The shortcut to\n'),
              TextSpan(
                text: 'trusted identity.',
                style: TextStyle(color: AppColors.primary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Text(
            'Centralize customer sign-in, encrypted KYC, and zero-trust governance in one platform.',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: subheadSize,
              height: 1.35,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryContainer,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Container(
          constraints: const BoxConstraints(maxWidth: 480),
          padding: const EdgeInsets.only(left: 16),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: AppColors.primary.withValues(alpha: 0.35),
                width: 3,
              ),
            ),
          ),
          child: const Text(
            'Opaque HttpOnly BFF sessions, biometric passkeys, ClamAV-scanned KYC vaults, and policy-backed approvals engineered for clarity without cognitive overload.',
            style: TextStyle(
              fontSize: 14.5,
              height: 1.65,
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 30),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton(
              onPressed: () => context.push('/register'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                minimumSize: const Size(158, 50),
                padding: const EdgeInsets.symmetric(horizontal: 22),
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
        const SizedBox(height: 16),
        TextButton.icon(
          onPressed: onExploreFlow,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            foregroundColor: AppColors.secondary,
          ),
          icon: const Icon(Icons.south_rounded, size: 16),
          label: const Text(
            'Explore the 4-step flow',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _WorkspaceShowcaseCard extends StatefulWidget {
  const _WorkspaceShowcaseCard();

  @override
  State<_WorkspaceShowcaseCard> createState() => _WorkspaceShowcaseCardState();
}

class _WorkspaceShowcaseCardState extends State<_WorkspaceShowcaseCard> {
  int _tab = 0;

  static const _tabs = ['Customer', 'Workforce', 'Audit'];

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.duration(context, AppMotion.micro);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.surfaceContainerHigh),
        boxShadow: [
          BoxShadow(
            color: _navyDeep.withValues(alpha: 0.16),
            blurRadius: 42,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.10),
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const StatusPill(label: 'Protected', color: AppColors.success),
            ],
          ),
          const SizedBox(height: 16),
          // Interactive switcher tabs echoing Spruce Rapid's live prototype frame
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.outlineSubtle),
            ),
            child: Row(
              children: [
                for (var i = 0; i < _tabs.length; i++)
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(7),
                      onTap: () => setState(() => _tab = i),
                      child: AnimatedContainer(
                        duration: duration,
                        curve: AppMotion.standardCurve,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _tab == i
                              ? Colors.white
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(7),
                          boxShadow: _tab == i
                              ? [
                                  BoxShadow(
                                    color: AppColors.onSurface.withValues(
                                      alpha: 0.06,
                                    ),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          _tabs[i],
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: _tab == i
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: _tab == i
                                ? AppColors.primary
                                : AppColors.secondary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SmoothSwitcher(
            alignment: Alignment.topCenter,
            child: KeyedSubtree(
              key: ValueKey('showcase-tab-$_tab'),
              child: switch (_tab) {
                0 => const _ShowcasePane(
                  metrics: [
                    ('Devices', '2 / 4'),
                    ('MFA', 'Passkey'),
                    ('KYC', 'AV Clean'),
                  ],
                  rows: [
                    (
                      Icons.badge_outlined,
                      'Encrypted KTP / NIK',
                      'KMS envelope key with explicit consent.',
                    ),
                    (
                      Icons.login_rounded,
                      'One-click SSO Entry',
                      'Google, Apple & opaque BFF session cookie.',
                    ),
                    (
                      Icons.devices_rounded,
                      'Device Session Guard',
                      'Inspect live browsers and revoke anytime.',
                    ),
                  ],
                ),
                1 => const _ShowcasePane(
                  metrics: [
                    ('RBAC', 'Scoped'),
                    ('SoD', '0 Alerts'),
                    ('Checker', 'L1 + L2'),
                  ],
                  rows: [
                    (
                      Icons.fact_check_outlined,
                      'KYC Reviewer Queue',
                      'Filter submissions and decrypt on demand.',
                    ),
                    (
                      Icons.rule_rounded,
                      'CEL Policy Engine',
                      'Allow or deny access dynamically per edge.',
                    ),
                    (
                      Icons.security_rounded,
                      'Step-Up MFA Gate',
                      'Mandatory fresh verification under 5 min.',
                    ),
                  ],
                ),
                _ => const _ShowcasePane(
                  metrics: [
                    ('Hash', 'SHA-256'),
                    ('Trace', 'Req-ID'),
                    ('Tenant', 'Isolated'),
                  ],
                  rows: [
                    (
                      Icons.history_edu_outlined,
                      'Signed Audit Trail',
                      'Tamper-evident record for every mutation.',
                    ),
                    (
                      Icons.route_rounded,
                      'End-to-End Trace ID',
                      'Correlated across Web, BFF, APISIX & BE.',
                    ),
                    (
                      Icons.power_settings_new_rounded,
                      'Tenant Kill-Switch',
                      'Halt compromised access instantly.',
                    ),
                  ],
                ),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ShowcasePane extends StatelessWidget {
  const _ShowcasePane({required this.metrics, required this.rows});

  final List<(String, String)> metrics;
  final List<(IconData, String, String)> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (var i = 0; i < metrics.length; i++) ...[
              Expanded(
                child: _PreviewMetricPill(
                  label: metrics[i].$1,
                  value: metrics[i].$2,
                ),
              ),
              if (i < metrics.length - 1) const SizedBox(width: 8),
            ],
          ],
        ),
        const Divider(height: 26, color: AppColors.surfaceContainerHigh),
        for (var i = 0; i < rows.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == rows.length - 1 ? 0 : 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(rows[i].$1, color: AppColors.primary, size: 18),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rows[i].$2,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        rows[i].$3,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.check_circle_outline,
                  size: 17,
                  color: AppColors.success,
                ),
              ],
            ),
          ),
      ],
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
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: AppColors.outline,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChaptersOpenerBand extends StatelessWidget {
  const _ChaptersOpenerBand({required this.onJumpToChapter});

  final ValueChanged<int> onJumpToChapter;

  static const _items = [
    (1, '01', 'Authenticate'),
    (2, '02', 'Verify'),
    (3, '03', 'Govern'),
    (4, '04', 'Control'),
  ];

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 700;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        narrow ? 16 : 24,
        narrow ? 44 : 72,
        narrow ? 16 : 24,
        narrow ? 12 : 24,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1160),
          child: Column(
            children: [
              const Text(
                'Core Capabilities',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: const Text(
                  'Four structured pillars guiding every identity from first sign-in through compliance review and ongoing device control.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.6,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final item in _items)
                    ActionChip(
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AppColors.outlineSubtle),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(100),
                      ),
                      avatar: Text(
                        item.$2,
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                      label: Text(
                        item.$3,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.onSurface,
                        ),
                      ),
                      onPressed: () => onJumpToChapter(item.$1),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditorialChapter extends StatelessWidget {
  const _EditorialChapter({
    required this.sectionKey,
    required this.controller,
    required this.number,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.narrative,
    required this.highlights,
    required this.ctaLabel,
    required this.onCtaTap,
    required this.visualFirst,
    required this.visual,
  });

  final GlobalKey sectionKey;
  final ScrollController controller;
  final String number;
  final String eyebrow;
  final String title;
  final String subtitle;
  final String narrative;
  final List<String> highlights;
  final String ctaLabel;
  final VoidCallback onCtaTap;
  final bool visualFirst;
  final Widget visual;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 700;

    return _ScrollRevealChapter(
      key: sectionKey,
      controller: controller,
      child: ClipRect(
        child: Stack(
          children: [
            // Colossal watermark numeral inspired by Spruce Rapid's 01-04 day anchors
            Positioned(
              top: narrow ? -10 : -24,
              left: visualFirst ? null : (narrow ? 12 : 36),
              right: visualFirst ? (narrow ? 12 : 36) : null,
              child: IgnorePointer(
                child: Text(
                  number,
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: narrow ? 120 : 210,
                    fontWeight: FontWeight.w800,
                    height: 0.9,
                    letterSpacing: -6,
                    color: AppColors.onSurface.withValues(alpha: 0.048),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: narrow ? 16 : 24,
                vertical: narrow ? 36 : 64,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1160),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final wide = box.maxWidth >= 880;
                      final copy = _ChapterCopy(
                        number: number,
                        eyebrow: eyebrow,
                        title: title,
                        subtitle: subtitle,
                        narrative: narrative,
                        highlights: highlights,
                        ctaLabel: ctaLabel,
                        onCtaTap: onCtaTap,
                        compact: narrow,
                      );

                      if (!wide) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            copy,
                            const SizedBox(height: 24),
                            visual,
                          ],
                        );
                      }

                      final children = visualFirst
                          ? [
                              Expanded(flex: 10, child: visual),
                              const SizedBox(width: 48),
                              Expanded(flex: 11, child: copy),
                            ]
                          : [
                              Expanded(flex: 11, child: copy),
                              const SizedBox(width: 48),
                              Expanded(flex: 10, child: visual),
                            ];

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: children,
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScrollRevealChapter extends StatefulWidget {
  const _ScrollRevealChapter({
    super.key,
    required this.controller,
    required this.child,
  });

  final ScrollController controller;
  final Widget child;

  @override
  State<_ScrollRevealChapter> createState() => _ScrollRevealChapterState();
}

class _ScrollRevealChapterState extends State<_ScrollRevealChapter> {
  double _reveal = 1.0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_recompute);
  }

  @override
  void didUpdateWidget(covariant _ScrollRevealChapter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_recompute);
      widget.controller.addListener(_recompute);
    }
  }

  void _recompute() {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    if (!widget.controller.hasClients || widget.controller.position.pixels <= 1) {
      if (_reveal != 1.0) setState(() => _reveal = 1.0);
      return;
    }
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final viewportHeight = MediaQuery.sizeOf(context).height;
    final top = box.localToGlobal(Offset.zero).dy;
    final progress = ((viewportHeight - top) / (viewportHeight * 0.45)).clamp(
      0.0,
      1.0,
    );
    final curved = AppMotion.standardCurve.transform(progress);
    if ((curved - _reveal).abs() > 0.015) {
      setState(() => _reveal = curved);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_recompute);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    final opacity = 0.82 + 0.18 * _reveal;
    final scale = 0.97 + 0.03 * _reveal;
    return Opacity(
      opacity: opacity,
      child: Transform.scale(scale: scale, child: widget.child),
    );
  }
}

class _ChapterCopy extends StatelessWidget {
  const _ChapterCopy({
    required this.number,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.narrative,
    required this.highlights,
    required this.ctaLabel,
    required this.onCtaTap,
    required this.compact,
  });

  final String number;
  final String eyebrow;
  final String title;
  final String subtitle;
  final String narrative;
  final List<String> highlights;
  final String ctaLabel;
  final VoidCallback onCtaTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                number,
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                eyebrow,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                  color: AppColors.secondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          title,
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: compact ? 30 : 44,
            fontWeight: FontWeight.w800,
            height: 1.08,
            letterSpacing: -0.9,
            color: AppColors.onSurface,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          subtitle,
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: compact ? 16.5 : 19.5,
            fontWeight: FontWeight.w600,
            height: 1.38,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 20),
        // Signature 4px left-bordered editorial narrative block
        Container(
          padding: const EdgeInsets.only(left: 20),
          decoration: const BoxDecoration(
            border: Border(
              left: BorderSide(color: AppColors.primary, width: 4),
            ),
          ),
          child: Text(
            narrative,
            style: const TextStyle(
              fontSize: 14.5,
              height: 1.7,
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in highlights)
              StatusPill(label: item, color: AppColors.primary),
          ],
        ),
        const SizedBox(height: 22),
        TextButton(
          onPressed: onCtaTap,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.primary,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                ctaLabel,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.arrow_forward_rounded, size: 17),
            ],
          ),
        ),
      ],
    );
  }
}

class _ChapterVisualShell extends StatelessWidget {
  const _ChapterVisualShell({
    required this.headerIcon,
    required this.headerTitle,
    required this.badgeLabel,
    required this.badgeColor,
    required this.child,
  });

  final IconData headerIcon;
  final String headerTitle;
  final String badgeLabel;
  final Color badgeColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return InteractiveSurface(
      padding: const EdgeInsets.all(22),
      borderRadius: BorderRadius.circular(18),
      borderColor: AppColors.surfaceContainerHigh,
      hoverBorderColor: AppColors.primary.withValues(alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(headerIcon, size: 18, color: AppColors.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  headerTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              StatusPill(label: badgeLabel, color: badgeColor),
            ],
          ),
          const Divider(height: 26, color: AppColors.surfaceContainerHigh),
          child,
        ],
      ),
    );
  }
}

class _AuthenticateVisualCard extends StatelessWidget {
  const _AuthenticateVisualCard();

  @override
  Widget build(BuildContext context) {
    return const _ChapterVisualShell(
      headerIcon: Icons.shield_outlined,
      headerTitle: 'Identity Entry Points',
      badgeLabel: 'BFF Active',
      badgeColor: AppColors.success,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _VisualRow(
            icon: Icons.g_mobiledata_rounded,
            title: 'Google OIDC',
            subtitle: 'Authorization Code + PKCE discovery flow',
            trailing: 'Ready',
            trailingColor: AppColors.success,
          ),
          SizedBox(height: 10),
          _VisualRow(
            icon: Icons.apple,
            title: 'Apple Sign-In',
            subtitle: 'Privacy-preserving federated identity',
            trailing: 'Ready',
            trailingColor: AppColors.info,
          ),
          SizedBox(height: 10),
          _VisualRow(
            icon: Icons.corporate_fare_rounded,
            title: 'Company SSO (OIDC / SAML)',
            subtitle: 'Tenant-scoped workforce authentication',
            trailing: 'Enforced',
            trailingColor: AppColors.primary,
          ),
          SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              StatusPill(
                label: '__Host-folksart_session',
                color: AppColors.secondary,
                icon: Icons.cookie_outlined,
              ),
              StatusPill(
                label: 'WebAuthn Passkey',
                color: AppColors.primary,
                icon: Icons.fingerprint,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VerifyVisualCard extends StatelessWidget {
  const _VerifyVisualCard();

  static const _docTypes = [
    'KTP',
    'PASSPORT',
    'SELFIE',
    'SELFIE_WITH_KTP',
    'NPWP',
    'SIM',
    'KK',
    'OTHER',
  ];

  @override
  Widget build(BuildContext context) {
    return _ChapterVisualShell(
      headerIcon: Icons.document_scanner_outlined,
      headerTitle: 'KYC Verification Pipeline',
      badgeLabel: 'ClamAV',
      badgeColor: AppColors.success,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _VisualRow(
            icon: Icons.lock_outline,
            title: '1. KTP / NIK Biodata',
            subtitle: 'Consent logged · KMS envelope encrypted',
            trailing: 'Encrypted',
            trailingColor: AppColors.primary,
          ),
          const SizedBox(height: 10),
          const _VisualRow(
            icon: Icons.coronavirus_outlined,
            title: '2. Quarantine AV Scan',
            subtitle: 'Binary upload checked before promotion',
            trailing: 'Clean',
            trailingColor: AppColors.success,
          ),
          const SizedBox(height: 10),
          const _VisualRow(
            icon: Icons.fact_check_outlined,
            title: '3. Compliance Vault',
            subtitle: 'Signed 60s download URLs for reviewers',
            trailing: 'Queued',
            trailingColor: AppColors.warning,
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final doc in _docTypes)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.outlineSubtle),
                  ),
                  child: Text(
                    doc,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.secondary,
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

class _GovernVisualCard extends StatelessWidget {
  const _GovernVisualCard();

  @override
  Widget build(BuildContext context) {
    return _ChapterVisualShell(
      headerIcon: Icons.policy_outlined,
      headerTitle: 'Access & Policy Guard',
      badgeLabel: 'Zero-Trust',
      badgeColor: AppColors.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _navyDeep,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CEL POLICY EVALUATION',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: Color(0xFF93C5FD),
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'actor.mfa_age < 300s\n&& actor.id != submission.l1_reviewer',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    height: 1.5,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const _VisualRow(
            icon: Icons.compare_arrows_rounded,
            title: 'SoD Conflict Check',
            subtitle: 'Maker cannot approve their own request',
            trailing: '0 Conflicts',
            trailingColor: AppColors.success,
          ),
          const SizedBox(height: 10),
          const _VisualRow(
            icon: Icons.verified_outlined,
            title: '2nd Checker Escalation',
            subtitle: 'High-risk KYC gated by fresh Step-Up MFA',
            trailing: 'ALLOW',
            trailingColor: AppColors.success,
          ),
        ],
      ),
    );
  }
}

class _ControlVisualCard extends StatelessWidget {
  const _ControlVisualCard();

  @override
  Widget build(BuildContext context) {
    return const _ChapterVisualShell(
      headerIcon: Icons.devices_other_rounded,
      headerTitle: 'Sessions & Signed Audit',
      badgeLabel: 'Live',
      badgeColor: AppColors.info,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _VisualRow(
            icon: Icons.laptop_mac_rounded,
            title: 'MacBook Pro · Chrome',
            subtitle: 'Current session · Opaque device bound',
            trailing: 'Active',
            trailingColor: AppColors.success,
          ),
          SizedBox(height: 10),
          _VisualRow(
            icon: Icons.smartphone_rounded,
            title: 'iPhone · Safari',
            subtitle: 'Passkey verified · Revocable in 1 tap',
            trailing: 'Revoke',
            trailingColor: AppColors.error,
          ),
          SizedBox(height: 12),
          _VisualRow(
            icon: Icons.receipt_long_outlined,
            title: 'Audit Chain · SHA-256',
            subtitle: 'req: 01a26f3b · X-Request-Id preserved',
            trailing: 'Signed',
            trailingColor: AppColors.primary,
          ),
        ],
      ),
    );
  }
}

class _VisualRow extends StatelessWidget {
  const _VisualRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.trailingColor,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String trailing;
  final Color trailingColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: AppColors.outlineSubtle),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19, color: AppColors.primary),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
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
          StatusPill(label: trailing, color: trailingColor),
        ],
      ),
    );
  }
}

class _ClosingCtaBand extends StatelessWidget {
  const _ClosingCtaBand();

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 760;

    final copy = Column(
      crossAxisAlignment: narrow
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        const Text(
          'READY TO BUILD',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            color: Color(0xFFBFDBFE),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Ready to simplify identity governance?',
          textAlign: narrow ? TextAlign.center : TextAlign.left,
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: narrow ? 26 : 36,
            fontWeight: FontWeight.w800,
            height: 1.15,
            letterSpacing: -0.7,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Text(
            'Start with a guided customer portal, enterprise SSO, encrypted KYC review, and tamper-evident audit logs in one cohesive workspace.',
            textAlign: narrow ? TextAlign.center : TextAlign.left,
            style: const TextStyle(
              fontSize: 14.5,
              height: 1.6,
              color: Color(0xFFDBEAFE),
            ),
          ),
        ),
      ],
    );

    final actions = Wrap(
      alignment: narrow ? WrapAlignment.center : WrapAlignment.end,
      spacing: 12,
      runSpacing: 12,
      children: [
        FilledButton(
          onPressed: () => context.push('/register'),
          style: FilledButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: _navyDeep,
            minimumSize: const Size(156, 48),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text('Create Account'),
        ),
        OutlinedButton(
          onPressed: () => context.push('/login'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
            minimumSize: const Size(120, 48),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text('Sign In'),
        ),
        TextButton(
          onPressed: () => context.go('/developers'),
          style: TextButton.styleFrom(
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 14),
          ),
          child: const Text('Read Developer Docs →'),
        ),
      ],
    );

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: narrow ? 24 : 48,
        vertical: narrow ? 32 : 48,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_navyDeep, AppColors.primary, AppColors.primaryContainer],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _navyDeep.withValues(alpha: 0.18),
            blurRadius: 32,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: narrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [copy, const SizedBox(height: 26), actions],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(flex: 6, child: copy),
                const SizedBox(width: 32),
                Expanded(flex: 4, child: actions),
              ],
            ),
    );
  }
}
