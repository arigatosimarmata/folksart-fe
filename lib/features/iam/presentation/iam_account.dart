import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/iam_api.dart';
import '../../../core/platform/file_picker.dart';
import '../../../core/platform/webauthn.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/folksart_ui.dart';
import 'iam_widgets.dart';

class IamAccount extends StatefulWidget {
  const IamAccount({super.key});

  /// Test-only hook for overriding browser file selection when picking a photo.
  static Future<LocalFile?> Function()? photoPickerOverride;

  @override
  State<IamAccount> createState() => _IamAccountState();
}

class _IamAccountState extends State<IamAccount> with IamActions {
  List<Json>? devices;
  Json? mfaMethods;
  List<String>? newRecoveryCodes;
  Json? closureEligibility;
  String? closureLoadError;

  Uint8List? avatarBytes;
  String? avatarNotice;

  bool editingContact = false;
  String contactChannel = 'email';
  bool awaitingContactOtp = false;
  bool obscureContactPassword = true;
  String? contactSuccess;
  final contactFormKey = GlobalKey<FormState>();
  final contactValueCtrl = TextEditingController();
  final contactPasswordCtrl = TextEditingController();
  final contactTotpCtrl = TextEditingController();
  final contactOtpCtrl = TextEditingController();

  @override
  void dispose() {
    contactValueCtrl.dispose();
    contactPasswordCtrl.dispose();
    contactTotpCtrl.dispose();
    contactOtpCtrl.dispose();
    super.dispose();
  }

