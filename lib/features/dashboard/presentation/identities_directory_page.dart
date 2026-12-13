import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/platform/csv_export.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/widgets/governance_widgets.dart';
import '../../identities/data/identity_workspace.dart';

class IdentitiesDirectoryPage extends StatefulWidget {
  const IdentitiesDirectoryPage({super.key});
  @override
  State<IdentitiesDirectoryPage> createState() =>
      _IdentitiesDirectoryPageState();
}

class _IdentitiesDirectoryPageState extends State<IdentitiesDirectoryPage> {
  static const _actionGroupWidth = 96.0;
  final workspace = IdentityWorkspace.instance;
  final selected = <String>{};
  final searchController = TextEditingController();
  final searchFocus = FocusNode();
  String tenant = 'All organizations',
      mfa = 'Any MFA preference',
      kyc = 'All KYC statuses';
  int? sortColumn;
  bool sortAscending = true;
  @override
  void dispose() {
    searchController.dispose();
    searchFocus.dispose();
    super.dispose();
  }

  String search = '',
      status = 'All statuses',
      persona = 'All types',
      role = 'All roles';
  int page = 0, pageSize = 10;

  List<IdentityRecord> get filtered => workspace.identities
      .where(
        (item) =>
            ('${item.name} ${item.email} ${item.id} ${item.username} ${item.uid}')
                .toLowerCase()
                .contains(search.toLowerCase()) &&
            (status == 'All statuses' || item.status == status) &&
            (persona == 'All types' || _type(item) == persona) &&
            (tenant == 'All organizations' || item.tenant == tenant) &&
            (mfa == 'Any MFA preference' || item.mfa == (mfa == 'Required')) &&
            (kyc == 'All KYC statuses' || item.kycStatus == kyc) &&
            (role == 'All roles' || item.role == role),
      )
      .toList();

