import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/widgets/governance_widgets.dart';
import '../data/identity_workspace.dart';

class IdentityDetailPage extends StatelessWidget {
  final String identityId;
  const IdentityDetailPage({super.key, required this.identityId});
  @override
  Widget build(BuildContext context) {
    final workspace = IdentityWorkspace.instance;
    return ListenableBuilder(
      listenable: workspace,
      builder: (context, _) {
        final item = workspace.find(identityId);
        if (item == null) {
          return Center(
            child: TextButton(
              onPressed: () => context.go('/identities'),
              child: const Text('Identity not found · Back to directory'),
            ),
          );
        }
        return GovernancePage(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextButton.icon(
                onPressed: () => context.go('/identities'),
                icon: const Icon(Icons.arrow_back, size: 16),
                label: const Text('Identities Directory'),
                style: TextButton.styleFrom(alignment: Alignment.centerLeft),
              ),
              const SizedBox(height: 16),
              PageHeading(
                title: item.name,
                subtitle: '${item.email}   ·   ${item.id}',
                actions: [
                  OutlinedButton.icon(
                    onPressed: () => context.go('/identities/${item.id}/audit'),
                    icon: const Icon(Icons.history, size: 18),
                    label: const Text('Audit Trail'),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => context.go('/identities/${item.id}/edit'),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit User'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const DemoNotice(),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusBadge(item.status),
                  StatusBadge(item.persona),
                  StatusBadge(item.role),
                ],
              ),
              const SizedBox(height: 24),
              ResponsiveMetrics(
                children: [
                  MetricCard(
                    label: 'Access Scope',
                    value: item.persona == 'INTERNAL' ? 'Global' : 'Tenant',
                    detail: item.tenant,
                    icon: Icons.domain_outlined,
                  ),
                  MetricCard(
                    label: 'Active Devices',
                    value: '${item.devices} / ${item.quota}',
                    detail: 'Concurrent session limit',
                    icon: Icons.devices,
                  ),
                  MetricCard(
                    label: 'MFA',
                    value: item.mfa ? 'Required' : 'Optional',
                    detail: 'Enrollment policy',
                    icon: Icons.verified_user_outlined,
                    color: AppColors.success,
                  ),
                  const MetricCard(
                    label: 'Environment',
                    value: 'Demo',
                    detail: 'Session-only changes',
                    icon: Icons.science_outlined,
                    color: AppColors.secondary,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              LayoutBuilder(
                builder: (context, box) {
                  final personal = FormSection(
                    title: 'Personal Information',
                    subtitle: 'Identity profile and organization context.',
                    icon: Icons.badge_outlined,
                    children: [
                      _information('FULL NAME', item.name),
                      _information(
                        'USERNAME',
                        item.username.isEmpty ? 'Not set' : item.username,
                      ),
                      _information('EMAIL', item.email),
                      _information('DEPARTMENT', item.department),
                      _information('ORGANIZATION', item.tenant),
                    ],
                  );
                  final governance = FormSection(
                    title: 'Role & Access Governance',
                    subtitle: 'Current role and directory classification.',
                    icon: Icons.admin_panel_settings_outlined,
                    children: [
                      _information('ASSIGNED ROLE', item.role),
                      _information('IDENTITY PERSONA', item.persona),
                      _information(
                        'APPLICATION SCOPE',
                        item.persona == 'INTERNAL'
                            ? 'Enterprise console'
                            : 'Organization portal',
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => context.go('/roles'),
                        icon: const Icon(Icons.open_in_new, size: 16),
                        label: const Text('View Permission Matrix'),
                      ),
                    ],
                  );
                  return box.maxWidth > 900
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: personal),
                            const SizedBox(width: 24),
                            Expanded(child: governance),
                          ],
                        )
                      : Column(
                          children: [
                            personal,
                            const SizedBox(height: 24),
                            governance,
                          ],
                        );
                },
              ),
              const SizedBox(height: 24),
              FormSection(
                title: 'Security & Active Device Sessions',
                subtitle: 'Device entries below are local demo records.',
                icon: Icons.devices_outlined,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${item.devices} active of ${item.quota} allowed',
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                      TextButton(
                        onPressed: item.devices == 0
                            ? null
                            : () async {
                                final yes = await showDialog<bool>(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: const Text('End all sessions?'),
                                    content: const Text(
                                      'All demo devices for this identity will be signed out.',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, false),
                                        child: const Text('Cancel'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: const Text('End Sessions'),
                                      ),
                                    ],
                                  ),
                                );
                                if (yes == true && context.mounted) {
                                  workspace.revoke(item);
                                  showFeedback(
                                    context,
                                    'All demo sessions ended.',
                                  );
                                }
                              },
                        child: const Text('Revoke All Sessions'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  AnimatedSwitcher(
                    duration: AppMotion.duration(context, AppMotion.listExit),
                    transitionBuilder: (child, animation) => SizeTransition(
                      sizeFactor: animation,
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: Column(
                      key: ValueKey(item.devices),
                      children: item.devices == 0
                          ? [
                              const Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'No active device sessions',
                                  style: TextStyle(color: AppColors.secondary),
                                ),
                              ),
                            ]
                          : List.generate(
                              item.devices,
                              (i) => Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: AppColors.surfaceContainerHigh,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      i == 0
                                          ? Icons.laptop_mac
                                          : Icons.smartphone,
                                      color: AppColors.primary,
                                      size: 24,
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            i == 0
                                                ? 'Desktop browser'
                                                : 'Mobile device ${i + 1}',
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const Text(
                                            'Demo device · Active this session',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: AppColors.secondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Revoke device ${i + 1}',
                                      onPressed: () {
                                        workspace.revoke(item, all: false);
                                        showFeedback(
                                          context,
                                          'Demo device session ended.',
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.logout,
                                        size: 18,
                                        color: AppColors.error,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              FormSection(
                title: 'Account Lifecycle',
                subtitle: 'Control access while retaining the identity record.',
                icon: Icons.manage_accounts_outlined,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      OutlinedButton(
                        onPressed: () {
                          workspace.setStatus(
                            item,
                            item.status == 'Active' ? 'Suspended' : 'Active',
                          );
                          showFeedback(
                            context,
                            'Demo identity is now ${item.status.toLowerCase()}.',
                          );
                        },
                        child: Text(
                          item.status == 'Active'
                              ? 'Suspend Account'
                              : 'Reactivate Account',
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () =>
                            context.go('/identities/${item.id}/edit'),
                        child: const Text('Manage Status'),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _information(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.secondary,
            letterSpacing: .5,
          ),
        ),
        const SizedBox(height: 6),
        Text(value, style: const TextStyle(fontSize: 14)),
      ],
    ),
  );
}

class IdentityAuditPage extends StatefulWidget {
  final String? identityId;
  const IdentityAuditPage({super.key, this.identityId});
  @override
  State<IdentityAuditPage> createState() => _IdentityAuditPageState();
}

class _IdentityAuditPageState extends State<IdentityAuditPage> {
  final workspace = IdentityWorkspace.instance;
  String search = '', filter = 'All statuses';
  IdentityEvent? selected;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: workspace,
    builder: (context, _) {
      final item = widget.identityId == null
          ? null
          : workspace.find(widget.identityId!);
      final events = workspace.events
          .where(
            (e) =>
                (widget.identityId == null ||
                    e.identityId == widget.identityId) &&
                (filter == 'All statuses' || e.status == filter) &&
                '${e.title} ${e.detail}'.toLowerCase().contains(
                  search.toLowerCase(),
                ),
          )
          .toList();
      final current = events.contains(selected) ? selected : events.firstOrNull;
      return GovernancePage(
        maxWidth: 1600,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextButton.icon(
              onPressed: () => context.go(
                item == null ? '/identities' : '/identities/${item.id}',
              ),
              icon: const Icon(Icons.arrow_back, size: 16),
              label: Text(
                item == null ? 'Identities Directory' : 'Back to User Details',
              ),
              style: TextButton.styleFrom(alignment: Alignment.centerLeft),
            ),
            const SizedBox(height: 16),
            PageHeading(
              title: 'Audit Trail & Activity Logs',
              subtitle: item == null
                  ? 'Review demo activity across your identity directory.'
                  : item.name,
              actions: [
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(
                        text: const JsonEncoder.withIndent(
                          '  ',
                        ).convert(events.map((e) => e.toJson()).toList()),
                      ),
                    );
                    if (context.mounted) {
                      showFeedback(context, 'Demo audit log copied as JSON.');
                    }
                  },
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Copy Event Log'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const DemoNotice(),
            ResponsiveMetrics(
              children: [
                MetricCard(
                  label: 'Total Events',
                  value: '${events.length}',
                  detail: 'Matching local activity',
                  icon: Icons.history,
                ),
                MetricCard(
                  label: 'Successful',
                  value: '${events.where((e) => e.status == 'Success').length}',
                  detail: 'Completed operations',
                  icon: Icons.check_circle_outline,
                  color: AppColors.success,
                ),
                MetricCard(
                  label: 'Session Revocations',
                  value: '${events.where((e) => e.status == 'Revoked').length}',
                  detail: 'Device session changes',
                  icon: Icons.phonelink_erase,
                  color: AppColors.warning,
                ),
                MetricCard(
                  label: 'Pending',
                  value: '${events.where((e) => e.status == 'Pending').length}',
                  detail: 'Requested actions',
                  icon: Icons.pending_actions,
                  color: AppColors.info,
                ),
              ],
            ),
            const SizedBox(height: 24),
            GovernanceCard(
              padding: const EdgeInsets.all(16),
              child: LayoutBuilder(
                builder: (context, box) => Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: box.maxWidth > 700
                          ? box.maxWidth - 220
                          : box.maxWidth,
                      child: TextField(
                        onChanged: (v) => setState(() => search = v),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search, size: 20),
                          hintText: 'Search events...',
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 200,
                      child: DropdownButtonFormField<String>(
                        initialValue: filter,
                        isExpanded: true,
                        decoration: const InputDecoration(),
                        items:
                            [
                                  'All statuses',
                                  'Success',
                                  'Elevated',
                                  'Warning',
                                  'Pending',
                                  'Revoked',
                                ]
                                .map(
                                  (s) => DropdownMenuItem(
                                    value: s,
                                    child: Text(
                                      s,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                )
                                .toList(),
                        onChanged: (v) => setState(() => filter = v!),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            LayoutBuilder(
              builder: (context, box) {
                final timeline = GovernanceCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'AUDIT EVENT TIMELINE',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      if (events.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(32),
                          child: Text('No matching events'),
                        ),
                      ...events.map(
                        (event) => Material(
                          color: identical(event, current)
                              ? AppColors.surfaceContainerLow
                              : Colors.white,
                          child: InkWell(
                            onTap: () => setState(() => selected = event),
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.history,
                                    color: AppColors.primary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          event.title,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          event.detail,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.secondary,
                                            height: 1.6,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        Wrap(
                                          spacing: 12,
                                          runSpacing: 8,
                                          children: [
                                            StatusBadge(event.status),
                                            Text(
                                              '${event.time.toUtc().toIso8601String().substring(0, 19)} UTC',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: AppColors.secondary,
                                              ),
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
                        ),
                      ),
                    ],
                  ),
                );
                final inspector = GovernanceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Event Payload Inspector',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Copy selected event',
                            onPressed: current == null
                                ? null
                                : () async {
                                    await Clipboard.setData(
                                      ClipboardData(
                                        text: jsonEncode(current.toJson()),
                                      ),
                                    );
                                    if (context.mounted) {
                                      showFeedback(context, 'Event copied.');
                                    }
                                  },
                            icon: const Icon(Icons.copy, size: 18),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.onSurface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: SelectableText(
                          current == null
                              ? 'Select an event to inspect.'
                              : const JsonEncoder.withIndent(
                                  '  ',
                                ).convert(current.toJson()),
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            color: Color(0xFFBFDBFE),
                            height: 1.7,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Demo events are not a verified or immutable audit ledger.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.secondary,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                );
                return box.maxWidth > 1100
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 2, child: timeline),
                          const SizedBox(width: 24),
                          Expanded(child: inspector),
                        ],
                      )
                    : Column(
                        children: [
                          timeline,
                          const SizedBox(height: 24),
                          inspector,
                        ],
                      );
              },
            ),
          ],
        ),
      );
    },
  );
}