  Future<void> load() => run(() async {
    final active = records(await api.request('GET', '/sessions'));
    Json? methods;
    try {
      methods = object(await api.request('GET', '/auth/mfa/methods'));
    } on IamFailure {
      methods = null;
    }
    if (mounted) {
      setState(() {
        devices = active;
        mfaMethods = methods;
      });
    }
  });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) load();
    });
  }

  Future<bool> _stepUp() async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => _TotpDialog(
        allowPasskey: records(mfaMethods?['passkeys']).isNotEmpty,
      ),
    );
    if (!mounted || code == null) return false;
    if (code == _TotpDialog.passkey) {
      await _verifyPasskey();
    } else {
      await api.request('POST', '/auth/mfa/verify', body: {'code': code});
    }
    return true;
  }

  Future<void> _verifyPasskey() async {
    final begin = object(
      await api.request('POST', '/auth/mfa/webauthn/authenticate/begin'),
    );
    final allowIds =
        (begin['allowIds'] as List?)?.whereType<String>().toList() ?? [];
    final assertion = await _browserPasskey(
      () => getWebAuthnAssertion(
        challenge: begin['challenge'].toString(),
        rpId: begin['rpId'].toString(),
        allowIds: allowIds,
      ),
    );
    await api.request(
      'POST',
      '/auth/mfa/webauthn/authenticate/finish',
      body: {'challengeId': begin['challengeId'], ...assertion},
    );
  }

  Future<Json> _browserPasskey(Future<Json> Function() action) async {
    try {
      return await action();
    } catch (_) {
      throw const IamFailure(
        400,
        'PASSKEY_UNAVAILABLE',
        'Passkey verification was cancelled or is unavailable on this device.',
        {},
        null,
      );
    }
  }

  Future<void> _withStepUp(Future<void> Function() fn) => run(
    fn,
    handle: (failure) async {
      if (failure.code != 'STEP_UP_MFA_REQUIRED') return false;
      try {
        if (!await _stepUp()) return true;
        await fn();
      } on IamFailure catch (err) {
        if (mounted) {
          setState(() {
            message = err.message;
            error = true;
          });
        }
      }
      return true;
    },
  );

  Future<void> generateRecoveryCodes() => _withStepUp(() async {
    final res = object(await api.request('POST', '/auth/mfa/recovery-codes'));
    final codes =
        (res['codes'] as List?)?.map((e) => e.toString()).toList() ?? [];
    final methods = object(await api.request('GET', '/auth/mfa/methods'));
    if (mounted) {
      setState(() {
        newRecoveryCodes = codes;
        mfaMethods = methods;
        message =
            'Generated ${codes.length} single-use recovery codes. Save them now.';
      });
    }
  });

  Future<void> registerPasskey() => _withStepUp(() async {
    final begin = object(
      await api.request('POST', '/auth/mfa/webauthn/register/begin'),
    );
    final attested = await _browserPasskey(
      () => createWebAuthnPasskey(
        challenge: begin['challenge'].toString(),
        rpId: begin['rpId'].toString(),
        rpName: begin['rpName'].toString(),
        userId: begin['userId'].toString(),
        userName: begin['userName'].toString(),
      ),
    );
    await api.request(
      'POST',
      '/auth/mfa/webauthn/register/finish',
      body: {
        'challengeId': begin['challengeId'],
        'label': 'Browser Passkey',
        ...attested,
      },
    );
    await api.syncActor();
    final methods = object(await api.request('GET', '/auth/mfa/methods'));
    if (mounted) {
      setState(() {
        mfaMethods = methods;
        message = 'Passkey registered.';
      });
    }
  });

  Future<void> removePasskey(Json pk) async {
    if (!await confirmIam(
      context,
      'Remove passkey?',
      'Remove ${pk['label']}?',
    )) {
      return;
    }
    await _withStepUp(() async {
      await api.request(
        'DELETE',
        '/auth/mfa/webauthn/${Uri.encodeComponent(pk['id'].toString())}',
      );
      final methods = object(await api.request('GET', '/auth/mfa/methods'));
      if (mounted) {
        setState(() {
          mfaMethods = methods;
          message = 'Passkey removed.';
        });
      }
    });
  }

  Future<void> checkClosure() async {
    setState(() => closureLoadError = null);
    await run(
      () async {
        final res = object(
          await api.request('GET', '/account/closure-eligibility'),
        );
        if (mounted) {
          setState(() {
            closureEligibility = res;
            message = res['eligible'] == true
                ? 'Account is eligible for closure.'
                : '${res['reason'] ?? 'Account is not eligible for closure.'}';
          });
        }
      },
      handle: (failure) async {
        if (mounted) setState(() => closureLoadError = failure.message);
        return false;
      },
    );
  }

  Future<void> closeAccount() async {
    if (!await confirmIam(
      context,
      'Permanently close account?',
      'This erases your personal encryption key, revokes all devices, and closes your account.',
    )) {
      return;
    }
    final closeKey = actionKey();
    await _withStepUp(() async {
      await api.request('POST', '/account/close', key: closeKey);
      api.clearActor();
      if (mounted) context.go('/login');
    });
  }

  Future<void> revoke(Json device) async {
    final current = device['isCurrent'] == true;
    if (!await confirmIam(
      context,
      'Sign out device?',
      current
          ? 'This will end the current session.'
          : 'The selected device will be signed out.',
    )) {
      return;
    }
    if (current) {
      await run(api.logout);
      if (mounted && api.actor == null) {
        context.go('/login');
      }
      return;
    }
    await run(() async {
      await api.request(
        'DELETE',
        '/sessions/${Uri.encodeComponent(device['id'].toString())}',
      );
      final remaining = records(await api.request('GET', '/sessions'));
      if (mounted) setState(() => devices = remaining);
    });
  }

  void _openContactEditor([String? initialChannel]) {
    setState(() {
      editingContact = true;
      awaitingContactOtp = false;
      contactSuccess = null;
      if (initialChannel != null) contactChannel = initialChannel;
      contactValueCtrl.clear();
      contactPasswordCtrl.clear();
      contactTotpCtrl.clear();
      contactOtpCtrl.clear();
      message = null;
      error = false;
    });
  }

  void _closeContactEditor() {
    setState(() {
      editingContact = false;
      awaitingContactOtp = false;
      contactValueCtrl.clear();
      contactPasswordCtrl.clear();
      contactTotpCtrl.clear();
      contactOtpCtrl.clear();
    });
  }

  Future<void> _requestContactChange(bool mfaEnabled) => run(() async {
    if (!contactFormKey.currentState!.validate()) return;
    final newValue = contactChannel == 'phone'
        ? _normalizeE164Phone(contactValueCtrl.text)
        : contactValueCtrl.text.trim().toLowerCase();
    await api.request(
      'POST',
      '/auth/contact/change/request',
      body: {
        'channel': contactChannel,
        'newValue': newValue,
        'currentPassword': contactPasswordCtrl.text,
        'totpCode': mfaEnabled ? contactTotpCtrl.text.trim() : '',
      },
    );
    if (!mounted) return;
    setState(() {
      contactValueCtrl.text = newValue;
      awaitingContactOtp = true;
      contactOtpCtrl.clear();
    });
  });

  Future<void> _verifyContactChange() => run(() async {
    if (!contactFormKey.currentState!.validate()) return;
    await api.request(
      'POST',
      '/auth/contact/change/verify',
      body: {'channel': contactChannel, 'otpCode': contactOtpCtrl.text.trim()},
    );
    await api.syncActor();
    if (!mounted) return;
    final updatedLabel = contactChannel == 'email'
        ? 'Email updated. 24-hour security cooling-off is now active.'
        : 'Phone number updated. 24-hour security cooling-off is now active.';
    setState(() {
      editingContact = false;
      awaitingContactOtp = false;
      contactSuccess = updatedLabel;
      contactValueCtrl.clear();
      contactPasswordCtrl.clear();
      contactTotpCtrl.clear();
      contactOtpCtrl.clear();
    });
  });

  Future<void> _openPhotoDialog(String avatarUrl) async {
    final result = await showProfilePhotoEditor(
      context,
      initialBytes: avatarBytes,
      avatarUrl: avatarUrl,
      pickFileOverride: IamAccount.photoPickerOverride != null
          ? ({String? capture}) => IamAccount.photoPickerOverride!()
          : null,
    );
    if (!mounted || result == null) return;
    if (result.removed) {
      setState(() {
        avatarBytes = null;
        avatarNotice = null;
      });
      return;
    }
    if (result.bytes != null) {
      setState(() {
        avatarBytes = result.bytes;
        avatarNotice =
            'Profile photo updated for this browser session. Permanent sync requires a backend avatar upload API (not yet available on /auth/me).';
        message = null;
        error = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final actor = api.actor ?? {};
    final until = DateTime.tryParse(
      '${actor['coolingOffUntil'] ?? ''}',
    )?.toLocal();
    final cooling = until != null && until.isAfter(DateTime.now());
    final mfaEnabled = actor['mfaEnabled'] == true;
    final passkeys = records(mfaMethods?['passkeys']);
    final remainingCodes = mfaMethods?['recoveryCodesRemaining'] ?? 0;
    final name = (actor['name'] ?? 'Demo Customer').toString();
    final email = (actor['email'] ?? '').toString();
    final username = (actor['username'] ?? '').toString();
    final phone = (actor['phone'] ?? actor['phoneNumber'] ?? '')
        .toString()
        .trim();
    final rawId = (actor['id'] ?? '').toString();
    final shortId = rawId.length > 10 ? '#${rawId.substring(0, 8)}' : rawId;
    final status = (actor['status'] ?? 'Active').toString();
    final kycStatus = actor['kycStatus']?.toString();
    final department = (actor['department'] ?? 'External').toString();
    final userType = api.workforce ? 'Workforce' : 'Customer';
    final walletRef = (actor['walletRef'] ?? '').toString();
    final avatarUrl = (actor['avatarUrl'] ?? actor['photoUrl'] ?? '')
        .toString()
        .trim();
    final isVerified = actor['isVerified'] == true;
    final memberSince = _formatMemberSince(actor['createdAt']);

    final personalCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(
              builder: (context, box) {
                final headerTitle = Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.16),
                        ),
                      ),
                      child: const Icon(
                        Icons.badge_outlined,
                        size: 19,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Personal Information',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.onSurface,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Identity details synced from your FolksArt IAM profile',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.secondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
                final editBtn = api.workforce
                    ? null
                    : OutlinedButton.icon(
                        onPressed: editingContact
                            ? (busy ? null : _closeContactEditor)
                            : (cooling ? null : () => _openContactEditor()),
                        icon: Icon(
                          editingContact ? Icons.close : Icons.edit_outlined,
                          size: 16,
                        ),
                        label: Text(
                          editingContact
                              ? 'Close editor'
                              : 'Change email or phone',
                        ),
                      );
                if (editBtn == null) return headerTitle;
                if (box.maxWidth < 480) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      headerTitle,
                      const SizedBox(height: 12),
                      editBtn,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: headerTitle),
                    const SizedBox(width: 12),
                    editBtn,
                  ],
                );
              },
            ),
            const Divider(height: 24, color: AppColors.surfaceContainerHigh),
            LayoutBuilder(
              builder: (context, box) {
                final twoCols = box.maxWidth >= 460;
                final itemWidth = twoCols
                    ? (box.maxWidth - 12) / 2
                    : box.maxWidth;
                final kycColor = kycStatus == null
                    ? AppColors.info
                    : _kycColor(kycStatus);
                final tiles = [
                  InfoFieldTile(
                    label: 'Full Legal Name',
                    value: name,
                    icon: Icons.person_outline_rounded,
                    meta: shortId.isNotEmpty
                        ? 'Identity ID $shortId'
                        : 'Legal account holder name',
                  ),
                  InfoFieldTile(
                    label: 'Primary Email',
                    value: email.isEmpty ? 'Not set' : email,
                    icon: Icons.mail_outline_rounded,
                    accentColor: isVerified && email.isNotEmpty
                        ? AppColors.success
                        : AppColors.primary,
                    isPlaceholder: email.isEmpty,
                    badge: email.isEmpty
                        ? null
                        : StatusPill(
                            label: isVerified ? 'Verified' : 'Unverified',
                            color: isVerified
                                ? AppColors.success
                                : AppColors.warning,
                            icon: isVerified
                                ? Icons.verified_rounded
                                : Icons.info_outline_rounded,
                          ),
                    onEdit: (!api.workforce && !cooling)
                        ? () => _openContactEditor('email')
                        : null,
                    editTooltip: 'Update email',
                    meta: isVerified
                        ? 'Verified sign-in & alert email'
                        : 'Email verification recommended',
                  ),
                  InfoFieldTile(
                    label: 'Username',
                    value: username.isEmpty ? 'Not assigned' : '@$username',
                    icon: Icons.alternate_email_rounded,
                    accentColor: AppColors.info,
                    isPlaceholder: username.isEmpty,
                    meta: 'Unique FolksArt account handle',
                  ),
                  InfoFieldTile(
                    label: 'Phone Number',
                    value: phone.isEmpty ? 'Not added yet' : phone,
                    icon: Icons.phone_outlined,
                    accentColor: phone.isNotEmpty
                        ? AppColors.primary
                        : AppColors.outline,
                    isPlaceholder: phone.isEmpty,
                    onEdit: (!api.workforce && !cooling)
                        ? () => _openContactEditor('phone')
                        : null,
                    editTooltip: 'Update phone',
                    meta: phone.isEmpty
                        ? 'Add phone number (requires OTP verification)'
                        : 'SMS OTP & recovery alerts',
                  ),
                  InfoFieldTile(
                    label: 'Account & Access',
                    value: '$userType · $department',
                    icon: Icons.workspaces_outline,
                    badge: StatusPill(
                      label: status,
                      color: _statusColor(status),
                    ),
                    meta: memberSince != null
                        ? 'Member since $memberSince'
                        : 'Account standing: $status',
                  ),
                  if (kycStatus != null && kycStatus.trim().isNotEmpty)
                    InfoFieldTile(
                      label: 'Identity Verification',
                      value: _kycSummary(kycStatus),
                      icon: Icons.verified_user_outlined,
                      accentColor: kycColor,
                      badge: StatusPill(label: kycStatus, color: kycColor),
                      meta: 'Manage documents in Identity Verification',
                    ),
                  if (walletRef.isNotEmpty)
                    InfoFieldTile(
                      label: 'Wallet Link',
                      value: 'ArthaPay wallet: $walletRef',
                      icon: Icons.account_balance_wallet_outlined,
                      accentColor: AppColors.info,
                      meta: 'Linked settlement wallet reference',
                    ),
                ];
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: tiles
                      .map((t) => SizedBox(width: itemWidth, child: t))
                      .toList(),
                );
              },
            ),
            SmoothExpand(
              visible: contactSuccess != null,
              child: contactSuccess == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: InlineAlertBanner(
                        title: contactSuccess!,
                        color: AppColors.success,
                        icon: Icons.check_circle_outline,
                        onDismiss: () => setState(() => contactSuccess = null),
                      ),
                    ),
            ),
            SmoothExpand(
              visible: !api.workforce && editingContact,
              child: (!api.workforce && editingContact)
                  ? Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Form(
                          key: contactFormKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 12,
                                runSpacing: 10,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                alignment: WrapAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Update Contact',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                  SegmentedButton<String>(
                                    segments: const [
                                      ButtonSegment(
                                        value: 'email',
                                        icon: Icon(
                                          Icons.mail_outline,
                                          size: 16,
                                        ),
                                        label: Text('Email'),
                                      ),
                                      ButtonSegment(
                                        value: 'phone',
                                        icon: Icon(
                                          Icons.phone_outlined,
                                          size: 16,
                                        ),
                                        label: Text('Phone'),
                                      ),
                                    ],
                                    selected: {contactChannel},
                                    onSelectionChanged:
                                        awaitingContactOtp || busy
                                        ? null
                                        : (selected) {
                                            setState(() {
                                              contactChannel = selected.first;
                                              contactValueCtrl.clear();
                                            });
                                          },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              SmoothSwitcher(
                                alignment: Alignment.topLeft,
                                child: !awaitingContactOtp
                                    ? Column(
                                        key: const ValueKey(
                                          'contact-step-request',
                                        ),
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            contactChannel == 'email'
                                                ? 'Current email: ${email.isEmpty ? 'Not set' : email}'
                                                : 'Current phone: ${phone.isEmpty ? 'Not added yet' : phone}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.secondary,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          TextFormField(
                                            controller: contactValueCtrl,
                                            enabled: !busy,
                                            keyboardType:
                                                contactChannel == 'email'
                                                ? TextInputType.emailAddress
                                                : TextInputType.phone,
                                            decoration: InputDecoration(
                                              labelText:
                                                  contactChannel == 'email'
                                                  ? 'New email'
                                                  : 'New phone (E.164)',
                                              hintText:
                                                  contactChannel == 'email'
                                                  ? 'name@example.com'
                                                  : '+628123456789',
                                              filled: true,
                                              fillColor: Colors.white,
                                            ),
                                            validator: (v) =>
                                                _validateContactValue(
                                                  contactChannel,
                                                  v,
                                                ),
                                          ),
                                          const SizedBox(height: 12),
                                          TextFormField(
                                            controller: contactPasswordCtrl,
                                            enabled: !busy,
                                            obscureText: obscureContactPassword,
                                            decoration: InputDecoration(
                                              labelText: 'Current password',
                                              filled: true,
                                              fillColor: Colors.white,
                                              suffixIcon: IconButton(
                                                tooltip: obscureContactPassword
                                                    ? 'Show password'
                                                    : 'Hide password',
                                                onPressed: () => setState(
                                                  () => obscureContactPassword =
                                                      !obscureContactPassword,
                                                ),
                                                icon: Icon(
                                                  obscureContactPassword
                                                      ? Icons
                                                            .visibility_outlined
                                                      : Icons
                                                            .visibility_off_outlined,
                                                ),
                                              ),
                                            ),
                                            validator: (v) => (v ?? '').isEmpty
                                                ? 'Enter current password'
                                                : null,
                                          ),
                                          if (mfaEnabled) ...[
                                            const SizedBox(height: 12),
                                            TextFormField(
                                              controller: contactTotpCtrl,
                                              enabled: !busy,
                                              keyboardType:
                                                  TextInputType.number,
                                              decoration: const InputDecoration(
                                                labelText:
                                                    'Authenticator code (TOTP)',
                                                hintText: '6-digit code',
                                                filled: true,
                                                fillColor: Colors.white,
                                              ),
                                              validator: (v) =>
                                                  (v ?? '').trim().isEmpty
                                                  ? 'Enter authenticator code'
                                                  : null,
                                            ),
                                          ],
                                          const SizedBox(height: 10),
                                          const Text(
                                            'A 6-digit verification code will be sent to your new contact. Completing the update starts a 24-hour security cooling-off period.',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: AppColors.secondary,
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          Wrap(
                                            spacing: 10,
                                            runSpacing: 8,
                                            children: [
                                              FilledButton.icon(
                                                onPressed: busy || retryIn > 0
                                                    ? null
                                                    : () =>
                                                          _requestContactChange(
                                                            mfaEnabled,
                                                          ),
                                                icon: const Icon(
                                                  Icons.send_outlined,
                                                  size: 16,
                                                ),
                                                label: const Text(
                                                  'Send Verification Code',
                                                ),
                                              ),
                                              TextButton(
                                                onPressed: busy
                                                    ? null
                                                    : _closeContactEditor,
                                                child: const Text('Cancel'),
                                              ),
                                            ],
                                          ),
                                        ],
                                      )
                                    : Column(
                                        key: const ValueKey(
                                          'contact-step-verify',
                                        ),
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          IamMessage(
                                            'Enter the 6-digit verification code sent to ${contactValueCtrl.text.trim()}.',
                                          ),
                                          TextFormField(
                                            controller: contactOtpCtrl,
                                            enabled: !busy,
                                            keyboardType: TextInputType.number,
                                            decoration: const InputDecoration(
                                              labelText:
                                                  'Verification code (OTP)',
                                              hintText: '123456',
                                              filled: true,
                                              fillColor: Colors.white,
                                            ),
                                            validator: (v) =>
                                                (v ?? '').trim().isEmpty
                                                ? 'Enter verification code'
                                                : null,
                                          ),
                                          const SizedBox(height: 12),
                                          Wrap(
                                            spacing: 10,
                                            runSpacing: 8,
                                            children: [
                                              FilledButton.icon(
                                                onPressed: busy || retryIn > 0
                                                    ? null
                                                    : _verifyContactChange,
                                                icon: const Icon(
                                                  Icons.verified_outlined,
                                                  size: 16,
                                                ),
                                                label: const Text(
                                                  'Verify & Update',
                                                ),
                                              ),
                                              OutlinedButton(
                                                onPressed: busy
                                                    ? null
                                                    : () => setState(
                                                        () =>
                                                            awaitingContactOtp =
                                                                false,
                                                      ),
                                                child: const Text('Back'),
                                              ),
                                              TextButton(
                                                onPressed: busy
                                                    ? null
                                                    : _closeContactEditor,
                                                child: const Text('Cancel'),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );

    final devicesCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Active devices',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton.icon(
                  onPressed: busy ? null : load,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Load devices'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (devices?.isEmpty == true)
              const IamMessage('No active devices.'),
            for (final device in devices ?? <Json>[])
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.surfaceContainerHigh),
                ),
                child: Row(
                  children: [
                    Icon(
                      device['isCurrent'] == true
                          ? Icons.laptop_mac
                          : Icons.devices_outlined,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  '${device['device'] ?? 'Registered device'}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              if (device['isCurrent'] == true) ...[
                                const SizedBox(width: 8),
                                const StatusBadge('This device'),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              device['ipAddress']?.toString(),
                              device['lastActiveAt']?.toString(),
                            ].where((e) => (e ?? '').isNotEmpty).join(' · '),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.secondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: busy ? null : () => revoke(device),
                      child: const Text('Sign out'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );

    final securityCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Security Context',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            _ProfileSecurityTile(
              icon: Icons.phonelink_setup,
              title: 'Multi-Factor Auth',
              subtitle: mfaEnabled
                  ? 'Authenticator enabled'
                  : 'Not enrolled yet. Enable TOTP to protect privileged actions.',
            ),
            const SizedBox(height: 12),
            _ProfileSecurityTile(
              icon: Icons.vpn_key_outlined,
              title: 'Passkeys & recovery codes',
              subtitle: 'Unused recovery codes: $remainingCodes',
            ),
            if (passkeys.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text(
                  'No passkeys enrolled.',
                  style: TextStyle(fontSize: 12, color: AppColors.secondary),
                ),
              ),
            for (final pk in passkeys)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.key_outlined,
                  color: AppColors.primary,
                ),
                title: Text('${pk['label'] ?? 'Passkey'}'),
                subtitle: Text('${pk['credentialId'] ?? ''}'),
                trailing: TextButton(
                  onPressed: busy ? null : () => removePasskey(pk),
                  child: const Text('Remove'),
                ),
              ),
            SmoothExpand(
              visible: newRecoveryCodes != null,
              child: newRecoveryCodes == null
                  ? const SizedBox.shrink()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 8),
                        const IamMessage(
                          'Store these single-use recovery codes safely. They will not be shown again:',
                        ),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: SelectableText(newRecoveryCodes!.join('\n')),
                        ),
                      ],
                    ),
            ),
            const Divider(height: 18),
            if (!mfaEnabled)
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Text(
                  'Set up your authenticator before registering a passkey.',
                  style: TextStyle(fontSize: 12, color: AppColors.secondary),
                ),
              ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: cooling || mfaEnabled
                      ? null
                      : () => openSecurity('mfa'),
                  child: Text(
                    mfaEnabled
                        ? 'Authenticator enabled'
                        : 'Set up authenticator',
                  ),
                ),
                OutlinedButton(
                  onPressed: cooling || busy || !mfaEnabled
                      ? null
                      : registerPasskey,
                  child: const Text('Register passkey'),
                ),
                OutlinedButton(
                  onPressed: cooling || busy ? null : generateRecoveryCodes,
                  child: const Text('Generate recovery codes'),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    final lifecycleCard = Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.errorContainer, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Account Lifecycle',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            const Text(
              'Check wallet settlement eligibility and permanently close your account when ready.',
              style: TextStyle(color: AppColors.secondary, fontSize: 13),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, box) {
                final eligibilityPanel = Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.outlineVariant),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ArthaPay & Closure Check',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Verify whether any linked wallet or settlement blocks closure.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.secondary,
                        ),
                      ),
                      if (closureEligibility != null) ...[
                        const SizedBox(height: 8),
                        IamMessage(
                          closureEligibility!['eligible'] == true
                              ? 'Eligible to close account (wallet clear).'
                              : 'Not eligible: ${closureEligibility!['reason'] ?? 'pending settlement'}',
                          error: closureEligibility!['eligible'] != true,
                        ),
                      ],
                      const SizedBox(height: 16),
                      OutlinedButton(
                        onPressed: busy ? null : checkClosure,
                        child: Text(
                          closureLoadError != null
                              ? 'Retry eligibility check'
                              : 'Check closure eligibility',
                        ),
                      ),
                    ],
                  ),
                );
                final deletePanel = Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.errorContainer.withValues(alpha: 0.1),
                    border: Border.all(color: AppColors.errorContainer),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Deactivate & Close',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.error,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Permanently erase encryption keys and revoke all devices.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.secondary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed:
                            busy ||
                                cooling ||
                                closureEligibility?['eligible'] != true
                            ? null
                            : closeAccount,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.error,
                        ),
                        child: const Text('Close account'),
                      ),
                    ],
                  ),
                );
                if (box.maxWidth >= 700) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: eligibilityPanel),
                      const SizedBox(width: 24),
                      Expanded(child: deletePanel),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    eligibilityPanel,
                    const SizedBox(height: 16),
                    deletePanel,
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );

    final body = SingleChildScrollView(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 700 ? 16 : 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    api.workforce ? 'Identities' : 'Account',
                    style: const TextStyle(
                      color: AppColors.outline,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.chevron_right,
                    size: 16,
                    color: AppColors.outline,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.onSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, box) {
                  final wide = box.maxWidth >= 780;
                  final avatar = Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Material(
                        color: Colors.transparent,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _openPhotoDialog(avatarUrl),
                          child: CircleAvatar(
                            radius: 36,
                            backgroundColor: AppColors.surfaceContainerHigh,
                            backgroundImage: avatarBytes != null
                                ? MemoryImage(avatarBytes!)
                                : (avatarUrl.isNotEmpty
                                      ? NetworkImage(avatarUrl)
                                      : null),
                            child: (avatarBytes == null && avatarUrl.isEmpty)
                                ? const Icon(
                                    Icons.person,
                                    size: 34,
                                    color: AppColors.outline,
                                  )
                                : null,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 2,
                        right: 2,
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: Colors.green,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: -2,
                        right: -2,
                        child: Tooltip(
                          message: 'Update profile photo',
                          child: Material(
                            color: AppColors.primary,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => _openPhotoDialog(avatarUrl),
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.photo_camera_outlined,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                  final summary = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: Theme.of(context).textTheme.displaySmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        email.isEmpty ? '$userType Account' : email,
                        style: const TextStyle(
                          color: AppColors.secondary,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          StatusBadge(
                            status == 'Active' ? 'Active Identity' : status,
                          ),
                          if (shortId.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(100),
                              ),
                              child: Text(
                                'ID: $shortId',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                  final actions = Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    children: [
                      if (!api.workforce) ...[
                        OutlinedButton.icon(
                          onPressed: cooling
                              ? null
                              : () => openSecurity('password'),
                          icon: const Icon(Icons.lock_reset, size: 18),
                          label: const Text('Change password'),
                        ),
                        ElevatedButton.icon(
                          onPressed: () => context.go('/kyc'),
                          icon: const Icon(
                            Icons.verified_user_outlined,
                            size: 18,
                          ),
                          label: const Text('Identity verification'),
                        ),
                      ],
                      OutlinedButton.icon(
                        onPressed: busy
                            ? null
                            : () => run(() async {
                                await api.logout();
                                if (context.mounted) context.go('/login');
                              }),
                        icon: const Icon(Icons.logout, size: 18),
                        label: const Text('Sign out'),
                      ),
                    ],
                  );
                  if (wide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        avatar,
                        const SizedBox(width: 24),
                        Expanded(child: summary),
                        const SizedBox(width: 16),
                        actions,
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          avatar,
                          const SizedBox(width: 20),
                          Expanded(child: summary),
                        ],
                      ),
                      const SizedBox(height: 16),
                      actions,
                    ],
                  );
                },
              ),
              const SizedBox(height: 10),
              const Divider(height: 1, color: AppColors.surfaceContainerHigh),
              SmoothExpand(
                visible: avatarNotice != null,
                child: avatarNotice == null
                    ? const SizedBox.shrink()
                    : IamMessage(avatarNotice!),
              ),
              if (cooling)
                IamMessage('Security restrictions are active until $until.'),
              feedback(),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, box) {
                  if (box.maxWidth >= 880) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: Column(
                            children: [
                              personalCard,
                              const SizedBox(height: 16),
                              devicesCard,
                            ],
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(child: securityCard),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      personalCard,
                      const SizedBox(height: 16),
                      securityCard,
                      const SizedBox(height: 16),
                      devicesCard,
                    ],
                  );
                },
              ),
              if (!api.workforce) ...[
                const SizedBox(height: 16),
                lifecycleCard,
              ],
            ],
          ),
        ),
      ),
    );

    return Scaffold.maybeOf(context) == null
        ? Scaffold(body: SafeArea(child: body))
        : body;
  }

  Future<void> openSecurity(String action) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => _SecurityAction(action: action)),
    );
    if (mounted) await run(api.syncActor);
  }
}

