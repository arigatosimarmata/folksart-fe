import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/governance_widgets.dart';

class NotificationCenterPage extends StatefulWidget {
  const NotificationCenterPage({super.key});
  @override
  State<NotificationCenterPage> createState() => _NotificationCenterPageState();
}

class _NotificationCenterPageState extends State<NotificationCenterPage> {
  String filter = 'All';
  final dismissed = <String>{}, read = <String>{};
  final alerts = const [
    (
      'login',
      'Security',
      'Suspicious Login Attempt Blocked',
      'Multiple failed attempts were detected for a demo identity.',
      'Just now',
    ),
    (
      'kyc',
      'KYC',
      'Document Verification Failed',
      'The identity document could not be read. A clearer copy is required.',
      '2 hours ago',
    ),
  ];
  final events = const [
    (
      'api',
      'System',
      'API Key Rotated Automatically',
      'The scheduled credential rotation completed.',
      'Today',
      '10:45 AM',
    ),
    (
      'password',
      'Security',
      'Password Policy Updated',
      'The organization password policy was updated.',
      'Today',
      '08:12 AM',
    ),
    (
      'approved',
      'KYC',
      'KYC Approved: Nexus Corp',
      'The identity verification review is complete.',
      'Yesterday',
      '4:30 PM',
    ),
    (
      'sync',
      'System',
      'Identity Sync Completed',
      'The directory synchronization completed.',
      'Yesterday',
      '2:00 AM',
    ),
  ];
  @override
  Widget build(BuildContext context) => GovernancePage(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: 'Notification Center',
          subtitle:
              'Review system alerts, security events, and compliance updates.',
          actions: [
            Wrap(
              spacing: 8,
              children: ['All', 'Security', 'KYC', 'System']
                  .map(
                    (s) => ChoiceChip(
                      label: Text(s),
                      selected: filter == s,
                      onSelected: (_) => setState(() => filter = s),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const DemoNotice(),
        const Text(
          'ACTION REQUIRED',
          style: TextStyle(
            fontSize: 12,
            color: AppColors.secondary,
            fontWeight: FontWeight.w600,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, box) {
            final visible = alerts
                .where(
                  (e) =>
                      !dismissed.contains(e.$1) &&
                      (filter == 'All' || e.$2 == filter),
                )
                .toList();
            if (visible.isEmpty) {
              return const GovernanceCard(
                child: Text(
                  'No action required for this category.',
                  style: TextStyle(fontSize: 14, color: AppColors.secondary),
                ),
              );
            }
            return Wrap(
              spacing: 24,
              runSpacing: 20,
              children: visible
                  .map(
                    (e) => SizedBox(
                      width: box.maxWidth > 950
                          ? (box.maxWidth - 24) / 2
                          : box.maxWidth,
                      child: GovernanceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  e.$2 == 'Security'
                                      ? Icons.gpp_maybe
                                      : Icons.badge_outlined,
                                  color: e.$2 == 'Security'
                                      ? AppColors.error
                                      : AppColors.primary,
                                ),
                                const SizedBox(width: 12),
                                StatusBadge(
                                  e.$2 == 'Security' ? 'Warning' : 'Pending',
                                ),
                                const Spacer(),
                                Text(
                                  e.$5,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.secondary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            Text(
                              e.$3,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              e.$4,
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.secondary,
                                height: 1.6,
                              ),
                            ),
                            const SizedBox(height: 24),
                            Wrap(
                              spacing: 12,
                              runSpacing: 8,
                              children: [
                                TextButton(
                                  onPressed: () =>
                                      setState(() => dismissed.add(e.$1)),
                                  child: const Text('Dismiss'),
                                ),
                                ElevatedButton(
                                  onPressed: () => context.go(
                                    e.$2 == 'KYC' ? '/kyc' : '/audit',
                                  ),
                                  child: Text(
                                    e.$2 == 'KYC'
                                        ? 'Manual Review'
                                        : 'Review Activity',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
        const SizedBox(height: 32),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () {
              setState(() => read.addAll(events.map((e) => e.$1)));
              showFeedback(context, 'Demo notifications marked as read.');
            },
            child: const Text('Mark all as read'),
          ),
        ),
        for (final day in ['Today', 'Yesterday']) ...[
          const SizedBox(height: 16),
          Text(
            day.toUpperCase(),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.secondary,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 16),
          ...events
              .where((e) => e.$5 == day && (filter == 'All' || e.$2 == filter))
              .map(
                (e) => Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: GovernanceCard(
                    child: InkWell(
                      onTap: () => setState(() => read.add(e.$1)),
                      borderRadius: BorderRadius.circular(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            margin: const EdgeInsets.only(top: 5),
                            decoration: BoxDecoration(
                              color: read.contains(e.$1)
                                  ? AppColors.surfaceContainerHigh
                                  : AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 20),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  e.$3,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: read.contains(e.$1)
                                        ? FontWeight.w400
                                        : FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  e.$4,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.secondary,
                                    height: 1.6,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  e.$6,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.secondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
        ],
      ],
    ),
  );
}