  Future<void> batch(String action) async {
    final items = workspace.identities
        .where((e) => selected.contains(e.id))
        .toList();
    if (items.isEmpty) return;
    if (action == 'End sessions' || action == 'Suspend accounts') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('$action?'),
          content: Text(
            'Apply this action to ${items.length} selected demo identities?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Apply'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    for (final item in items) {
      switch (action) {
        case 'End sessions':
          workspace.revoke(item);
        case 'Suspend accounts':
          workspace.setStatus(item, 'Suspended');
        case 'Assign role':
          item.role = 'Merchant Admin';
          workspace.record(
            item,
            'Role assigned',
            'Merchant Admin assigned in demo.',
          );
        case 'Request KYC':
          item.kycStatus = 'Pending';
          workspace.record(
            item,
            'KYC requested',
            'Verification request added to demo activity.',
            'Pending',
          );
      }
    }
    if (mounted) {
      setState(selected.clear);
      showFeedback(
        context,
        '$action applied to ${items.length} demo identities.',
      );
    }
  }

  String _type(IdentityRecord item) => item.persona == 'INTERNAL'
      ? 'Internal Staff'
      : ['Retail Customer', 'Guest User'].contains(item.role)
      ? 'Guest Access'
      : 'External Contractor';

  void resetFilters() => setState(() {
    searchController.clear();
    search = '';
    status = 'All statuses';
    persona = 'All types';
    role = 'All roles';
    tenant = 'All organizations';
    mfa = 'Any MFA preference';
    kyc = 'All KYC statuses';
    page = 0;
  });

  int get extraFilterCount =>
      (tenant != 'All organizations' ? 1 : 0) +
      (mfa != 'Any MFA preference' ? 1 : 0) +
      (kyc != 'All KYC statuses' ? 1 : 0);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: workspace,
    builder: (context, _) {
      final results = filtered;
      if (sortColumn != null) {
        results.sort((a, b) {
          final comparison = (sortColumn == 0 ? a.name : a.role).compareTo(
            sortColumn == 0 ? b.name : b.role,
          );
          return sortAscending ? comparison : -comparison;
        });
      }
      final pageCount = math.max(1, (results.length / pageSize).ceil());
      final current = page.clamp(0, pageCount - 1);
      final rows = results.skip(current * pageSize).take(pageSize).toList();
      return Shortcuts(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.keyK, meta: true): _SearchIntent(),
          SingleActivator(LogicalKeyboardKey.keyK, control: true):
              _SearchIntent(),
        },
        child: Actions(
          actions: {
            _SearchIntent: CallbackAction<_SearchIntent>(
              onInvoke: (_) {
                searchFocus.requestFocus();
                return null;
              },
            ),
          },
          child: Focus(
            autofocus: true,
            child: SingleChildScrollView(
              padding: EdgeInsets.all(
                MediaQuery.sizeOf(context).width < 700 ? 16 : 32,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _header(results),
                      const SizedBox(height: 24),
                      ResponsiveMetrics(
                        children: [
                          _DirectoryMetric(
                            label: 'Total Identities',
                            value: '${workspace.identities.length}',
                            detail: 'Local directory',
                            icon: Icons.badge_outlined,
                          ),
                          _DirectoryMetric(
                            label: 'Active Sessions',
                            value:
                                '${workspace.identities.fold<int>(0, (a, b) => a + b.devices)}',
                            detail: 'Demo devices',
                            icon: Icons.devices_outlined,
                            color: AppColors.success,
                          ),
                          _DirectoryMetric(
                            label: 'Pending KYC',
                            value:
                                '${workspace.identities.where((e) => e.kycStatus == 'Pending').length}',
                            detail: 'Needs verify',
                            icon: Icons.pending_actions,
                            color: AppColors.warning,
                            badge: true,
                          ),
                          _DirectoryMetric(
                            label: 'Suspended / Banned',
                            value:
                                '${workspace.identities.where((e) => ['Suspended', 'Banned'].contains(e.status)).length}',
                            detail: 'Security flags',
                            icon: Icons.gpp_bad_outlined,
                            color: AppColors.error,
                            badge: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: AppColors.outlineSubtle),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _toolbar(),
                            const Divider(
                              height: 1,
                              color: AppColors.outlineSubtle,
                            ),
                            if (rows.isEmpty)
                              Padding(
                                padding: const EdgeInsets.all(48),
                                child: Column(
                                  children: [
                                    const Icon(
                                      Icons.search_off,
                                      size: 32,
                                      color: AppColors.disabled,
                                    ),
                                    const SizedBox(height: 12),
                                    const Text('No matching identities'),
                                    TextButton(
                                      onPressed: resetFilters,
                                      child: const Text('Reset filters'),
                                    ),
                                  ],
                                ),
                              )
                            else
                              _table(rows),
                            const Divider(
                              height: 1,
                              color: AppColors.outlineSubtle,
                            ),
                            _pagination(results.length, current, pageCount),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const DemoNotice(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _header(List<IdentityRecord> results) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Row(
        children: [
          Text(
            'Governance',
            style: TextStyle(fontSize: 12, color: AppColors.disabled),
          ),
          SizedBox(width: 8),
          Icon(Icons.chevron_right, size: 14, color: AppColors.disabled),
          SizedBox(width: 8),
          Text(
            'Identities Directory',
            style: TextStyle(fontSize: 12, color: AppColors.secondary),
          ),
        ],
      ),
      const SizedBox(height: 16),
      LayoutBuilder(
        builder: (context, box) {
          final title = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Identities Directory',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.5,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Manage organizational users, roles, and access statuses across distributed environments.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: AppColors.secondary,
                ),
              ),
            ],
          );
          final actions = Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              PopupMenuButton<String>(
                tooltip: 'Batch Actions',
                enabled: selected.isNotEmpty,
                onSelected: batch,
                popUpAnimationStyle: AnimationStyle(
                  duration: AppMotion.duration(context, AppMotion.micro),
                  reverseDuration: AppMotion.duration(context, AppMotion.micro),
                ),
                itemBuilder: (_) =>
                    [
                          'End sessions',
                          'Suspend accounts',
                          'Assign role',
                          'Request KYC',
                        ]
                        .map(
                          (s) => PopupMenuItem(
                            value: s,
                            child: Text(
                              s == 'Assign role'
                                  ? 'Assign Merchant Admin role'
                                  : s,
                            ),
                          ),
                        )
                        .toList(),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: AppColors.outlineSubtle),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.checklist,
                        size: 16,
                        color: selected.isEmpty
                            ? AppColors.secondary
                            : AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        selected.isEmpty
                            ? 'Batch Actions'
                            : 'Batch Actions (${selected.length})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.expand_more,
                        size: 14,
                        color: AppColors.disabled,
                      ),
                    ],
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final csv =
                      'Name,Email,Role,Status\r\n${results.map((e) => [e.name, e.email, e.role, e.status].map((s) => '"${s.replaceAll('"', '""')}"').join(',')).join('\r\n')}';
                  final downloaded = await exportCsv(csv);
                  if (context.mounted) {
                    showFeedback(
                      context,
                      downloaded
                          ? 'Filtered directory exported as CSV.'
                          : 'Filtered directory copied as CSV.',
                    );
                  }
                },
                icon: const Icon(Icons.file_download_outlined, size: 16),
                label: const Text('Export CSV'),
                style: _buttonStyle(),
              ),
              ElevatedButton.icon(
                onPressed: () => context.go('/identities/new'),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Provision Identity'),
                style: _buttonStyle(primary: true),
              ),
            ],
          );
          return box.maxWidth >= 1200
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: title),
                    const SizedBox(width: 20),
                    actions,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [title, const SizedBox(height: 16), actions],
                );
        },
      ),
    ],
  );

  ButtonStyle _buttonStyle({bool primary = false}) =>
      (primary ? ElevatedButton.styleFrom : OutlinedButton.styleFrom)(
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        foregroundColor: primary ? Colors.white : AppColors.secondary,
        backgroundColor: primary ? AppColors.primaryContainer : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      );

  Widget _toolbar() => Padding(
    padding: const EdgeInsets.all(14),
    child: LayoutBuilder(
      builder: (context, box) {
        final searchField = SizedBox(
          width: box.maxWidth >= 1100
              ? math.min(448, box.maxWidth - 650)
              : box.maxWidth,
          height: 36,
          child: TextField(
            key: const ValueKey('directory-search'),
            controller: searchController,
            focusNode: searchFocus,
            style: const TextStyle(fontSize: 12),
            onChanged: (v) => setState(() {
              search = v;
              page = 0;
            }),
            decoration: InputDecoration(
              hintText: 'Search by name, email, identifier, or UUID…',
              hintStyle: const TextStyle(
                fontSize: 12,
                color: AppColors.disabled,
              ),
              prefixIcon: const Icon(
                Icons.search,
                size: 18,
                color: AppColors.disabled,
              ),
              prefixIconConstraints: const BoxConstraints(minWidth: 36),
              suffixIconConstraints: const BoxConstraints(minWidth: 48),
              suffixIcon: Center(
                widthFactor: 1,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: AppColors.outlineSubtle),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    '⌘K',
                    style: TextStyle(
                      fontSize: 10,
                      color: AppColors.disabled,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              fillColor: AppColors.surfaceMuted,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              enabledBorder: OutlineInputBorder(
                borderSide: const BorderSide(color: AppColors.outlineSubtle),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        );
        final filters = Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _filter(
              'Type',
              persona,
              {
                'All types': 'All Types',
                'Internal Staff': 'Internal Staff',
                'External Contractor': 'External Contractor',
                'Guest Access': 'Guest Access',
              },
              (v) => persona = v,
              140,
            ),
            _filter(
              'Status',
              status,
              {
                for (final s in [
                  'All statuses',
                  'Active',
                  'Deactivated',
                  'Suspended',
                  'Banned',
                ])
                  s: s == 'All statuses' ? 'All Statuses' : s,
              },
              (v) => status = v,
              126,
            ),
            _filter(
              'Role',
              role,
              {
                'All roles': 'All Roles',
                for (final e in workspace.identities.map((e) => e.role).toSet())
                  e: e,
              },
              (v) => role = v,
              150,
            ),
            OutlinedButton.icon(
              onPressed: _moreFilters,
              icon: const Icon(Icons.tune, size: 16),
              label: Text(
                extraFilterCount == 0
                    ? 'More Filters'
                    : 'More Filters ($extraFilterCount)',
              ),
              style: _buttonStyle(),
            ),
            if (search.isNotEmpty ||
                status != 'All statuses' ||
                persona != 'All types' ||
                role != 'All roles' ||
                extraFilterCount > 0)
              IconButton(
                tooltip: 'Reset filters',
                onPressed: resetFilters,
                icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                constraints: const BoxConstraints.tightFor(
                  width: 36,
                  height: 36,
                ),
                padding: EdgeInsets.zero,
              ),
          ],
        );
        return box.maxWidth >= 1100
            ? Row(children: [searchField, const Spacer(), filters])
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [searchField, const SizedBox(height: 12), filters],
              );
      },
    ),
  );

  Widget _filter(
    String label,
    String value,
    Map<String, String> options,
    ValueChanged<String> change,
    double width,
  ) => SizedBox(
    width: width,
    height: 36,
    child: DropdownButtonFormField<String>(
      key: ValueKey('directory-$label:$value'),
      initialValue: value,
      isExpanded: true,
      style: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        color: AppColors.secondary,
      ),
      decoration: InputDecoration(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        enabledBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: AppColors.outlineSubtle),
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      icon: const Icon(Icons.expand_more, size: 16, color: AppColors.disabled),
      items: options.entries
          .map(
            (e) => DropdownMenuItem(
              value: e.key,
              child: Text(
                e.value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged: (v) => setState(() {
        change(v!);
        page = 0;
      }),
    ),
  );

  Future<void> _moreFilters() async {
    var draftTenant = tenant, draftMfa = mfa, draftKyc = kyc;
    final applied = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('More Filters'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _dialogFilter('Organization', draftTenant, [
                  'All organizations',
                  ...workspace.identities.map((e) => e.tenant).toSet(),
                ], (v) => update(() => draftTenant = v)),
                const SizedBox(height: 20),
                _dialogFilter('MFA preference', draftMfa, [
                  'Any MFA preference',
                  'Required',
                  'Optional',
                ], (v) => update(() => draftMfa = v)),
                const SizedBox(height: 20),
                _dialogFilter('KYC status', draftKyc, [
                  'All KYC statuses',
                  'Pending',
                  'Verified',
                  'Not requested',
                ], (v) => update(() => draftKyc = v)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => update(() {
                draftTenant = 'All organizations';
                draftMfa = 'Any MFA preference';
                draftKyc = 'All KYC statuses';
              }),
              child: const Text('Reset'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Apply Filters'),
            ),
          ],
        ),
      ),
    );
    if (applied == true && mounted) {
      setState(() {
        tenant = draftTenant;
        mfa = draftMfa;
        kyc = draftKyc;
        page = 0;
      });
    }
  }

  Widget _dialogFilter(
    String label,
    String value,
    List<String> options,
    ValueChanged<String> change,
  ) => DropdownButtonFormField<String>(
    key: ValueKey('$label:$value'),
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: options
        .map(
          (e) => DropdownMenuItem(
            value: e,
            child: Text(e, style: const TextStyle(fontSize: 13)),
          ),
        )
        .toList(),
    onChanged: (v) => change(v!),
  );

  Widget _table(List<IdentityRecord> rows) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: math.max(1120, box.maxWidth),
        child: DataTable(
          showCheckboxColumn: true,
          columnSpacing: 16,
          horizontalMargin: 16,
          checkboxHorizontalMargin: 16,
          headingRowHeight: 40,
          dataRowMinHeight: 90,
          dataRowMaxHeight: 90,
          sortColumnIndex: sortColumn,
          sortAscending: sortAscending,
          dividerThickness: .7,
          headingRowColor: WidgetStateProperty.all(AppColors.surfaceMuted),
          border: const TableBorder(
            horizontalInside: BorderSide(
              color: AppColors.outlineSubtle,
              width: .7,
            ),
          ),
          columns: [
            _column('IDENTITY', const FlexColumnWidth(3), sort: 0),
            _column('ROLE & ACCESS SCOPE', const FlexColumnWidth(2.5), sort: 1),
            _column('STATUS', const FixedColumnWidth(130)),
            _column('ACTIVE DEVICES', const FixedColumnWidth(180)),
            _column('LAST ACTIVE', const FixedColumnWidth(160)),
            _column('ACTIONS', const FixedColumnWidth(140), actions: true),
          ],
          rows: rows
              .map(
                (item) => DataRow(
                  selected: selected.contains(item.id),
                  color: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? AppColors.primary.withValues(alpha: .045)
                        : item.status == 'Deactivated'
                        ? AppColors.surfaceMuted.withValues(alpha: .7)
                        : null,
                  ),
                  onSelectChanged: (v) => setState(() {
                    if (v == true) {
                      selected.add(item.id);
                    } else {
                      selected.remove(item.id);
                    }
                  }),
                  cells: [
                    DataCell(
                      _identity(item),
                      onTap: () => context.go('/identities/${item.id}'),
                    ),
                    DataCell(_role(item)),
                    DataCell(_DirectoryStatus(item.status)),
                    DataCell(_devices(item)),
                    DataCell(_activity(item)),
                    DataCell(_actions(item)),
                  ],
                ),
              )
              .toList(),
        ),
      ),
    ),
  );

  DataColumn _column(
    String text,
    TableColumnWidth width, {
    int? sort,
    bool actions = false,
  }) => DataColumn(
    label: Expanded(
      child: Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: actions ? _actionGroupWidth : null,
          child: Text(
            text,
            textAlign: TextAlign.start,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: .7,
              color: AppColors.secondary,
            ),
          ),
        ),
      ),
    ),
    columnWidth: width,
    onSort: sort == null
        ? null
        : (index, ascending) => setState(() {
            sortColumn = sort;
            sortAscending = ascending;
          }),
  );

  Widget _identity(IdentityRecord item) => Opacity(
    opacity: item.status == 'Deactivated' ? .75 : 1,
    child: Row(
      children: [
        Stack(
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: item.status == 'Banned'
                  ? AppColors.error.withValues(alpha: .07)
                  : AppColors.secondaryContainer,
              backgroundImage: item.portrait && item.avatarAsset.isNotEmpty
                  ? AssetImage(item.avatarAsset)
                  : null,
              child: item.portrait && item.avatarAsset.isNotEmpty
                  ? null
                  : Text(
                      item.initials,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: item.status == 'Banned'
                            ? AppColors.error
                            : AppColors.primary,
                      ),
                    ),
            ),
            if (item.devices > 0 && item.status == 'Active')
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                item.email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: AppColors.disabled),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _role(IdentityRecord item) {
    final description = item.status == 'Banned'
        ? 'Revoked Token Permissions'
        : switch (item.role) {
            'System Administrator' => 'Global Root Access',
            'Financial Analyst' => 'Billing, Invoices, Reports',
            'Contractor' => 'Limited Staging Access',
            _ => item.tenant,
          };
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.role,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 3),
        Row(
          children: [
            if (item.role == 'System Administrator') ...[
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: AppColors.primaryContainer,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
            ],
            Expanded(
              child: Text(
                description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: AppColors.disabled),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _devices(IdentityRecord item) {
    final blocked = item.status == 'Banned';
    final desktops = item.desktopDevices.clamp(0, item.devices);
    final mobiles = item.devices - desktops;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: blocked
                ? AppColors.error.withValues(alpha: .05)
                : AppColors.surfaceMuted,
            border: Border.all(
              color: blocked
                  ? AppColors.error.withValues(alpha: .15)
                  : AppColors.outlineSubtle,
            ),
            borderRadius: BorderRadius.circular(6),
          ),
          child: item.devices > 0
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.computer_outlined,
                      size: 14,
                      color: AppColors.secondary,
                    ),
                    const SizedBox(width: 4),
                    Text('$desktops', style: const TextStyle(fontSize: 12)),
                    const SizedBox(width: 8),
                    const Text(
                      '•',
                      style: TextStyle(fontSize: 11, color: AppColors.disabled),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.smartphone_outlined,
                      size: 14,
                      color: AppColors.secondary,
                    ),
                    const SizedBox(width: 4),
                    Text('$mobiles', style: const TextStyle(fontSize: 12)),
                  ],
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      blocked ? Icons.block : Icons.phonelink_off,
                      size: 14,
                      color: blocked ? AppColors.error : AppColors.disabled,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        blocked ? 'Revoked' : 'No active devices',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: blocked
                              ? AppColors.error
                              : AppColors.secondary,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 5),
        Text(
          blocked
              ? 'Access blocked'
              : '${item.devices} of ${item.quota} ${item.devices == 0 ? 'allowed' : 'active'} devices',
          style: TextStyle(
            fontSize: 11,
            color: blocked ? AppColors.error : AppColors.disabled,
          ),
        ),
      ],
    );
  }

  Widget _activity(IdentityRecord item) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        item.lastSignIn,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: AppColors.secondary,
        ),
      ),
      if (item.lastIp.isNotEmpty) ...[
        const SizedBox(height: 3),
        Text(
          'IP: ${item.lastIp}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10, color: AppColors.secondary),
        ),
      ],
      if (item.lastRegion.isNotEmpty) ...[
        const SizedBox(height: 2),
        Text(
          'Region: ${item.lastRegion}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10, color: AppColors.disabled),
        ),
      ],
      if (item.activityNote.isNotEmpty) ...[
        const SizedBox(height: 3),
        Text(
          item.activityNote,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10,
            color: item.status == 'Banned'
                ? AppColors.error
                : AppColors.disabled,
          ),
        ),
      ],
    ],
  );

  Widget _actions(IdentityRecord item) => Align(
    alignment: Alignment.centerLeft,
    child: SizedBox(
      width: _actionGroupWidth,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          IconButton(
            tooltip: 'View ${item.name}',
            onPressed: () => context.go('/identities/${item.id}'),
            icon: const Icon(Icons.visibility_outlined, size: 18),
            style: _iconStyle(),
          ),
          IconButton(
            tooltip: 'Edit ${item.name}',
            onPressed: item.status == 'Deactivated'
                ? null
                : () => context.go('/identities/${item.id}/edit'),
            icon: const Icon(Icons.edit_outlined, size: 18),
            style: _iconStyle(),
          ),
          PopupMenuButton<String>(
            tooltip: 'More actions for ${item.name}',
            icon: const Icon(
              Icons.more_vert,
              size: 18,
              color: AppColors.disabled,
            ),
            constraints: const BoxConstraints(minWidth: 160),
            padding: EdgeInsets.zero,
            style: _iconStyle(),
            onSelected: (v) {
              if (v == 'audit') {
                context.go('/identities/${item.id}/audit');
              } else {
                workspace.revoke(item);
                showFeedback(context, 'Demo sessions ended.');
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'audit', child: Text('Audit trail')),
              PopupMenuItem(value: 'revoke', child: Text('End sessions')),
            ],
          ),
        ],
      ),
    ),
  );

  ButtonStyle _iconStyle() => IconButton.styleFrom(
    fixedSize: const Size(32, 32),
    minimumSize: const Size(32, 32),
    padding: EdgeInsets.zero,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    foregroundColor: AppColors.disabled,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
  );

  Widget _pagination(int total, int current, int count) => Padding(
    padding: const EdgeInsets.all(14),
    child: LayoutBuilder(
      builder: (context, box) {
        final summary = Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Showing ${total == 0 ? 0 : current * pageSize + 1} to ${math.min((current + 1) * pageSize, total)} of $total identities',
              style: const TextStyle(fontSize: 12, color: AppColors.secondary),
            ),
            const Text(
              '|',
              style: TextStyle(fontSize: 12, color: AppColors.outlineSubtle),
            ),
            const Text(
              'Rows:',
              style: TextStyle(fontSize: 12, color: AppColors.secondary),
            ),
            SizedBox(
              width: 128,
              height: 28,
              child: DropdownButtonFormField<int>(
                key: ValueKey('directory-page-size:$pageSize'),
                initialValue: pageSize,
                isExpanded: true,
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderSide: const BorderSide(
                      color: AppColors.outlineSubtle,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  color: AppColors.secondary,
                ),
                items: [10, 25, 50]
                    .map(
                      (n) => DropdownMenuItem(
                        value: n,
                        child: Text(
                          '$n per page',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() {
                  pageSize = v!;
                  page = 0;
                }),
              ),
            ),
          ],
        );
        final numbers = <int>{
          0,
          if (current > 0) current - 1,
          current,
          if (current < count - 1) current + 1,
          count - 1,
        }.toList()..sort();
        final pagination = Wrap(
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: current > 0
                  ? () => setState(() => page = current - 1)
                  : null,
              icon: const Icon(Icons.chevron_left, size: 16),
              label: const Text('Prev'),
              style: _pageStyle(),
            ),
            for (int i = 0; i < numbers.length; i++) ...[
              if (i > 0 && numbers[i] - numbers[i - 1] > 1)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: Text('…', style: TextStyle(fontSize: 12)),
                ),
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: numbers[i] == current
                    ? FilledButton(
                        onPressed: () {},
                        style: _pageStyle(active: true),
                        child: Text('${numbers[i] + 1}'),
                      )
                    : OutlinedButton(
                        onPressed: () => setState(() => page = numbers[i]),
                        style: _pageStyle(),
                        child: Text('${numbers[i] + 1}'),
                      ),
              ),
            ],
            const SizedBox(width: 4),
            OutlinedButton.icon(
              onPressed: current < count - 1
                  ? () => setState(() => page = current + 1)
                  : null,
              label: const Text('Next'),
              icon: const Icon(Icons.chevron_right, size: 16),
              iconAlignment: IconAlignment.end,
              style: _pageStyle(),
            ),
          ],
        );
        return box.maxWidth >= 850
            ? Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [summary, pagination],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [summary, const SizedBox(height: 12), pagination],
              );
      },
    ),
  );

  ButtonStyle _pageStyle({bool active = false}) => OutlinedButton.styleFrom(
    minimumSize: const Size(32, 32),
    padding: const EdgeInsets.symmetric(horizontal: 8),
    textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 12),
    foregroundColor: active ? Colors.white : AppColors.secondary,
    backgroundColor: active ? AppColors.primaryContainer : Colors.white,
    side: BorderSide(
      color: active ? AppColors.primaryContainer : AppColors.outlineSubtle,
    ),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
}

