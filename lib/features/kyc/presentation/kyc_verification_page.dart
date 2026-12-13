import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/governance_widgets.dart';

class KYCVerificationPage extends StatefulWidget {
  const KYCVerificationPage({super.key});
  @override
  State<KYCVerificationPage> createState() => _KYCVerificationPageState();
}

class _KYCVerificationPageState extends State<KYCVerificationPage> {
  String type = 'Passport';
  bool selected = false, complete = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      automaticallyImplyLeading: false,
      title: const Text(
        'Folksart IAM',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: AppColors.primary,
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () => context.go('/identities'),
          icon: const Icon(Icons.logout, size: 18),
          label: const Text('Save & Exit'),
        ),
        const SizedBox(width: 12),
      ],
    ),
    body: GovernancePage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PageHeading(
            title: 'Identity Verification',
            subtitle:
                'Complete your identity verification with clear documents and a guided review.',
          ),
          const SizedBox(height: 20),
          const DemoNotice(),
          LayoutBuilder(
            builder: (context, box) {
              final timeline = FormSection(
                title: 'Verification Status',
                subtitle: 'Track your progress through each step.',
                icon: Icons.verified_user_outlined,
                children: [
                  for (final (i, title) in [
                    'Personal Information',
                    'Government ID',
                    'Liveness Check',
                  ].indexed)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Column(
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: complete || i == 0
                                  ? AppColors.primaryContainer
                                  : i == 1
                                  ? AppColors.error
                                  : AppColors.surfaceContainerHigh,
                              child: Icon(
                                complete || i == 0
                                    ? Icons.check
                                    : i == 1
                                    ? Icons.priority_high
                                    : Icons.camera_alt_outlined,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                            if (i < 2)
                              Container(
                                width: 2,
                                height: 60,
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
                                title,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              StatusBadge(
                                complete || i == 0
                                    ? 'Approved'
                                    : i == 1
                                    ? 'Rejected'
                                    : 'Pending',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              );
              final upload = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!complete)
                    Container(
                      padding: const EdgeInsets.all(20),
                      margin: const EdgeInsets.only(bottom: 24),
                      decoration: BoxDecoration(
                        color: AppColors.errorContainer.withValues(alpha: .55),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.warning_amber_outlined,
                            color: AppColors.error,
                            size: 22,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Previous Upload Rejected',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.onErrorContainer,
                                  ),
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'The previous sample contained glare. Choose a clearer document to preview the next step.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.onErrorContainer,
                                    height: 1.6,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  FormSection(
                    title: complete
                        ? 'Verification Preview Complete'
                        : 'Update Identity Document',
                    subtitle: complete
                        ? 'Demo flow only. No real identity review was performed.'
                        : 'Step 2 of 3 · Government ID',
                    icon: Icons.badge_outlined,
                    children: [
                      if (complete)
                        const Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(
                            child: Icon(
                              Icons.check_circle_outline,
                              size: 64,
                              color: AppColors.success,
                            ),
                          ),
                        )
                      else ...[
                        DropdownButtonFormField<String>(
                          initialValue: type,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Document Type',
                          ),
                          items:
                              [
                                    'Passport',
                                    "Driver's License",
                                    'National ID Card',
                                  ]
                                  .map(
                                    (e) => DropdownMenuItem(
                                      value: e,
                                      child: Text(e),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (v) => setState(() {
                            type = v!;
                            selected = false;
                          }),
                        ),
                        const SizedBox(height: 24),
                        CustomPaint(
                          painter: _DashBorder(),
                          child: SizedBox(
                            width: double.infinity,
                            child: Padding(
                              padding: const EdgeInsets.all(28),
                              child: Column(
                                children: [
                                  Icon(
                                    selected
                                        ? Icons.task_alt
                                        : Icons.upload_file_outlined,
                                    size: 40,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    selected
                                        ? 'Sample document selected'
                                        : 'Preview a document upload',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'JPEG, PNG or PDF · Maximum 10 MB',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.secondary,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  OutlinedButton(
                                    onPressed: () =>
                                        setState(() => selected = !selected),
                                    child: Text(
                                      selected
                                          ? 'Remove Demo Document'
                                          : 'Use Demo Document',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        GovernanceCard(
                          padding: const EdgeInsets.all(20),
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
                              const SizedBox(height: 16),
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
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Row(
                                    children: [
                                      Icon(
                                        entry.$1,
                                        size: 18,
                                        color: AppColors.primary,
                                      ),
                                      const SizedBox(width: 12),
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
                        const SizedBox(height: 24),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            OutlinedButton(
                              onPressed: () => context.go('/identities'),
                              child: const Text('Cancel'),
                            ),
                            ElevatedButton(
                              onPressed: selected ? selfie : null,
                              child: const Text('Continue to Selfie'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Sample preview only. File selection, camera capture, and verification services are not connected.',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.secondary,
                            height: 1.6,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              );
              return box.maxWidth > 1000
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: timeline),
                        const SizedBox(width: 32),
                        Expanded(flex: 2, child: upload),
                      ],
                    )
                  : Column(
                      children: [timeline, const SizedBox(height: 24), upload],
                    );
            },
          ),
        ],
      ),
    ),
  );
  Future<void> selfie() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Liveness Check Preview'),
        content: const SizedBox(
          width: 350,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.face_retouching_natural,
                size: 80,
                color: AppColors.primary,
              ),
              SizedBox(height: 20),
              Text(
                'This is a UI preview. Your camera is not accessed and no biometric data is collected.',
                style: TextStyle(fontSize: 14, height: 1.6),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Complete Demo'),
          ),
        ],
      ),
    );
    if (result == true && mounted) setState(() => complete = true);
  }
}

class _DashBorder extends CustomPainter {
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
