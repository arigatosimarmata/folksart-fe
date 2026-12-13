import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';

import '../../../core/api/iam_api.dart';
import '../../../core/platform/file_picker.dart';
import '../../../core/platform/open_location.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/governance_widgets.dart';
import 'iam_widgets.dart';

class IamKyc extends StatefulWidget {
  const IamKyc({super.key, this.target});

  final String? target;

  @override
  State<IamKyc> createState() => _IamKycState();
}

class _IamKycState extends State<IamKyc> with IamActions {
  final userId = TextEditingController();
  final note = TextEditingController();
  final checkerTotp = TextEditingController();
  Json? current;
  String? loadedUserId;
  final documents = <({Json meta, Uint8List bytes})>[];
  String key = actionKey();
  String documentType = 'KTP';
  String decision = 'Verified';
  String uploadPhase =
      ''; // '', 'uploading', 'scanning', 'clean', 'infected', 'failed'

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
      if (mounted && id.isNotEmpty) load();
    });
  }

  Future<void> load() => run(() async {
    final requestedId = id;
    if (requestedId.isEmpty) return;
    final data = object(await api.request('GET', path));
    if (mounted && requestedId == id) {
      setState(() {
        loadedUserId = requestedId;
        current = data;
      });
    }
  });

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
    super.dispose();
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

    final step1Done = true;
    final step2Done =
        docsList.any((d) => d['bucketStage'] == 'clean') ||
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
            'Document Upload & AV Scan',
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
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: done
                        ? AppColors.primaryContainer
                        : failed
                        ? AppColors.error
                        : AppColors.surfaceContainerHigh,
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
        ],
      ],
    );

    final mainColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showAlert)
          Container(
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
                items: const [
                  DropdownMenuItem(value: 'KTP', child: Text('KTP')),
                  DropdownMenuItem(value: 'PASSPORT', child: Text('Passport')),
                  DropdownMenuItem(value: 'SELFIE', child: Text('Selfie')),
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