class _SecurityAction extends StatefulWidget {
  const _SecurityAction({required this.action});

  final String action;

  @override
  State<_SecurityAction> createState() => _SecurityActionState();
}

class _SecurityActionState extends State<_SecurityAction> with IamActions {
  final form = GlobalKey<FormState>();
  final current = TextEditingController();
  final replacement = TextEditingController();
  final totp = TextEditingController();
  String? secret;

  Future<void> submit() => run(() async {
    if (!form.currentState!.validate()) return;
    switch (widget.action) {
      case 'password':
        await api.request(
          'POST',
          '/auth/password/change',
          body: {
            'currentPassword': current.text,
            'newPassword': replacement.text,
            'totpCode': totp.text.trim(),
          },
        );
      case 'mfa':
        if (secret == null) {
          final enrollment = object(
            await api.request('POST', '/auth/mfa/enroll'),
          );
          if (mounted) setState(() => secret = enrollment['secret'] as String?);
          return;
        }
        await api.request(
          'POST',
          '/auth/mfa/verify',
          body: {'code': totp.text.trim()},
        );
    }
    if (mounted) Navigator.of(context).pop();
  });

  @override
  void dispose() {
    for (final controller in [current, replacement, totp]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IamPage(
    title: widget.action == 'mfa' ? 'Set up authenticator' : 'Change password',
    child: Form(
      key: form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.action != 'mfa') ...[
            IamField('Current password', current, secret: true),
            IamField('New password', replacement, secret: true),
            IamField(
              'Authenticator code (if enabled)',
              totp,
              required: false,
              keyboard: TextInputType.number,
            ),
          ],
          if (widget.action == 'mfa' && secret != null) ...[
            const IamMessage(
              'Add this setup key to your authenticator as a time-based entry.',
            ),
            SelectableText(secret!),
            const SizedBox(height: 12),
            IamField(
              'Authenticator code',
              totp,
              keyboard: TextInputType.number,
            ),
          ],
          feedback(),
          FilledButton(
            onPressed: busy || retryIn > 0 ? null : submit,
            child: Text(
              widget.action == 'mfa' && secret == null
                  ? 'Get setup key'
                  : 'Confirm',
            ),
          ),
          TextButton(
            onPressed: busy ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    ),
  );
}

class _TotpDialog extends StatefulWidget {
  const _TotpDialog({required this.allowPasskey});

  final bool allowPasskey;
  static const passkey = 'use-passkey';

  @override
  State<_TotpDialog> createState() => _TotpDialogState();
}

class _TotpDialogState extends State<_TotpDialog> {
  final controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Verify privileged action'),
    content: TextField(
      controller: controller,
      obscureText: true,
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(labelText: 'Authenticator code'),
    ),
    actions: [
      if (widget.allowPasskey)
        TextButton(
          onPressed: () => Navigator.pop(context, _TotpDialog.passkey),
          child: const Text('Use passkey'),
        ),

      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, controller.text.trim()),
        child: const Text('Verify'),
      ),
    ],
  );
}

