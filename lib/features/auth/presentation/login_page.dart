import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/folksart_ui.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _obscurePassword = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              children: [
                const _BrandHeader(),
                const SizedBox(height: 32),
                _LoginCard(
                  obscurePassword: _obscurePassword,
                  onTogglePassword: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
                const SizedBox(height: 32),
                const _FooterLinks(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.shield_outlined,
              size: 32,
              color: AppColors.primary,
            ),
            const SizedBox(width: 8),
            Text(
              'Folksart',
              style: Theme.of(
                context,
              ).textTheme.displayLarge?.copyWith(fontSize: 32),
            ),
          ],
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
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: AppColors.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _LoginCard extends StatelessWidget {
  final bool obscurePassword;
  final VoidCallback onTogglePassword;

  const _LoginCard({
    required this.obscurePassword,
    required this.onTogglePassword,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _DeviceLimitWarning(),
          const SizedBox(height: 32),
          Text(
            'Email / No. HP / Username',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          const TextField(
            decoration: InputDecoration(
              prefixIcon: Icon(Icons.person_outline, color: AppColors.outline),
              hintText: 'Enter your identifier',
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Password', style: Theme.of(context).textTheme.labelLarge),
              TextButton(
                onPressed: () => context.push('/forgot-password'),
                child: const Text('Forgot password?'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            obscureText: obscurePassword,
            decoration: InputDecoration(
              prefixIcon: const Icon(
                Icons.lock_outline,
                color: AppColors.outline,
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  obscurePassword ? Icons.visibility_off : Icons.visibility,
                ),
                onPressed: onTogglePassword,
              ),
              hintText: '••••••••',
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => context.go('/dashboard'),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Sign In'),
                SizedBox(width: 8),
                Icon(Icons.arrow_forward, size: 18),
              ],
            ),
          ),
          const SizedBox(height: 32),
          const _Divider(),
          const SizedBox(height: 20),
          SsoProviderButton(
            badge: const GoogleBrandBadge(),
            title: 'Continue with Google',
            subtitle: 'Sign in with your Google account',
            onPressed: () {},
          ),
          const SizedBox(height: 10),
          SsoProviderButton(
            badge: const AppleBrandBadge(),
            title: 'Continue with Apple',
            subtitle: 'Sign in privately with Apple ID',
            onPressed: () {},
          ),
          const SizedBox(height: 10),
          SsoProviderButton(
            badge: const EnterpriseSsoBadge(),
            title: 'Company Single Sign-On',
            subtitle: 'Workforce OIDC / SAML via organization IdP',
            onPressed: () {},
          ),
        ],
      ),
    );
  }
}

class _DeviceLimitWarning extends StatelessWidget {
  const _DeviceLimitWarning();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.errorContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.errorContainer),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.warning_amber_rounded,
            color: AppColors.onErrorContainer,
            size: 20,
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Device Limit Warning',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.onErrorContainer,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'You have reached your active session limit. Logging in will terminate your oldest session automatically.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.onErrorContainer,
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

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider(color: AppColors.outlineVariant)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0),
          child: Text(
            'OR CONTINUE WITH',
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: AppColors.outline),
          ),
        ),
        const Expanded(child: Divider(color: AppColors.outlineVariant)),
      ],
    );
  }
}

class _FooterLinks extends StatelessWidget {
  const _FooterLinks();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              "Don't have an account? ",
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
            InkWell(
              onTap: () {},
              child: const Text(
                'Contact Administrator',
                style: TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(onPressed: () {}, child: const Text('Privacy Policy')),
            const Text('•', style: TextStyle(color: AppColors.outlineVariant)),
            TextButton(onPressed: () {}, child: const Text('Terms of Service')),
          ],
        ),
      ],
    );
  }
}
