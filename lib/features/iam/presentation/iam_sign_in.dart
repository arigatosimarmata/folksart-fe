import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/iam_api.dart';
import '../../../core/platform/open_location.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/folksart_ui.dart';
import 'iam_widgets.dart';

class IamSignIn extends StatefulWidget {
  const IamSignIn({super.key, this.ssoStatus, this.ssoProvider});

  final String? ssoStatus;
  final String? ssoProvider;

  @override
  State<IamSignIn> createState() => _IamSignInState();
}

class _IamSignInState extends State<IamSignIn> with IamActions {
  final form = GlobalKey<FormState>();
  final identifier = TextEditingController();
  final password = TextEditingController();
  final totp = TextEditingController();
  final recovery = TextEditingController();
  final tenant = TextEditingController();
  final provider = TextEditingController();
  bool challenge = false;
  bool useRecovery = false;
  bool obscurePassword = true;
  bool dismissSsoBanner = false;

  @override
  void didUpdateWidget(covariant IamSignIn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ssoStatus != widget.ssoStatus ||
        oldWidget.ssoProvider != widget.ssoProvider) {
      dismissSsoBanner = false;
    }
  }

  Future<void> signIn() async {
    if (!form.currentState!.validate()) return;
    final payload = {
      'identifier': identifier.text.trim(),
      'password': password.text,
      if (challenge && !useRecovery) 'totpCode': totp.text.trim(),
      if (challenge && useRecovery) 'recoveryCode': recovery.text.trim(),
      'deviceType': 'web',
      'deviceName': 'FolksArt Web',
    };
    Future<void> login() => api.authenticate('/auth/login', payload);

    await run(
      () async {
        await login();
        if (mounted) context.go(api.workforce ? '/dashboard' : '/profile');
      },
      handle: (failure) async {
        if (failure.code == 'STEP_UP_MFA_REQUIRED') {
          setState(() {
            challenge = true;
            message = 'Enter the current code from your authenticator.';
          });
          return true;
        }
        if (failure.code != 'MAX_DEVICES_REACHED') return false;
        final devices = records(failure.data['active_devices']);
        final seconds = (failure.data['token_expires_in_seconds'] as num?)
            ?.toInt();
        if (devices.isEmpty || seconds == null) return false;
        try {
          final revoked = await showDialog<bool>(
            context: context,
            builder: (context) =>
                _DeviceLimit(devices: devices, seconds: seconds),
          );
          if (revoked != true || !mounted) return true;
          await login();
          if (mounted) context.go(api.workforce ? '/dashboard' : '/profile');
        } on IamFailure catch (retryError) {
          if (mounted) {
            setState(() {
              message = retryError.message;
              error = true;
            });
          }
        }
        return true;
      },
    );
  }

  Future<void> _openCompanySsoDialog() async {
    final launched = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Company Single Sign-On'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              IamField('Organization slug', tenant, required: false),
              IamField(
                'SSO provider alias (optional)',
                provider,
                required: false,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (tenant.text.trim().isEmpty) {
                setState(() {
                  message = 'Enter your organization slug.';
                  error = true;
                });
                Navigator.pop(dialogContext, false);
                return;
              }
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (launched == true) {
      final organization = tenant.text.trim();
      final prov = provider.text.trim();
      final query = prov.isEmpty
          ? 'tenant=${Uri.encodeQueryComponent(organization)}'
          : 'tenant=${Uri.encodeQueryComponent(organization)}&provider=${Uri.encodeQueryComponent(prov)}';
      openLocation('/bff/sso/start?$query');
    }
  }

  @override
  void dispose() {
    identifier.dispose();
    password.dispose();
    totp.dispose();
    recovery.dispose();
    tenant.dispose();
    provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        const FolksartMeshBackground(),
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                children: [
                  const FolksartBrandMark(
                    label: 'Folksart',
                    icon: Icons.shield_outlined,
                    iconSize: 22,
                    fontSize: 28,
                    centered: true,
                  ),
                  const SizedBox(height: 8),
              Text(
                'Sign in to your account',
                style: Theme.of(
                  context,
                ).textTheme.displaySmall?.copyWith(fontSize: 24),
              ),
              const SizedBox(height: 4),
              Text(
                'Enter your credentials to access the IAM portal.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 32),
              Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.outlineVariant.withValues(alpha: 0.3),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 20,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Form(
                      key: form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Email / No. HP / Username',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: identifier,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(
                                Icons.person_outline,
                                color: AppColors.outline,
                              ),
                              hintText: 'Enter your identifier',
                            ),
                            validator: (value) => (value ?? '').trim().isEmpty
                                ? 'Enter your email, phone, or username'
                                : null,
                          ),
                          const SizedBox(height: 20),
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Text(
                                  'Password',
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                                TextButton(
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: const Size(0, 30),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () =>
                                      context.go('/forgot-password'),
                                  child: const Text('Forgot password?'),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: password,
                            obscureText: obscurePassword,
                            autocorrect: false,
                            decoration: InputDecoration(
                              prefixIcon: const Icon(
                                Icons.lock_outline,
                                color: AppColors.outline,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  obscurePassword
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                ),
                                onPressed: () => setState(
                                  () => obscurePassword = !obscurePassword,
                                ),
                              ),
                              hintText: '••••••••',
                            ),
                            validator: (value) => (value ?? '').trim().isEmpty
                                ? 'Enter your password'
                                : null,
                          ),
                          SmoothExpand(
                            visible: challenge,
                            child: challenge
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 20),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        SmoothSwitcher(
                                          child: !useRecovery
                                              ? IamField(
                                                  'Authenticator code',
                                                  totp,
                                                  key: const ValueKey(
                                                    'mfa-totp',
                                                  ),
                                                  keyboard:
                                                      TextInputType.number,
                                                )
                                              : IamField(
                                                  'Recovery code (XXXX-XXXX)',
                                                  recovery,
                                                  key: const ValueKey(
                                                    'mfa-recovery',
                                                  ),
                                                ),
                                        ),
                                        Align(
                                          alignment: Alignment.centerLeft,
                                          child: TextButton(
                                            onPressed: () => setState(
                                              () => useRecovery = !useRecovery,
                                            ),
                                            child: Text(
                                              useRecovery
                                                  ? 'Use authenticator code instead'
                                                  : 'Use a recovery code instead',
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),
                    feedback(),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: busy || retryIn > 0 ? null : signIn,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (busy) ...[
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          const Text('Sign In'),
                          if (!busy) ...[
                            const SizedBox(width: 8),
                            const Icon(Icons.arrow_forward, size: 18),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    Row(
                      children: [
                        const Expanded(
                          child: Divider(color: AppColors.outlineVariant),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'OR CONTINUE WITH',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: AppColors.outline),
                          ),
                        ),
                        const Expanded(
                          child: Divider(color: AppColors.outlineVariant),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SmoothExpand(
                      visible: widget.ssoStatus != null && !dismissSsoBanner,
                      child: (widget.ssoStatus != null && !dismissSsoBanner)
                          ? Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: _SsoStatusBanner(
                                status: widget.ssoStatus!,
                                provider: widget.ssoProvider,
                                onDismiss: () {
                                  setState(() => dismissSsoBanner = true);
                                  if (GoRouter.maybeOf(context) != null) {
                                    context.go('/login');
                                  }
                                },
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    SsoProviderButton(
                      badge: const GoogleBrandBadge(),
                      title: 'Continue with Google',
                      subtitle: 'Sign in with your Google account',
                      onPressed: busy
                          ? null
                          : () => openLocation(
                              '/bff/sso/start?tenant=folksart_consumer&provider=google',
                            ),
                    ),
                    const SizedBox(height: 10),
                    SsoProviderButton(
                      badge: const AppleBrandBadge(),
                      title: 'Continue with Apple',
                      subtitle: 'Sign in privately with Apple ID',
                      onPressed: busy
                          ? null
                          : () => openLocation(
                              '/bff/sso/start?tenant=folksart_consumer&provider=apple',
                            ),
                    ),
                    const SizedBox(height: 10),
                    SsoProviderButton(
                      badge: const EnterpriseSsoBadge(),
                      title: 'Company Single Sign-On',
                      subtitle: 'Workforce OIDC / SAML via organization IdP',
                      onPressed: busy ? null : _openCompanySsoDialog,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                runSpacing: 4,
                children: [
                  Text(
                    "Don't have an account? ",
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => context.go('/register'),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      child: Text(
                        'Create an account',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  TextButton(
                    onPressed: () => context.go('/'),
                    child: const Text('Home'),
                  ),
                  const Text(
                    '•',
                    style: TextStyle(color: AppColors.outlineVariant),
                  ),
                  TextButton(
                    onPressed: () => context.go('/forgot-password'),
                    child: const Text('Reset Password'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
      ],
    ),
  );
}

class _SsoStatusBanner extends StatelessWidget {
  const _SsoStatusBanner({
    required this.status,
    required this.provider,
    required this.onDismiss,
  });

  final String status;
  final String? provider;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final normalized = (provider ?? '').trim().toLowerCase();
    final providerName = switch (normalized) {
      'google' => 'Google',
      'apple' => 'Apple',
      _ => 'Company SSO',
    };
    final notConfigured =
        status == 'not_configured' || status == 'unavailable';
    final isSocial = normalized == 'google' || normalized == 'apple';

    final title = notConfigured
        ? (isSocial
              ? '$providerName sign-in is not configured yet'
              : 'Company SSO is not configured')
        : '$providerName sign-in could not be completed';
    final detail = notConfigured
        ? (isSocial
              ? 'The IAM backend does not have a $providerName OAuth provider configured in tenant_idp_configs yet. Sign in with your email and password above.'
              : 'No active OIDC/SAML identity provider was found for that organization.')
        : 'Authentication was cancelled or rejected by the identity provider. Please try again.';

    final accent = notConfigured ? AppColors.warning : AppColors.error;
    final bg = notConfigured
        ? AppColors.warning.withValues(alpha: 0.08)
        : AppColors.errorContainer.withValues(alpha: 0.45);
    final border = notConfigured
        ? AppColors.warning.withValues(alpha: 0.28)
        : AppColors.errorContainer;

    return InlineAlertBanner(
      title: title,
      detail: detail,
      color: accent,
      backgroundColor: bg,
      borderColor: border,
      icon: notConfigured
          ? Icons.info_outline_rounded
          : Icons.error_outline_rounded,
      onDismiss: onDismiss,
    );
  }
}

class _DeviceLimit extends StatefulWidget {
  const _DeviceLimit({required this.devices, required this.seconds});

  final List<Json> devices;
  final int seconds;

  @override
  State<_DeviceLimit> createState() => _DeviceLimitState();
}

class _DeviceLimitState extends State<_DeviceLimit> with IamActions {
  late final deadline = DateTime.now().add(Duration(seconds: widget.seconds));
  late final timer = Timer.periodic(
    const Duration(seconds: 1),
    (_) => setState(() {}),
  );
  Json? selection;

  @override
  void initState() {
    super.initState();
    // Initialize both before the first build so the countdown starts at open.
    deadline;
    timer;
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = deadline.difference(DateTime.now()).inSeconds;
    return AlertDialog(
      title: const Text('Four active devices'),
      content: SizedBox(
        width: 450,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                remaining > 0
                    ? 'Select a device to sign out. This option expires in ${remaining}s.'
                    : 'This option has expired. Close this dialog and sign in again.',
              ),
              for (final item in widget.devices)
                ListTile(
                  selected: item == selection,
                  enabled: remaining > 0 && !busy,
                  leading: Icon(
                    item == selection
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                  ),
                  title: Text(
                    '${item['device_name'] ?? item['deviceName'] ?? 'Registered device'}',
                  ),
                  subtitle: Text(
                    [
                      item['device_type'],
                      item['last_active_at'],
                    ].whereType<String>().join(' · '),
                  ),
                  onTap: () => setState(() => selection = item),
                ),
              feedback(),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: selection == null || remaining <= 0 || busy
              ? null
              : () => run(() async {
                  final id =
                      selection!['session_id'] ?? selection!['sessionId'];
                  if (id == null) {
                    throw const IamFailure(
                      400,
                      'MISSING_SESSION',
                      'The device session is unavailable.',
                      {},
                      null,
                    );
                  }
                  await api.request(
                    'DELETE',
                    '/sessions/${Uri.encodeComponent(id.toString())}',
                    shortRevoke: true,
                  );
                  if (context.mounted) Navigator.pop(context, true);
                }),
          child: const Text('Sign out selected device'),
        ),
      ],
    );
  }
}

class IamPasswordRecovery extends StatefulWidget {
  const IamPasswordRecovery({super.key});

  @override
  State<IamPasswordRecovery> createState() => _IamPasswordRecoveryState();
}

class _IamPasswordRecoveryState extends State<IamPasswordRecovery>
    with IamActions {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final otp = TextEditingController();
  final newPassword = TextEditingController();
  final mfa = TextEditingController();
  bool sent = false;

  Future<void> send() => run(() async {
    await api.request(
      'POST',
      '/auth/password/forgot',
      body: {'email': email.text.trim()},
    );
    if (!mounted) return;
    setState(() => sent = true);
    waitBeforeRetry(60);
  });

  Future<void> reset() => run(() async {
    await api.request(
      'POST',
      '/auth/password/reset',
      body: {
        'email': email.text.trim(),
        'otpCode': otp.text.trim(),
        'newPassword': newPassword.text,
        'totpCode': mfa.text.trim(),
      },
    );
    if (mounted) context.go('/login');
  }, ignoreCooldown: true);

  @override
  void dispose() {
    for (final controller in [email, otp, newPassword, mfa]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IamPage(
    title: 'Reset your password',
    back: '/login',
    child: Form(
      key: form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!sent)
            IamField('Email', email, keyboard: TextInputType.emailAddress),
          if (sent) ...[
            IamMessage(
              'If your account is eligible, a reset code has been sent to ${email.text.trim()}.',
            ),
            IamField('Reset code', otp, keyboard: TextInputType.number),
            IamField('New password', newPassword, secret: true),
            IamField(
              'Authenticator code (if enabled)',
              mfa,
              required: false,
              keyboard: TextInputType.number,
            ),
          ],
          feedback(),
          FilledButton(
            onPressed: busy || (!sent && retryIn > 0)
                ? null
                : () {
                    if (!form.currentState!.validate()) return;
                    if (sent) {
                      reset();
                    } else {
                      send();
                    }
                  },
            child: Text(sent ? 'Set new password' : 'Send reset code'),
          ),
          if (sent)
            TextButton(
              onPressed: busy || retryIn > 0 ? null : send,
              child: const Text('Resend code'),
            ),
        ],
      ),
    ),
  );
}
