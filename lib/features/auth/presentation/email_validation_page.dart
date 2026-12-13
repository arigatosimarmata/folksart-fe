import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../core/api/iam_api.dart';
import '../../iam/presentation/iam_widgets.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/folksart_ui.dart';

class EmailValidationPage extends StatefulWidget {
  final String email;
  const EmailValidationPage({super.key, this.email = 'admin@acmecorp.com'});
  @override
  State<EmailValidationPage> createState() => _EmailValidationPageState();
}

class _EmailValidationPageState extends State<EmailValidationPage>
    with IamActions {
  final codes = List.generate(6, (_) => TextEditingController());
  final focus = List.generate(6, (_) => FocusNode());
  String? validationError;
  String? submittedCode;
  String? verifyKey;
  static const live = IamApi.enabled;
  late final DateTime resendAt = DateTime.now().add(
    const Duration(seconds: 60),
  );

  @override
  void initState() {
    super.initState();
    if (live) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          waitBeforeRetry(resendAt.difference(DateTime.now()).inSeconds + 1);
        }
      });
    }
  }

  Future<void> verify() async {
    final code = codes.map((c) => c.text).join();
    if (code.length != 6 || (!live && code != '123456')) {
      setState(
        () => validationError = live
            ? 'Enter all six digits.'
            : 'Enter the six-digit demo code 123456.',
      );
      return;
    }
    if (!live) {
      context.go('/login');
      showFeedback(
        context,
        'Demo verification complete. No real account was created.',
      );
      return;
    }
    setState(() => validationError = null);
    if (submittedCode != code) {
      submittedCode = code;
      verifyKey = actionKey();
    }
    await run(() async {
      await api.authenticate('/auth/register/verify', {
        'contact': widget.email,
        'otpCode': code,
        'deviceName': 'FolksArt Web',
        'deviceType': 'web',
      }, key: verifyKey);
      if (mounted) context.go('/profile');
    }, ignoreCooldown: true);
  }

  @override
  void dispose() {
    for (final c in codes) {
      c.dispose();
    }
    for (final f in focus) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: FolksartMeshBackground(
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: [
                  const FolksartBrandMark(
                    boxedIcon: false,
                    iconSize: 30,
                    fontSize: 24,
                    centered: true,
                  ),
                  const SizedBox(height: 32),
                  GovernanceCard(
                    child: Column(
                      children: [
                        const CircleAvatar(
                          radius: 32,
                          backgroundColor: AppColors.surfaceContainer,
                          child: Icon(
                            Icons.mark_email_unread_outlined,
                            color: AppColors.primary,
                            size: 30,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Check your email',
                          style: Theme.of(context).textTheme.displaySmall,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          live
                              ? 'If your registration is eligible, a code has been sent to ${widget.email}.'
                              : 'Preview verification for ${widget.email}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.secondary,
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (!live)
                          const Text(
                            'Demo only · Use 123456. No email has been sent.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.info,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        const SizedBox(height: 32),
                        Row(
                          children: [
                            for (int i = 0; i < 6; i++) ...[
                              if (i > 0) SizedBox(width: i == 3 ? 16 : 6),
                              Expanded(
                                child: TextField(
                                  controller: codes[i],
                                  focusNode: focus[i],
                                  keyboardType: TextInputType.number,
                                  textAlign: TextAlign.center,
                                  maxLength: 1,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration: InputDecoration(
                                    counterText: '',
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    semanticCounterText: 'Digit ${i + 1}',
                                    hintText: '–',
                                  ),
                                  onChanged: (v) {
                                    if (v.isNotEmpty && i < 5) {
                                      focus[i + 1].requestFocus();
                                    }
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (validationError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              validationError!,
                              style: const TextStyle(
                                color: AppColors.error,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        if (live) feedback(),
                        const SizedBox(height: 28),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: busy ? null : verify,
                            child: const Text('Verify Identity'),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text(
                              "Didn't receive the code?",
                              style: TextStyle(fontSize: 12),
                            ),
                            TextButton(
                              onPressed: live
                                  ? (busy || retryIn > 0
                                        ? null
                                        : () => context.go('/register'))
                                  : () => showFeedback(
                                      context,
                                      'Demo verification code: 123456. No email is sent.',
                                    ),
                              child: Text(
                                live ? 'Request a new code' : 'Resend Code',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'SECURED BY HUMANE GOVERNANCE',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.secondary,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