class _SearchIntent extends Intent {
  const _SearchIntent();
}

class _DirectoryMetric extends StatelessWidget {
  final String label, value, detail;
  final IconData icon;
  final Color color;
  final bool badge;
  const _DirectoryMetric({
    required this.label,
    required this.value,
    required this.detail,
    required this.icon,
    this.color = AppColors.primaryContainer,
    this.badge = false,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: AppColors.outlineSubtle),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.secondary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: color == AppColors.warning
                          ? color
                          : AppColors.onSurface,
                    ),
                  ),
                  Container(
                    padding: badge
                        ? const EdgeInsets.symmetric(horizontal: 6, vertical: 3)
                        : EdgeInsets.zero,
                    decoration: badge
                        ? BoxDecoration(
                            color: color.withValues(alpha: .06),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: color.withValues(alpha: .12),
                            ),
                          )
                        : null,
                    child: Text(
                      detail,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: badge ? color : AppColors.disabled,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .05),
            border: Border.all(color: color.withValues(alpha: .12)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
      ],
    ),
  );
}

class _DirectoryStatus extends StatelessWidget {
  final String status;
  const _DirectoryStatus(this.status);
  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'Active' => AppColors.success,
      'Suspended' => AppColors.warning,
      'Banned' => AppColors.error,
      _ => AppColors.secondary,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .055),
        border: Border.all(color: color.withValues(alpha: .18)),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          status == 'Banned'
              ? Icon(Icons.block, size: 12, color: color)
              : Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
