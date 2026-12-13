import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/governance_widgets.dart';

class RoleManagementPage extends StatefulWidget {
  const RoleManagementPage({super.key});
  @override
  State<RoleManagementPage> createState() => _RoleManagementPageState();
}

class _RoleManagementPageState extends State<RoleManagementPage> {
  String search = '';
  final roles = <String, String>{
    'Super Admin': 'Super Admin',
    'Merchant Admin': 'Merchant Admin',
    'Retail Customer': 'Retail Customer',
  };
  final permissions = <String, List<bool>>{
    'Create & Manage User Roles': [true, false, false],
    'Assign Permissions to Staff': [true, true, false],
    'Manage Global Inventory Catalogs': [true, false, false],
    'Process Orders & Refunds': [true, true, false],
    'View Personal Order History': [true, true, true],
    'Configure Global Security Policies': [true, false, false],
    'Manage Platform Billing': [true, false, false],
  };
  final standard = ['Super Admin', 'Merchant Admin', 'Retail Customer'];
  @override
  Widget build(BuildContext context) => GovernancePage(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: 'Role Management',
          subtitle:
              'Define access tiers and inspect permissions across the Folksart ecosystem.',
          actions: [
            OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(
                    text:
                        'Permission,${roles.keys.join(',')}\n${permissions.entries.map((p) => '${p.key},${roles.values.map((base) => p.value[standard.indexOf(base)] ? 'Allowed' : 'Denied').join(',')}').join('\n')}',
                  ),
                );
                if (context.mounted) {
                  showFeedback(context, 'Permission matrix copied as CSV.');
                }
              },
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Copy Matrix'),
            ),
            ElevatedButton.icon(
              onPressed: createRole,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Create Custom Role'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const DemoNotice(),
        const Text(
          'Active Role Tiers',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, box) {
            final columns = box.maxWidth > 950
                ? 3
                : box.maxWidth > 600
                ? 2
                : 1;
            return Wrap(
              spacing: 20,
              runSpacing: 20,
              children: roles.entries
                  .map(
                    (e) => SizedBox(
                      width: (box.maxWidth - (columns - 1) * 20) / columns,
                      child: GovernanceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  e.value == 'Super Admin'
                                      ? Icons.shield_outlined
                                      : e.value == 'Merchant Admin'
                                      ? Icons.storefront_outlined
                                      : Icons.person_outline,
                                  color: AppColors.primary,
                                  size: 28,
                                ),
                                const Spacer(),
                                StatusBadge(
                                  standard.contains(e.key)
                                      ? (e.key == 'Merchant Admin'
                                            ? 'Configurable'
                                            : 'System Default')
                                      : 'Draft',
                                ),
                              ],
                            ),
                            const SizedBox(height: 28),
                            Text(
                              e.key,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              switch (e.value) {
                                'Super Admin' =>
                                  'Full administration of identity, tenant, and system policies.',
                                'Merchant Admin' =>
                                  'Manage organization operations and scoped staff access.',
                                _ =>
                                  'Personal profile, orders, and support access.',
                              },
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.secondary,
                                height: 1.6,
                              ),
                            ),
                            const Divider(height: 40),
                            Text(
                              'Based on ${e.value}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.secondary,
                              ),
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
        GovernanceCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(24),
                child: PageHeading(
                  title: 'Permission Matrix',
                  subtitle: 'Access granted by each role template.',
                  actions: [
                    SizedBox(
                      width: 250,
                      child: TextField(
                        onChanged: (v) => setState(() => search = v),
                        decoration: const InputDecoration(
                          hintText: 'Search permissions...',
                          prefixIcon: Icon(Icons.search, size: 18),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: box.maxWidth.clamp(850, double.infinity),
                    child: DataTable(
                      columnSpacing: 24,
                      horizontalMargin: 24,
                      dataRowMinHeight: 64,
                      dataRowMaxHeight: 64,
                      columns: [
                        const DataColumn(
                          label: Expanded(
                            child: Text(
                              'Feature & Permission',
                              softWrap: true,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        ...roles.keys.map(
                          (r) => DataColumn(
                            label: Expanded(
                              child: Text(
                                r,
                                softWrap: true,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                      ],
                      rows: permissions.entries
                          .where(
                            (e) => e.key.toLowerCase().contains(
                              search.toLowerCase(),
                            ),
                          )
                          .map(
                            (e) => DataRow(
                              cells: [
                                DataCell(
                                  Text(
                                    e.key,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                                ...roles.values.map(
                                  (r) => DataCell(
                                    Icon(
                                      e.value[standard.indexOf(r)]
                                          ? Icons.check_circle_outline
                                          : Icons.remove,
                                      color: e.value[standard.indexOf(r)]
                                          ? AppColors.primary
                                          : AppColors.outlineVariant,
                                      size: 20,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  Future<void> createRole() async {
    final name = TextEditingController();
    String base = 'Merchant Admin';
    String? error;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Create Role Draft'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Preview a custom role by inheriting an existing permission template.',
                  style: TextStyle(fontSize: 13, color: AppColors.secondary),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: name,
                  decoration: InputDecoration(
                    labelText: 'Role name',
                    errorText: error,
                  ),
                ),
                const SizedBox(height: 20),
                DropdownButtonFormField<String>(
                  initialValue: base,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Based on'),
                  items: standard
                      .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                      .toList(),
                  onChanged: (v) => base = v!,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (name.text.trim().isEmpty ||
                    roles.containsKey(name.text.trim())) {
                  update(() => error = 'Enter a unique role name.');
                  return;
                }
                Navigator.pop(context, name.text.trim());
              },
              child: const Text('Create Draft'),
            ),
          ],
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() => roles[result] = base);
      showFeedback(context, 'Role draft created for this page session.');
    }
    // Let the dialog finish its reverse animation before disposing its field.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    name.dispose();
  }
}
