import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';

import '../../../core/api/iam_api.dart';
import '../../../core/platform/file_picker.dart';
import '../../../core/platform/open_location.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/widgets/folksart_ui.dart';
import 'iam_widgets.dart';

class IamKyc extends StatefulWidget {
  const IamKyc({super.key, this.target});

  final String? target;

  @override
  State<IamKyc> createState() => _IamKycState();
}

class _IamKycState extends State<IamKyc> with IamActions {
  static const _docTypes = <(String, String)>[
    ('KTP', 'KTP (National ID)'),
    ('PASSPORT', 'Passport'),
    ('SELFIE', 'Selfie'),
    ('SELFIE_WITH_KTP', 'Selfie with KTP'),
    ('NPWP', 'NPWP (Tax ID)'),
    ('SIM', 'SIM (Driver License)'),
    ('KK', 'KK (Family Card)'),
    ('OTHER', 'Other Supporting Document'),
  ];

  static const _queueStatuses = <(String, String)>[
    ('Pending', 'Pending'),
    ('', 'All'),
    ('Verified', 'Verified'),
    ('Failed', 'Failed'),
    ('Suspicious', 'Suspicious'),
    ('Rejected_Infected', 'Rejected (AV)'),
  ];

  final userId = TextEditingController();
  final note = TextEditingController();
  final checkerTotp = TextEditingController();
  final nikCtrl = TextEditingController();
  final fullNameCtrl = TextEditingController();
  final birthPlaceCtrl = TextEditingController();
  final birthDateCtrl = TextEditingController();
  final addressCtrl = TextEditingController();
  final nationalityCtrl = TextEditingController(text: 'ID');
  final npwpCtrl = TextEditingController();
  final occupationCtrl = TextEditingController();

  Json? current;
  String? loadedUserId;
  final documents = <({Json meta, Uint8List bytes})>[];
  String key = actionKey();
  String profileKey = actionKey();
  String documentType = 'KTP';
  String decision = 'Verified';
  String gender = '';
  bool acceptKycConsent = false;
  String uploadPhase =
      ''; // '', 'uploading', 'scanning', 'clean', 'infected', 'failed'

  List<Json> queue = const [];
  bool queueLoading = false;
  String? queueError;
  String queueStatusFilter = 'Pending';
  int queuePage = 1;

  bool get reviewing => api.workforce;
  String get id =>
      reviewing ? userId.text.trim() : (api.actor?['id']?.toString() ?? '');
  String get path => '/users/${Uri.encodeComponent(id)}/kyc';
  bool hasScope(String scope) =>
      ((api.actor?['scopes'] as List?)?.contains(scope) ?? false);

