import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/api/iam_api.dart';
import '../../iam/presentation/iam_widgets.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/widgets/folksart_ui.dart';

final _e164PhonePattern = RegExp(r'^\+[1-9][0-9]{1,14}$');

/// Strips formatting spaces/hyphens/parentheses from a trimmed phone number.
String normalizeE164Phone(String raw) =>
    raw.trim().replaceAll(RegExp(r'[\s\-()]'), '');

/// Validates an optional phone field against the backend's strict E.164 rule.
String? validateOptionalE164Phone(String? raw) {
  final normalized = normalizeE164Phone(raw ?? '');
  if (normalized.isEmpty) return null;
  return _e164PhonePattern.hasMatch(normalized)
      ? null
      : 'Use E.164 format, e.g. +628123456789';
}

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> with IamActions {
  int step = 0;
  bool hidden = true, mfa = true;
  bool consent = false;
  static const live = IamApi.enabled;
  static const termsVersion = String.fromEnvironment(
    'FOLKSART_TOS_VERSION',
    defaultValue: '2026-12',
  );
  String department = 'Engineering';
  final formKey = GlobalKey<FormState>();
  final email = TextEditingController(),
      username = TextEditingController(),
      phone = TextEditingController(),
      password = TextEditingController(),
      confirmation = TextEditingController(),
      name = TextEditingController(),
      job = TextEditingController();
  @override
  void dispose() {
    for (final c in [
      email,
      username,
      phone,
      password,
      confirmation,
      name,
      job,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> next() async {
    if (!formKey.currentState!.validate()) return;
    if (step < 2) {
      setState(() => step++);
      return;
    }
    final address = email.text.trim();
    if (live) {
      if (!consent) {
        setState(() {
          message = 'Accept the terms and privacy policy to continue.';
          error = true;
        });
        return;
      }
      await run(() async {
        final normalizedPhone = normalizeE164Phone(phone.text);
        await api.request(
          'POST',
          '/auth/register',
          body: {
            'email': address,
            'password': password.text,
            'name': name.text.trim(),
            if (normalizedPhone.isNotEmpty) 'phone': normalizedPhone,
            'channel': 'email',
            'acceptTos': true,
            'tosVersion': termsVersion,
          },
        );
        if (mounted) context.go('/verify-email', extra: address);
      });
      return;
    }
    context.go('/verify-email?email=${Uri.encodeQueryComponent(address)}');
  }

  String? requiredValue(String? v) =>
      v == null || v.trim().isEmpty ? 'This field is required' : null;
  Widget field(
    String label,
    TextEditingController c,
    IconData icon, {
    bool optional = false,
    bool secret = false,
    String? hintText,
    String? Function(String?)? validator,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: TextFormField(
      controller: c,
      obscureText: secret && hidden,
      onChanged: secret ? (_) => setState(() {}) : null,
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        prefixIcon: Icon(icon, size: 20),
        suffixIcon: secret
            ? IconButton(
                tooltip: hidden ? 'Show password' : 'Hide password',
                onPressed: () => setState(() => hidden = !hidden),
                icon: Icon(
                  hidden
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 18,
                ),
              )
            : null,
      ),
      validator: validator ?? (optional ? null : requiredValue),
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        const FolksartMeshBackground(),
        SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: Column(
                  children: [
                    const SizedBox(height: 24),
                    const FolksartBrandMark(
                      label: 'Folksart IAM',
                      icon: Icons.shield_outlined,
                      iconSize: 22,
                      fontSize: 24,
                      centered: true,
                    ),
                    const SizedBox(height: 32),
                GovernanceCard(
                  padding: EdgeInsets.zero,
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final fields = Padding(
                        padding: EdgeInsets.all(box.maxWidth < 600 ? 24 : 40),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (var i = 0; i < 3; i++) ...[
                                  Expanded(
                                    child: Column(
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: i == 0
                                                  ? const SizedBox.shrink()
                                                  : AnimatedContainer(
                                                      duration:
                                                          AppMotion.duration(
                                                            context,
                                                            AppMotion.micro,
                                                          ),
                                                      height: 2,
                                                      color: i <= step
                                                          ? AppColors
                                                                .primaryContainer
                                                          : AppColors
                                                                .surfaceContainerHigh,
                                                    ),
                                            ),
                                            AnimatedContainer(
                                              duration: AppMotion.duration(
                                                context,
                                                AppMotion.micro,
                                              ),
                                              curve: AppMotion.standardCurve,
                                              width: 32,
                                              height: 32,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: i <= step
                                                    ? AppColors.primaryContainer
                                                    : AppColors
                                                          .surfaceContainer,
                                              ),
                                              alignment: Alignment.center,
                                              child: i < step
                                                  ? const Icon(
                                                      Icons.check,
                                                      size: 16,
                                                      color: Colors.white,
                                                    )
                                                  : Text(
                                                      '${i + 1}',
                                                      style: TextStyle(
                                                        color: i == step
                                                            ? Colors.white
                                                            : AppColors
                                                                  .secondary,
                                                        fontSize: 14,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                            ),
                                            Expanded(
                                              child: i == 2
                                                  ? const SizedBox.shrink()
                                                  : AnimatedContainer(
                                                      duration:
                                                          AppMotion.duration(
                                                            context,
                                                            AppMotion.micro,
                                                          ),
                                                      height: 2,
                                                      color: i < step
                                                          ? AppColors
                                                                .primaryContainer
                                                          : AppColors
                                                                .surfaceContainerHigh,
                                                    ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          ['Account', 'Security', 'Profile'][i],
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: i == step
                                                ? FontWeight.w600
                                                : FontWeight.w400,
                                            color: i <= step
                                                ? AppColors.primary
                                                : AppColors.secondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 32),
                            SmoothSwitcher(
                              alignment: Alignment.topLeft,
                              child: Column(
                                key: ValueKey('register-header-$step'),
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    [
                                      'Create your account',
                                      'Setup Credentials',
                                      'Complete your profile',
                                    ][step],
                                    style: Theme.of(
                                      context,
                                    ).textTheme.displaySmall,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    [
                                      live
                                          ? 'Enter the email you want to use for your FolksArt account.'
                                          : 'Start with your work email and a unique username.',
                                      'Choose a password and your verification preferences.',
                                      'Tell your team a little about yourself.',
                                    ][step],
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: AppColors.secondary,
                                      height: 1.6,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                            if (!live) const DemoNotice(),
                            Form(
                              key: formKey,
                              child: SmoothSwitcher(
                                child: Column(
                                  key: ValueKey('register-step-$step'),
                                  children: step == 0
                                    ? [
                                        field(
                                          live ? 'Email' : 'Work Email',
                                          email,
                                          Icons.mail_outline,
                                          validator: (v) =>
                                              RegExp(
                                                r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                              ).hasMatch(v?.trim() ?? '')
                                              ? null
                                              : 'Enter a valid email',
                                        ),
                                        if (!live)
                                          field(
                                            'Username',
                                            username,
                                            Icons.person_outline,
                                          ),
                                        field(
                                          'Phone Number (Optional)',
                                          phone,
                                          Icons.phone_outlined,
                                          optional: true,
                                          hintText: '+628123456789',
                                          validator: validateOptionalE164Phone,
                                        ),
                                      ]
                                    : step == 1
                                    ? [
                                        field(
                                          'New Password',
                                          password,
                                          Icons.lock_outline,
                                          secret: true,
                                          validator: (v) =>
                                              (v?.length ?? 0) >= 8
                                              ? null
                                              : 'Use at least 8 characters',
                                        ),
                                        LinearProgressIndicator(
                                          value: (password.text.length / 16)
                                              .clamp(0, 1),
                                          backgroundColor:
                                              AppColors.surfaceContainerHigh,
                                          color: password.text.length >= 12
                                              ? AppColors.success
                                              : AppColors.warning,
                                        ),
                                        const SizedBox(height: 8),
                                        if (!live)
                                          const Align(
                                            alignment: Alignment.centerLeft,
                                            child: Text(
                                              'Demo check: at least 8 characters. Backend policy is not connected.',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: AppColors.secondary,
                                              ),
                                            ),
                                          ),
                                        const SizedBox(height: 20),
                                        field(
                                          'Confirm Password',
                                          confirmation,
                                          Icons.lock_reset,
                                          secret: true,
                                          validator: (v) => v == password.text
                                              ? null
                                              : 'Passwords must match',
                                        ),
                                        if (!live)
                                          SwitchListTile.adaptive(
                                            contentPadding: EdgeInsets.zero,
                                            value: mfa,
                                            onChanged: (v) =>
                                                setState(() => mfa = v),
                                            title: const Text(
                                              'Require two-factor authentication',
                                              style: TextStyle(fontSize: 14),
                                            ),
                                            subtitle: const Text(
                                              'Preference only; this demo does not enroll an authenticator.',
                                              style: TextStyle(fontSize: 12),
                                            ),
                                          ),
                                      ]
                                    : [
                                        field(
                                          'Full Name',
                                          name,
                                          Icons.badge_outlined,
                                        ),
                                        if (live)
                                          CheckboxListTile(
                                            contentPadding: EdgeInsets.zero,
                                            value: consent,
                                            onChanged: busy
                                                ? null
                                                : (value) => setState(
                                                    () => consent =
                                                        value ?? false,
                                                  ),
                                            title: const Text(
                                              'I accept the terms of service and privacy policy',
                                            ),
                                          ),
                                        if (!live)
                                          field(
                                            'Job Title / Role',
                                            job,
                                            Icons.work_outline,
                                            optional: true,
                                          ),
                                        if (!live)
                                          DropdownButtonFormField<String>(
                                            initialValue: department,
                                            decoration: const InputDecoration(
                                              labelText: 'Department',
                                            ),
                                            items:
                                                [
                                                      'Engineering',
                                                      'Design',
                                                      'Product',
                                                      'Finance',
                                                      'Operations',
                                                      'Other',
                                                    ]
                                                    .map(
                                                      (e) => DropdownMenuItem(
                                                        value: e,
                                                        child: Text(e),
                                                      ),
                                                    )
                                                    .toList(),
                                            onChanged: (v) =>
                                                setState(() => department = v!),
                                          ),
                                      ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 28),
                            if (live) feedback(),
                            Row(
                              children: [
                                if (step > 0) ...[
                                  OutlinedButton(
                                    onPressed: () => setState(() => step--),
                                    child: const Text('Back'),
                                  ),
                                  const SizedBox(width: 16),
                                ],
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: busy || retryIn > 0
                                        ? null
                                        : next,
                                    child: Text(
                                      [
                                        'Continue to Security',
                                        'Continue to Profile',
                                        live
                                            ? 'Send verification code'
                                            : 'Preview Email Verification',
                                      ][step],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                      return box.maxWidth >= 900
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: Container(
                                    margin: const EdgeInsets.all(16),
                                    padding: const EdgeInsets.all(32),
                                    constraints: const BoxConstraints(
                                      minHeight: 600,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFF0F2451),
                                          Color(0xFF004AC6),
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          Icons.shield_outlined,
                                          size: 72,
                                          color: Colors.white,
                                        ),
                                        SizedBox(height: 120),
                                        Text(
                                          'Humane Governance\nfor Modern Teams.',
                                          style: TextStyle(
                                            fontSize: 30,
                                            color: Colors.white,
                                            fontWeight: FontWeight.w600,
                                            height: 1.3,
                                          ),
                                        ),
                                        SizedBox(height: 24),
                                        Text(
                                          'One identity. Clear permissions. A calmer way to work securely.',
                                          style: TextStyle(
                                            color: Color(0xFFDBEAFE),
                                            fontSize: 15,
                                            height: 1.7,
                                          ),
                                        ),
                                        SizedBox(height: 40),
                                        Text(
                                          'Account  →  Security  →  Profile',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                Expanded(flex: 3, child: fields),
                              ],
                            )
                          : fields;
                    },
                  ),
                ),
                const SizedBox(height: 20),
                TextButton(
                  onPressed: () => context.go('/login'),
                  child: const Text('Already have an account? Sign In'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
      ],
    ),
  );
}