String? _formatMemberSince(dynamic raw) {
  final text = (raw ?? '').toString().trim();
  if (text.isEmpty) return null;
  final normalized = text.contains(' ') && !text.contains('T')
      ? text.replaceFirst(' ', 'T')
      : text;
  final parsed = DateTime.tryParse(normalized)?.toLocal();
  if (parsed == null) return null;
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${parsed.day} ${months[parsed.month - 1]} ${parsed.year}';
}

Color _statusColor(String status) => switch (status.toLowerCase()) {
  'active' || 'approved' || 'verified' => AppColors.success,
  'pending' || 'suspended' => AppColors.warning,
  'banned' || 'revoked' || 'rejected' => AppColors.error,
  _ => AppColors.info,
};

Color _kycColor(String status) => switch (status.toLowerCase()) {
  'approved' || 'verified' => AppColors.success,
  'rejected' || 'failed' => AppColors.error,
  'pending' || 'submitted' || 'in_review' || 'in review' => AppColors.warning,
  _ => AppColors.info,
};

String _kycSummary(String status) => switch (status.toLowerCase()) {
  'approved' || 'verified' => 'Identity verified',
  'rejected' || 'failed' => 'Action required',
  _ => 'Verification pending',
};

String _normalizeE164Phone(String raw) =>
    raw.trim().replaceAll(RegExp(r'[\s()-]+'), '');

String? _validateContactValue(String channel, String? raw) {
  final value = (raw ?? '').trim();
  if (value.isEmpty) {
    return channel == 'email'
        ? 'Enter a new email address'
        : 'Enter a new phone number';
  }
  if (channel == 'email') {
    final normalized = value.toLowerCase();
    final at = normalized.indexOf('@');
    if (at <= 0 || !normalized.substring(at + 1).contains('.')) {
      return 'Enter a valid email address';
    }
    return null;
  }
  final normalizedPhone = _normalizeE164Phone(value);
  if (!RegExp(r'^\+[1-9][0-9]{1,14}$').hasMatch(normalizedPhone)) {
    return 'Use E.164 format, e.g. +628123456789';
  }
  return null;
}

class _ProfileSecurityTile extends StatelessWidget {
  const _ProfileSecurityTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.surfaceContainerHigh),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.secondary,
                    fontSize: 12,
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