  @override
  void initState() {
    super.initState();
    userId.text = widget.target ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (id.isNotEmpty) load();
      if (reviewing && hasScope('kyc:verification:read')) loadQueue();
    });
  }

  void _syncIdentityFromResponse(Json? data) {
    final identity = object(data?['identity']);
    if (identity.isEmpty) return;
    void setIfPresent(TextEditingController ctrl, String field) {
      final value = identity[field]?.toString().trim();
      if (value != null && value.isNotEmpty) ctrl.text = value;
    }

    setIfPresent(nikCtrl, 'nik');
    setIfPresent(fullNameCtrl, 'fullName');
    setIfPresent(birthPlaceCtrl, 'birthPlace');
    setIfPresent(birthDateCtrl, 'birthDate');
    setIfPresent(addressCtrl, 'address');
    setIfPresent(nationalityCtrl, 'nationality');
    setIfPresent(npwpCtrl, 'npwp');
    setIfPresent(occupationCtrl, 'occupation');
    final rawGender = (identity['gender'] ?? '').toString().trim().toUpperCase();
    if (const {'', 'M', 'F', 'OTHER'}.contains(rawGender)) {
      gender = rawGender;
    }
  }

  Future<void> load() => run(() async {
    final requestedId = id;
    if (requestedId.isEmpty) return;
    final data = object(await api.request('GET', path));
    if (mounted && requestedId == id) {
      setState(() {
        loadedUserId = requestedId;
        current = data;
        _syncIdentityFromResponse(data);
      });
    }
  });

  Future<void> loadQueue() async {
    if (!reviewing || !hasScope('kyc:verification:read')) return;
    setState(() {
      queueLoading = true;
      queueError = null;
    });
    try {
      final res = await api.request(
        'GET',
        '/kyc/verifications',
        query: {
          if (queueStatusFilter.isNotEmpty) 'status': queueStatusFilter,
          'page': queuePage,
          'limit': 20,
        },
      );
      if (!mounted) return;
      setState(() {
        queue = records(res);
        queueLoading = false;
      });
    } on IamFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        queueError = failure.message;
        queueLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        queueError = 'Failed to load KYC verification queue.';
        queueLoading = false;
      });
    }
  }

  Future<void> saveIdentityProfile() async {
    final cleanNik = nikCtrl.text.replaceAll(RegExp(r'\D'), '');
    final fullName = fullNameCtrl.text.trim();
    final birthDate = birthDateCtrl.text.trim();
    final cleanNpwp = npwpCtrl.text.trim().isEmpty
        ? ''
        : npwpCtrl.text.replaceAll(RegExp(r'\D'), '');
    if (cleanNik.length != 16) {
      setState(() {
        error = true;
        message = 'NIK must contain exactly 16 digits.';
      });
      return;
    }
    if (fullName.length < 2 || fullName.length > 128) {
      setState(() {
        error = true;
        message = 'Full name must be between 2 and 128 characters.';
      });
      return;
    }
    if (birthDate.isNotEmpty &&
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(birthDate)) {
      setState(() {
        error = true;
        message = 'Birth date must follow YYYY-MM-DD format.';
      });
      return;
    }
    if (cleanNpwp.isNotEmpty &&
        cleanNpwp.length != 15 &&
        cleanNpwp.length != 16) {
      setState(() {
        error = true;
        message = 'NPWP must contain 15 or 16 digits.';
      });
      return;
    }
    if (!acceptKycConsent) {
      setState(() {
        error = true;
        message = 'Confirm KYC data processing consent before saving.';
      });
      return;
    }

    await run(() async {
      final data = object(
        await api.request(
          'PUT',
          '$path/profile',
          key: profileKey,
          body: {
            'nik': cleanNik,
            'fullName': fullName,
            if (birthPlaceCtrl.text.trim().isNotEmpty)
              'birthPlace': birthPlaceCtrl.text.trim(),
            if (birthDate.isNotEmpty) 'birthDate': birthDate,
            if (addressCtrl.text.trim().isNotEmpty)
              'address': addressCtrl.text.trim(),
            if (gender.isNotEmpty) 'gender': gender,
            if (nationalityCtrl.text.trim().isNotEmpty)
              'nationality': nationalityCtrl.text.trim(),
            if (cleanNpwp.isNotEmpty) 'npwp': cleanNpwp,
            if (occupationCtrl.text.trim().isNotEmpty)
              'occupation': occupationCtrl.text.trim(),
            'acceptKycConsent': true,
            'consentVersion': '2026-12',
          },
        ),
      );
      if (!mounted) return;
      setState(() {
        current = data;
        loadedUserId = id;
        profileKey = actionKey();
        _syncIdentityFromResponse(data);
        error = false;
        message = 'Identity biodata saved and encrypted.';
      });
    });
  }

  Future<void> choose() async {
    try {
      final file = await pickLocalFile(
        accept: '.png,.jpg,.jpeg,.pdf',
        maxBytes: 10 * 1024 * 1024,
      );
      if (file == null || !mounted) return;
      final mime = switch (file.name.toLowerCase().split('.').last) {
        'png' => 'image/png',
        'jpg' || 'jpeg' => 'image/jpeg',
        'pdf' => 'application/pdf',
        _ => null,
      };
      if (mime == null || file.bytes.isEmpty) {
        throw const FormatException('Choose a nonempty PNG, JPEG or PDF.');
      }
      setState(() {
        documents.add((
          meta: {
            'docType': documentType,
            'fileName': file.name,
            'fileSize': file.bytes.length,
            'mimeType': mime,
            'sha256Hash': sha256.convert(file.bytes).toString(),
          },
          bytes: file.bytes,
        ));
        message = null;
        uploadPhase = '';
        key = actionKey();
      });
    } on FormatException catch (e) {
      if (mounted) {
        setState(() {
          message = e.message;
          error = true;
        });
      }
    }
  }

  Future<void> uploadAndScan() => run(
    () async {
      setState(() {
        uploadPhase = 'uploading';
        message = 'Requesting quarantine upload slot...';
        error = false;
      });
      for (final entry in List<({Json meta, Uint8List bytes})>.from(
        documents,
      )) {
        final urlData = object(
          await api.request('POST', '$path/upload-url', body: entry.meta),
        );
        final uploadUrl = urlData['uploadUrl']?.toString();
        if (uploadUrl == null || uploadUrl.isEmpty) {
          throw const IamFailure(
            503,
            'UPLOAD_UNAVAILABLE',
            'Quarantine upload URL was not issued.',
            {},
            null,
          );
        }
        if (mounted) {
          setState(() {
            uploadPhase = 'scanning';
            message =
                'Uploading ${entry.meta['fileName']} & scanning for malware...';
          });
        }
        final scan = object(
          await api.uploadBytes(
            uploadUrl,
            entry.bytes,
            contentType:
                entry.meta['mimeType']?.toString() ??
                'application/octet-stream',
          ),
        );
        if (scan['scanStatus'] == 'infected' ||
            scan['kycStatus'] == 'Rejected_Infected') {
          final refreshed = object(await api.request('GET', path));
          if (mounted) {
            setState(() {
              current = refreshed;
              uploadPhase = 'infected';
              documents.clear();
              key = actionKey();
              message =
                  'Document rejected during antivirus scan (${scan['threat'] ?? 'malware'}). Select clean documents for a new submission.';
              error = true;
            });
          }
          return;
        }
        if (!mounted) return;
        setState(() => documents.remove(entry));
      }
      final refreshed = object(await api.request('GET', path));
      if (mounted) {
        setState(() {
          current = refreshed;
          documents.clear();
          key = actionKey();
          uploadPhase = 'clean';
          message =
              'Documents scanned clean, encrypted, and queued for KYC review.';
        });
      }
    },
    handle: (failure) async {
      if (mounted) setState(() => uploadPhase = 'failed');
      return false;
    },
  );

  Future<void> submitMetadataOnly() => run(() async {
    final data = object(
      await api.request(
        'POST',
        path,
        body: [for (final d in documents) d.meta],
        key: key,
      ),
    );
    if (mounted) {
      setState(() {
        current = data;
        documents.clear();
        key = actionKey();
        message = 'Document metadata submitted.';
      });
    }
  });

  Future<void> downloadDoc(Json doc) => run(() async {
    final docId = doc['id']?.toString() ?? '';
    if (docId.isEmpty) return;
    final info = object(
      await api.request('GET', '/documents/${Uri.encodeComponent(docId)}'),
    );
    final url = info['downloadUrl']?.toString();
    if (url != null && url.isNotEmpty) {
      openLocation('/bff/v1$url');
      if (mounted) setState(() => message = 'Signed 60s download started.');
    }
  });

  Future<void> review({bool escalate = false, bool checker = false}) async {
    final reviewedUserId = loadedUserId;
    if (reviewedUserId == null || reviewedUserId != id) return;
    final target = '/users/${Uri.encodeComponent(reviewedUserId)}/kyc';
    if (!await confirmIam(
      context,
      escalate
          ? 'Escalate to 2nd Checker?'
          : (checker ? 'Record 2nd Checker Decision?' : 'Record KYC decision?'),
      escalate
          ? 'Flag this submission as high-risk for mandatory 2nd-checker review?'
          : 'Set the status to $decision?',
    )) {
      return;
    }
    if (!mounted || reviewedUserId != id) return;
    final idem = actionKey();
    Future<void> send() async {
      final Json data;
      if (escalate) {
        data = object(
          await api.request(
            'POST',
            '$target/escalate',
            body: {'note': note.text.trim()},
          ),
        );
      } else if (checker) {
        data = object(
          await api.request(
            'POST',
            '$target/check',
            body: {'status': decision, 'note': note.text.trim()},
            key: idem,
          ),
        );
      } else {
        data = object(
          await api.request(
            'PATCH',
            target,
            body: {'status': decision, 'note': note.text.trim()},
            key: idem,
          ),
        );
      }
      if (mounted) {
        setState(() {
          current = data;
          message = escalate
              ? 'Escalated to high-risk 2nd checker.'
              : 'Decision recorded.';
        });
        if (hasScope('kyc:verification:read')) loadQueue();
      }
    }

    await run(
      send,
      handle: (failure) async {
        if (failure.code != 'STEP_UP_MFA_REQUIRED') return false;
        checkerTotp.clear();
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Step-Up MFA required'),
            content: TextField(
              controller: checkerTotp,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Authenticator code',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Verify'),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted) return true;
        try {
          await api.request(
            'POST',
            '/auth/mfa/verify',
            body: {'code': checkerTotp.text.trim()},
          );
          await send();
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
  }

  @override
  void dispose() {
    userId.dispose();
    note.dispose();
    checkerTotp.dispose();
    nikCtrl.dispose();
    fullNameCtrl.dispose();
    birthPlaceCtrl.dispose();
    birthDateCtrl.dispose();
    addressCtrl.dispose();
    nationalityCtrl.dispose();
    npwpCtrl.dispose();
    occupationCtrl.dispose();
    super.dispose();
  }

  Widget _buildIdentitySummary(Json identity) {
    final birth = [
      identity['birthPlace']?.toString() ?? '',
      identity['birthDate']?.toString() ?? '',
    ].where((part) => part.isNotEmpty).join(', ');
    final tiles = <Widget>[
      if ((identity['nik'] ?? '').toString().isNotEmpty)
        InfoFieldTile(
          label: 'NIK',
          value: identity['nik'].toString(),
          icon: Icons.badge_outlined,
        ),
      if ((identity['fullName'] ?? '').toString().isNotEmpty)
        InfoFieldTile(
          label: 'Full Name',
          value: identity['fullName'].toString(),
          icon: Icons.person_outline,
        ),
      if (birth.isNotEmpty)
        InfoFieldTile(
          label: 'Birth Place & Date',
          value: birth,
          icon: Icons.cake_outlined,
        ),
      if ((identity['gender'] ?? '').toString().isNotEmpty)
        InfoFieldTile(
          label: 'Gender',
          value: identity['gender'].toString(),
          icon: Icons.wc_outlined,
        ),
      if ((identity['nationality'] ?? '').toString().isNotEmpty)
        InfoFieldTile(
          label: 'Nationality',
          value: identity['nationality'].toString(),
          icon: Icons.public_outlined,
        ),
      if ((identity['npwp'] ?? '').toString().isNotEmpty)
        InfoFieldTile(
          label: 'NPWP',
          value: identity['npwp'].toString(),
          icon: Icons.receipt_long_outlined,
        ),
      if ((identity['occupation'] ?? '').toString().isNotEmpty)
        InfoFieldTile(
          label: 'Occupation',
          value: identity['occupation'].toString(),
          icon: Icons.work_outline,
        ),
      if ((identity['address'] ?? '').toString().isNotEmpty)
        InfoFieldTile(
          label: 'Address',
          value: identity['address'].toString(),
          icon: Icons.home_outlined,
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Verified Identity Biodata',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
            StatusPill(
              label: 'Encrypted',
              color: AppColors.primary,
              icon: Icons.lock_outline,
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < tiles.length; i++) ...[
          tiles[i],
          if (i + 1 < tiles.length) const SizedBox(height: 8),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final submitted = current?['submittedAt'] != null;
    final status = current?['kycStatus']?.toString();
    final pendingUpload = records(
      current?['documents'],
    ).any((doc) => doc['uploadPending'] == true);
    final isHighRisk = current?['isHighRisk'] == true;
    final reviewedBy = current?['reviewedBy']?.toString();
    final checkerId = current?['checkerId']?.toString();
    final actorId = api.actor?['id']?.toString();
    final docsList = current == null
        ? const <Json>[]
        : records(current!['documents']);
    final showAlert =
        status == 'Rejected_Infected' ||
        status == 'Failed' ||
        status == 'Suspicious' ||
        (current?['rejectionReason'] ?? '').toString().isNotEmpty;

    final hasIdentity =
        current?['hasIdentity'] == true || object(current?['identity']).isNotEmpty;
    final identityData = object(current?['identity']);
    final step1Done = true;
    final step2Done =
        docsList.any((d) => d['bucketStage'] == 'clean') ||
        hasIdentity ||
        status == 'Verified';
    final step2Rejected = status == 'Rejected_Infected';
    final step3Approved = status == 'Verified';
    final step3Rejected = status == 'Failed' || status == 'Suspicious';

    final timeline = FormSection(
      title: 'Verification Status',
      subtitle: 'Track your identity verification progress and uploaded files.',
      icon: Icons.verified_user_outlined,
      children: [
        for (final (i, label, badge, done, failed) in [
          ('Account Registered', 'Approved', step1Done, false),
          (
            'Biodata, Upload & AV Scan',
            step2Rejected
                ? 'Rejected'
                : step2Done
                ? 'Approved'
                : 'Pending',
            step2Done,
            step2Rejected,
          ),
          (
            'Compliance Review',
            step3Approved
                ? 'Approved'
                : step3Rejected
                ? 'Rejected'
                : 'Pending',
            step3Approved,
            step3Rejected,
          ),
        ].indexedWidgetData)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  AnimatedContainer(
                    duration: AppMotion.duration(context, AppMotion.micro),
                    curve: AppMotion.standardCurve,
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done
                          ? AppColors.primaryContainer
                          : failed
                          ? AppColors.error
                          : AppColors.surfaceContainerHigh,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      done
                          ? Icons.check
                          : failed
                          ? Icons.priority_high
                          : Icons.hourglass_bottom,
                      color: done || failed
                          ? Colors.white
                          : AppColors.onSurfaceVariant,
                      size: 16,
                    ),
                  ),
                  if (i < 2)
                    Container(
                      width: 2,
                      height: 44,
                      color: AppColors.surfaceContainerHigh,
                    ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    StatusBadge(badge),
                  ],
                ),
              ),
            ],
          ),
        if (current case final state?) ...[
          const Divider(height: 28),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Status: ${state['submittedAt'] == null && state['kycStatus'] != 'Verified' ? 'Not submitted' : state['kycStatus']}${isHighRisk ? ' · High Risk' : ''}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              [
                if ((state['rejectionReason'] ?? '').toString().isNotEmpty)
                  'Note: ${state['rejectionReason']}',
                if (reviewedBy != null) 'L1: $reviewedBy',
                if (checkerId != null) 'Checker: $checkerId',
              ].join(' · '),
            ),
          ),
          for (final doc in docsList)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.surfaceContainerHigh),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.description_outlined,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${doc['fileName'] ?? doc['docType']}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${doc['docType']} · ${doc['mimeType']} · stage: ${doc['bucketStage'] ?? 'quarantine'}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (reviewing &&
                      hasScope('kyc:document:download') &&
                      doc['bucketStage'] == 'clean')
                    OutlinedButton(
                      onPressed: busy ? null : () => downloadDoc(doc),
                      child: const Text('Download'),
                    ),
                ],
              ),
            ),
          if (identityData.isNotEmpty) _buildIdentitySummary(identityData),
        ],
      ],
    );

    final mainColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SmoothExpand(
          visible: showAlert,
          child: showAlert
              ? Container(
                  padding: const EdgeInsets.all(20),
                  margin: const EdgeInsets.only(bottom: 24),
                  decoration: BoxDecoration(
                    color: AppColors.errorContainer.withValues(alpha: .55),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.warning_amber_outlined,
                        color: AppColors.error,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              status == 'Rejected_Infected'
                                  ? 'Document Rejected During Scan'
                                  : 'Verification Attention Required',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.onErrorContainer,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              status == 'Rejected_Infected'
                                  ? 'Malware scan failed. Remove affected files and upload a clean document.'
                                  : 'Review the status note and submit updated verification documents.',
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.onErrorContainer,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
        if (pendingUpload && status == 'Pending')
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: IamMessage(
              reviewing
                  ? 'Finish scanning the pending files before recording a decision.'
                  : 'Select the same pending files again to resume the upload.',
            ),
          ),
        if (reviewing && hasScope('kyc:verification:read'))
          FormSection(
            title: 'Verification Queue',
            subtitle:
                'Filter tenant KYC submissions and select a customer to inspect.',
            icon: Icons.queue_outlined,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in _queueStatuses)
                    FilterChip(
                      label: Text(item.$2),
                      selected: queueStatusFilter == item.$1,
                      onSelected: queueLoading
                          ? null
                          : (_) {
                              setState(() {
                                queueStatusFilter = item.$1;
                                queuePage = 1;
                              });
                              loadQueue();
                            },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: queueLoading ? null : loadQueue,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Refresh queue'),
                  ),
                  if (queueLoading) ...[
                    const SizedBox(width: 12),
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ],
                ],
              ),
              if (queueError != null) ...[
                const SizedBox(height: 12),
                IamMessage(queueError!, error: true),
              ],
              if (!queueLoading && queue.isEmpty && queueError == null) ...[
                const SizedBox(height: 12),
                const Text(
                  'No KYC submissions match the selected filter.',
                  style: TextStyle(fontSize: 13, color: AppColors.secondary),
                ),
              ],
              AnimatedOpacity(
                duration: AppMotion.duration(context, AppMotion.micro),
                curve: AppMotion.standardCurve,
                opacity: queueLoading ? 0.55 : 1.0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final item in queue) ...[
                      const SizedBox(height: 10),
                      InteractiveSurface(
                        borderRadius: BorderRadius.circular(10),
                        padding: const EdgeInsets.all(12),
                        color: AppColors.surfaceContainerLow,
                        selected: loadedUserId == item['userId']?.toString(),
                        hoverLift: false,
                        onTap: busy
                            ? null
                            : () {
                                final itemUid =
                                    item['userId']?.toString() ?? '';
                                if (itemUid.isEmpty) return;
                                setState(() {
                                  userId.text = itemUid;
                                  current = null;
                                  loadedUserId = null;
                                  note.clear();
                                });
                                load();
                              },
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item['userId']?.toString() ??
                                        'Unknown user',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    [
                                      'Status: ${item['kycStatus'] ?? 'Pending'}',
                                      if (item['hasIdentity'] == true)
                                        'Biodata provided',
                                      if (item['isHighRisk'] == true)
                                        'High Risk',
                                      if ((item['submittedAt'] ?? '')
                                          .toString()
                                          .isNotEmpty)
                                        'Submitted: ${item['submittedAt']}',
                                    ].join(' · '),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.secondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right,
                              size: 18,
                              color: AppColors.secondary,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        if (reviewing)
          FormSection(
            title: 'Compliance Review',
            subtitle:
                'Load customer KYC submission, inspect clean files, and record decisions.',
            icon: Icons.fact_check_outlined,
            children: [
              IamField(
                'User ID',
                userId,
                required: false,
                enabled: !busy,
                onChanged: (_) => setState(() {
                  current = null;
                  loadedUserId = null;
                  note.clear();
                  decision = 'Verified';
                }),
              ),
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () {
                        if (id.isEmpty) return;
                        setState(() => current = null);
                        load();
                      },
                child: const Text('Load verification'),
              ),
              if (!pendingUpload &&
                  submitted &&
                  status == 'Pending' &&
                  !isHighRisk &&
                  hasScope('kyc:verification:decide_l1')) ...[
                const SizedBox(height: 20),
                DropdownButtonFormField<String>(
                  initialValue: decision,
                  decoration: const InputDecoration(labelText: 'Decision'),
                  items: const [
                    DropdownMenuItem(
                      value: 'Verified',
                      child: Text('Verified'),
                    ),
                    DropdownMenuItem(value: 'Failed', child: Text('Failed')),
                    DropdownMenuItem(
                      value: 'Suspicious',
                      child: Text('Suspicious'),
                    ),
                  ],
                  onChanged: busy
                      ? null
                      : (value) =>
                            setState(() => decision = value ?? 'Verified'),
                ),
                const SizedBox(height: 16),
                IamField('Review note', note, required: false),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed: busy ? null : () => review(),
                      child: const Text('Record decision'),
                    ),
                    OutlinedButton(
                      onPressed: busy ? null : () => review(escalate: true),
                      child: const Text('Escalate high-risk'),
                    ),
                  ],
                ),
              ],
              if (!pendingUpload &&
                  submitted &&
                  status == 'Pending' &&
                  isHighRisk &&
                  hasScope('kyc:verification:decide_checker') &&
                  reviewedBy != actorId) ...[
                const SizedBox(height: 20),
                const IamMessage(
                  'High-risk submission awaiting 2nd-checker decision.',
                ),
                DropdownButtonFormField<String>(
                  initialValue: decision,
                  decoration: const InputDecoration(
                    labelText: '2nd Checker Decision',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'Verified',
                      child: Text('Verified'),
                    ),
                    DropdownMenuItem(value: 'Failed', child: Text('Failed')),
                    DropdownMenuItem(
                      value: 'Suspicious',
                      child: Text('Suspicious'),
                    ),
                  ],
                  onChanged: busy
                      ? null
                      : (value) =>
                            setState(() => decision = value ?? 'Verified'),
                ),
                const SizedBox(height: 16),
                IamField('Checker note', note, required: false),
                FilledButton(
                  onPressed: busy ? null : () => review(checker: true),
                  child: const Text('Record 2nd Checker Decision'),
                ),
              ],
            ],
          ),
        if (!reviewing && status != 'Verified')
          FormSection(
            title: 'Identity Biodata (KTP / NIK)',
            subtitle:
                'Encrypted at rest with your consent and checked for active duplicate NIKs.',
            icon: Icons.fingerprint_outlined,
            children: [
              IamField(
                'NIK (16 digits)',
                nikCtrl,
                keyboard: TextInputType.number,
                enabled: !busy,
              ),
              IamField('Full name (per KTP)', fullNameCtrl, enabled: !busy),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 520;
                  final placeField = IamField(
                    'Birth place',
                    birthPlaceCtrl,
                    required: false,
                    enabled: !busy,
                  );
                  final dateField = IamField(
                    'Birth date (YYYY-MM-DD)',
                    birthDateCtrl,
                    required: false,
                    enabled: !busy,
                  );
                  if (!wide) {
                    return Column(children: [placeField, dateField]);
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: placeField),
                      const SizedBox(width: 12),
                      Expanded(child: dateField),
                    ],
                  );
                },
              ),
              DropdownButtonFormField<String>(
                initialValue: gender,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Gender'),
                items: const [
                  DropdownMenuItem(value: '', child: Text('Select gender')),
                  DropdownMenuItem(value: 'M', child: Text('Male (M)')),
                  DropdownMenuItem(value: 'F', child: Text('Female (F)')),
                  DropdownMenuItem(value: 'OTHER', child: Text('Other')),
                ],
                onChanged: busy
                    ? null
                    : (value) => setState(() => gender = value ?? ''),
              ),
              const SizedBox(height: 16),
              IamField(
                'Nationality',
                nationalityCtrl,
                required: false,
                enabled: !busy,
              ),
              IamField(
                'NPWP (15 or 16 digits, optional)',
                npwpCtrl,
                required: false,
                keyboard: TextInputType.number,
                enabled: !busy,
              ),
              IamField(
                'Occupation (optional)',
                occupationCtrl,
                required: false,
                enabled: !busy,
              ),
              IamField(
                'Residential address',
                addressCtrl,
                required: false,
                enabled: !busy,
              ),
              CheckboxListTile(
                key: const Key('kyc-consent-checkbox'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: acceptKycConsent,
                onChanged: busy
                    ? null
                    : (value) =>
                          setState(() => acceptKycConsent = value ?? false),
                title: const Text(
                  'I consent to encrypted processing of my KTP/NIK and KYC documents.',
                  style: TextStyle(fontSize: 13),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: busy ? null : saveIdentityProfile,
                icon: busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.lock_outline, size: 18),
                label: const Text('Save identity biodata'),
              ),
            ],
          ),
        if (!reviewing &&
            status != 'Verified' &&
            !(submitted &&
                status == 'Pending' &&
                uploadPhase != 'failed'))
          FormSection(
            title: 'Update Identity Document',
            subtitle:
                'KYC documents are uploaded to quarantine, scanned for malware, and encrypted before review.',
            icon: Icons.badge_outlined,
            children: [
              DropdownButtonFormField<String>(
                initialValue: documentType,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Document type'),
                items: [
                  for (final entry in _docTypes)
                    DropdownMenuItem(
                      value: entry.$1,
                      child: Text(entry.$2),
                    ),
                ],
                onChanged: busy
                    ? null
                    : (value) => setState(() => documentType = value ?? 'KTP'),
              ),
              const SizedBox(height: 20),
              CustomPaint(
                painter: _KycDashBorder(),
                child: SizedBox(
                  width: double.infinity,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(
                          documents.isNotEmpty
                              ? Icons.task_alt
                              : Icons.upload_file_outlined,
                          size: 40,
                          color: AppColors.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          documents.isNotEmpty
                              ? '${documents.length} document(s) ready to upload'
                              : 'Select a document to upload & scan',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'JPEG, PNG or PDF · Maximum 10 MB',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.secondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton(
                          onPressed: busy || documents.length >= 10
                              ? null
                              : choose,
                          child: const Text('Choose document'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (documents.isNotEmpty) const SizedBox(height: 16),
              for (final entry in documents)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.insert_drive_file_outlined,
                    color: AppColors.primary,
                  ),
                  title: Text('${entry.meta['fileName']}'),
                  subtitle: Text(
                    '${entry.meta['docType']} · ${entry.meta['fileSize']} bytes',
                  ),
                  trailing: IconButton(
                    tooltip: 'Remove',
                    onPressed: busy
                        ? null
                        : () => setState(() {
                            documents.remove(entry);
                            key = actionKey();
                          }),
                    icon: const Icon(Icons.close),
                  ),
                ),
              const SizedBox(height: 20),
              GovernanceCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Avoid Common Errors',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final entry in [
                      (
                        Icons.lightbulb_outline,
                        'Good lighting · Avoid glare',
                      ),
                      (
                        Icons.crop_free,
                        'All corners visible · Keep the full document',
                      ),
                      (
                        Icons.center_focus_strong,
                        'Sharp focus · Keep text readable',
                      ),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            Icon(entry.$1, size: 18, color: AppColors.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                entry.$2,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.secondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton(
                    onPressed: busy || documents.isEmpty ? null : uploadAndScan,
                    child: Text(
                      uploadPhase == 'failed' || uploadPhase == 'infected'
                          ? 'Retry upload & AV scan'
                          : 'Upload & scan document',
                    ),
                  ),
                  OutlinedButton(
                    onPressed: busy || documents.isEmpty || pendingUpload
                        ? null
                        : submitMetadataOnly,
                    child: const Text('Submit metadata only'),
                  ),
                ],
              ),
            ],
          ),
        feedback(),
      ],
    );

    final body = GovernancePage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeading(
            title: reviewing
                ? 'Review Identity Verification'
                : 'Identity Verification',
            subtitle: reviewing
                ? 'Review customer identity verification documents and record compliance decisions.'
                : 'Complete your identity verification with clear documents and a guided review.',
            actions: [
              if (!reviewing)
                OutlinedButton.icon(
                  onPressed: busy ? null : load,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Refresh status'),
                ),
            ],
          ),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (context, box) => box.maxWidth >= 880
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: timeline),
                      const SizedBox(width: 28),
                      Expanded(flex: 2, child: mainColumn),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      timeline,
                      const SizedBox(height: 24),
                      mainColumn,
                    ],
                  ),
          ),
        ],
      ),
    );

    return Scaffold.maybeOf(context) == null
        ? Scaffold(body: SafeArea(child: body))
        : body;
  }
}

extension on List<(String, String, bool, bool)> {
  Iterable<(int, String, String, bool, bool)> get indexedWidgetData sync* {
    for (var i = 0; i < length; i++) {
      final item = this[i];
      yield (i, item.$1, item.$2, item.$3, item.$4);
    }
  }
}

class _KycDashBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)),
      );
    final paint = Paint()
      ..color = AppColors.primaryContainer
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in path.computeMetrics()) {
      for (double start = 0; start < metric.length; start += 12) {
        canvas.drawPath(metric.extractPath(start, start + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
