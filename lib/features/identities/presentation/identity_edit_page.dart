import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/governance_widgets.dart';
import '../data/identity_workspace.dart';

/// DSN2 edit-user layout, separate from the provisioning/preview template.
class IdentityEditPage extends StatefulWidget {
  final String identityId;
  const IdentityEditPage({super.key, required this.identityId});

  @override
  State<IdentityEditPage> createState() => _IdentityEditPageState();
}

class _IdentityEditPageState extends State<IdentityEditPage> {
  final workspace = IdentityWorkspace.instance;
  final formKey = GlobalKey<FormState>();
  late IdentityRecord item;
  late final TextEditingController name, username, email, phone;
  bool dirty = false, flushSessions = false;
  static const departments = [
    'Engineering — Cloud & Infrastructure Security',
    'Engineering — Core Platform',
    'Operations — Finance Settlement',
    'Compliance — Enterprise Risk Management',
    'Operations — Tier 3 Support Escalations',
  ];
  static const organizations = {
    'Folksart Global': 'Internal HQ (Root Tenant • ID: ORG-000)',
    'Partner Organization':
        'PT Mitra Artha Sejahtera [Merchant Partner • TEN-9281]',
    'Artha Retail': 'ArthaPay Retail B2C Consumer Collective [TEN-1104]',
    'Sandstone Logistics':
        'Sandstone Logistics International [Vendor • TEN-4493]',
  };
  static const roles = {
    'System Administrator':
        'Super Admin — Full system, IAM and tenant authority',
    'Merchant Admin': 'Merchant Admin — Scoped organization manager',
    'Auditor': 'Auditor — Read-only access to audit logs & trails',
    'Financial Analyst': 'Financial Analyst — Financial reporting access',
    'Contractor': 'Contractor — Time-bound sandbox role',
    'Retail Customer': 'Retail Customer — Standard end-user privileges',
  };

  @override
  void initState() {
    super.initState();
    item =
        workspace.find(widget.identityId)?.copy() ??
        IdentityRecord(
          id: widget.identityId,
          name: '',
          email: '',
          role: 'Contractor',
        );
    name = TextEditingController(text: item.name);
    username = TextEditingController(text: item.username);
    email = TextEditingController(text: item.email);
    phone = TextEditingController(text: item.phone);
    for (final controller in [name, username, email, phone]) {
      controller.addListener(changed);
    }
  }

  void changed() => setState(() {
    item.name = name.text;
    item.username = username.text;
    item.email = email.text;
    item.phone = phone.text;
    dirty = true;
  });

  @override
  void dispose() {
    for (final controller in [name, username, email, phone]) {
      controller.dispose();
    }
    super.dispose();
  }

  bool get handleAvailable => !workspace.identities.any(
    (e) =>
        e.id != item.id &&
        e.username.toLowerCase() == username.text.trim().toLowerCase(),
  );

  Future<bool> confirm(String title, String message, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep editing'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> leave(String location) async {
    if (dirty &&
        !await confirm(
          'Discard unsaved changes?',
          'Your latest edits have not been saved.',
          'Discard',
        )) {
      return;
    }
    if (mounted) context.go(location);
  }

  void save() {
    if (!formKey.currentState!.validate()) return;
    if (workspace.identities.any(
      (e) =>
          e.id != item.id &&
          e.email.toLowerCase() == email.text.trim().toLowerCase(),
    )) {
      showFeedback(
        context,
        'Email already belongs to another demo identity.',
        error: true,
      );
      return;
    }
    item.name = name.text.trim();
    item.username = username.text.trim();
    item.email = email.text.trim();
    item.phone = phone.text.trim();
    workspace.save(item.copy());
    if (flushSessions) workspace.revoke(workspace.find(item.id)!);
    setState(() {
      dirty = false;
      flushSessions = false;
    });
    showFeedback(
      context,
      'Changes saved to the demo workspace${item.status != 'Active' || workspace.find(item.id)!.devices == 0 ? ' · no active demo sessions' : ''}.',
    );
  }

  void setPersona(String persona) => setState(() {
    item.persona = persona;
    if (persona == 'EXTERNAL') {
      item.appScopes.remove('global');
      if (item.tenant == 'Folksart Global') {
        item.tenant = 'Partner Organization';
      }
      if (item.role == 'System Administrator') item.role = 'Merchant Admin';
    }
    dirty = true;
  });

  @override
  Widget build(BuildContext context) {
    if (workspace.find(widget.identityId) == null) {
      return const Center(child: Text('Identity not found'));
    }
    return GovernancePage(
      maxWidth: 1280,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(),
            const SizedBox(height: 20),
            const DemoNotice(),
            LayoutBuilder(
              builder: (context, box) {
                final main = Column(
                  children: [
                    _profile(),
                    const SizedBox(height: 32),
                    _organization(),
                    const SizedBox(height: 32),
                    _permissions(),
                  ],
                );
                final aside = Column(
                  children: [
                    _status(),
                    const SizedBox(height: 32),
                    _classification(),
                    const SizedBox(height: 32),
                    _danger(),
                  ],
                );
                return box.maxWidth >= 1000
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 2, child: main),
                          const SizedBox(width: 32),
                          Expanded(child: aside),
                        ],
                      )
                    : Column(
                        children: [main, const SizedBox(height: 32), aside],
                      );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        runSpacing: 4,
        children: [
          _breadcrumb('IDENTITIES DIRECTORY', '/identities'),
          const Icon(Icons.chevron_right, size: 14, color: AppColors.outline),
          _breadcrumb(
            (workspace.find(item.id)?.name ?? item.name).toUpperCase(),
            '/identities/${item.id}',
          ),
          const Icon(Icons.chevron_right, size: 14, color: AppColors.outline),
          const Text(
            'EDIT IDENTITY',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: .7,
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, box) {
          final title = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Edit User: ${workspace.find(item.id)?.name ?? item.name}',
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.6,
                    ),
                  ),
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
                      'UID: ${item.uid.isEmpty ? item.id : item.uid}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Modify identity profile, system roles, organization tenant context, and active credential policies.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: AppColors.secondary,
                ),
              ),
            ],
          );
          final actions = Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              TextButton(
                onPressed: () => leave('/identities/${item.id}'),
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.surfaceContainerLow,
                  foregroundColor: AppColors.secondary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Cancel'),
              ),
              ElevatedButton.icon(
                onPressed: save,
                icon: const Icon(Icons.check, size: 18),
                label: const Text('Save Changes'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
              ),
            ],
          );
          return box.maxWidth >= 1100
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: title),
                    const SizedBox(width: 24),
                    actions,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [title, const SizedBox(height: 20), actions],
                );
        },
      ),
    ],
  );

  Widget _breadcrumb(String title, String location) => TextButton(
    onPressed: () => leave(location),
    style: TextButton.styleFrom(
      foregroundColor: AppColors.secondary,
      padding: EdgeInsets.zero,
      minimumSize: const Size(0, 28),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    child: Text(
      title,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: .7,
      ),
    ),
  );

  Widget _profile() => _EditSection(
    title: 'Basic Profile Information',
    subtitle: 'Profile details and directory contact information',
    icon: Icons.badge_outlined,
    trailing: _avatar(),
    children: [
      LayoutBuilder(
        builder: (context, box) {
          final fullName = _field(
            'Full Name',
            TextFormField(
              key: const ValueKey('edit-full-name'),
              controller: name,
              style: const TextStyle(fontSize: 16),
              decoration: _input(),
              validator: _required,
            ),
            'Legal name used on audit trails and access receipts.',
          );
          final handle = _field(
            'Username',
            TextFormField(
              key: const ValueKey('edit-username'),
              controller: username,
              style: const TextStyle(fontSize: 16),
              decoration: _input(
                prefix: const Padding(
                  padding: EdgeInsets.only(left: 14, right: 8),
                  child: Text('@'),
                ),
              ),
              validator: (v) =>
                  _required(v) ??
                  (!handleAvailable ? 'Username already in use' : null),
            ),
            'Primary handle used across connected applications.',
            badge: username.text.trim().isEmpty
                ? null
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        handleAvailable ? Icons.verified : Icons.error_outline,
                        size: 14,
                        color: handleAvailable
                            ? AppColors.success
                            : AppColors.error,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        handleAvailable ? 'Available' : 'In use',
                        style: TextStyle(
                          fontSize: 11,
                          color: handleAvailable
                              ? AppColors.success
                              : AppColors.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
          );
          final workEmail = _field(
            'Work Email',
            TextFormField(
              key: const ValueKey('edit-email'),
              controller: email,
              style: const TextStyle(fontSize: 16),
              keyboardType: TextInputType.emailAddress,
              decoration: _input(),
              validator: (v) =>
                  RegExp(
                    r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                  ).hasMatch(v?.trim() ?? '')
                  ? null
                  : 'Enter a valid email',
            ),
            'Email verification is not sent in this demo.',
            helperIcon: Icons.info_outline,
          );
          final telephone = _field(
            'Phone Number (MFA SMS fallback)',
            TextFormField(
              key: const ValueKey('edit-phone'),
              controller: phone,
              style: const TextStyle(fontSize: 16),
              keyboardType: TextInputType.phone,
              decoration: _input(),
              validator: (v) =>
                  v == null ||
                      v.trim().isEmpty ||
                      RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(v.trim())
                  ? null
                  : 'Use E.164 format, e.g. +628110000001',
            ),
            'E.164 formatted telephone number for SMS fallback.',
          );
          return box.maxWidth >= 600
              ? Column(
                  children: [
                    _pair(fullName, handle),
                    const SizedBox(height: 24),
                    _pair(workEmail, telephone),
                  ],
                )
              : Column(
                  children: [
                    fullName,
                    const SizedBox(height: 24),
                    handle,
                    const SizedBox(height: 24),
                    workEmail,
                    const SizedBox(height: 24),
                    telephone,
                  ],
                );
        },
      ),
      const SizedBox(height: 24),
      _field(
        'Department / Division',
        _select(item.department, {
          for (final e in {...departments, item.department}) e: e,
        }, (v) => item.department = v),
        'Determines corporate directory categorization and department attributes.',
      ),
    ],
  );

  Widget _avatar() => SizedBox(
    width: 58,
    height: 60,
    child: Stack(
      children: [
        CircleAvatar(
          radius: 28,
          backgroundColor: AppColors.surfaceContainerHigh,
          backgroundImage: item.portrait
              ? AssetImage(
                  item.avatarAsset.isEmpty
                      ? 'assets/images/sarah-jenkins.jpg'
                      : item.avatarAsset,
                )
              : null,
          child: item.portrait
              ? null
              : Text(
                  item.initials,
                  style: const TextStyle(color: AppColors.primary),
                ),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: SizedBox(
            width: 24,
            height: 24,
            child: IconButton(
              tooltip: 'Change Avatar',
              padding: EdgeInsets.zero,
              style: IconButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: _chooseAvatar,
              icon: const Icon(Icons.photo_camera, size: 13),
            ),
          ),
        ),
      ],
    ),
  );

  Future<void> _chooseAvatar() async {
    final portrait = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Choose a demo avatar'),
        content: const Text(
          'Select a supplied portrait or initials for this demo identity.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Use initials'),
          ),
          if (item.id == 'sarah' || item.avatarAsset.isNotEmpty)
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Use portrait'),
            ),
        ],
      ),
    );
    if (portrait != null && mounted) {
      setState(() {
        item.portrait = portrait;
        dirty = true;
      });
    }
  }

  Widget _organization() => _EditSection(
    title: 'Organization & Multi-Tenant Affiliation',
    subtitle:
        'Scoped isolation boundaries and multi-application routing policies',
    icon: Icons.domain_outlined,
    children: [
      _field(
        'Target Organization / Tenant Scope',
        _select(item.tenant, {
          for (final e in organizations.entries)
            if (item.persona == 'INTERNAL' || e.key != 'Folksart Global')
              e.key: e.value,
          if (!organizations.containsKey(item.tenant)) item.tenant: item.tenant,
        }, (v) => item.tenant = v),
        'Organization assignment determines the identity’s application access context.',
      ),
      const SizedBox(height: 24),
      const Text(
        'Authorized App Client Access Scopes',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, box) => Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final scope in const [
              ('global', 'Cross-portal master administration rights'),
              ('arthapay-app', 'Consumer fintech mobile gateway client'),
              ('merchant-portal', 'B2B Settlement & POS dashboard console'),
            ])
              SizedBox(
                width: box.maxWidth >= 650
                    ? (box.maxWidth - 24) / 3
                    : box.maxWidth,
                child: _scope(scope.$1, scope.$2),
              ),
          ],
        ),
      ),
      if (item.persona == 'EXTERNAL') ...[
        const SizedBox(height: 12),
        const Text(
          'Global scope is restricted for external identities.',
          style: TextStyle(fontSize: 12, color: AppColors.secondary),
        ),
      ],
    ],
  );

  Widget _scope(String scope, String description) {
    final enabled = scope != 'global' || item.persona == 'INTERNAL';
    return Material(
      color: AppColors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: enabled ? () => _toggleScope(scope) : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 20,
                height: 24,
                child: Checkbox(
                  value: item.appScopes.contains(scope),
                  onChanged: enabled ? (_) => _toggleScope(scope) : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      scope,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: enabled
                            ? AppColors.onSurface
                            : AppColors.secondary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      description,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.5,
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
    );
  }

  void _toggleScope(String scope) => setState(() {
    if (!item.appScopes.add(scope)) item.appScopes.remove(scope);
    dirty = true;
  });

  Widget _permissions() => _EditSection(
    title: 'Role & Permissions Assignment',
    subtitle: 'Role-based access and inherited permission policies',
    icon: Icons.security_outlined,
    children: [
      Align(
        alignment: Alignment.centerRight,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.secondaryContainer,
            borderRadius: BorderRadius.circular(100),
          ),
          child: Text(
            item.role == 'System Administrator'
                ? 'Inherited: 42 policies · demo'
                : 'Scoped role policies · demo',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      const SizedBox(height: 16),
      _field(
        'Primary System Role',
        _select(item.role, {
          for (final e in roles.entries)
            if (item.persona == 'INTERNAL' || e.key != 'System Administrator')
              e.key: e.value,
          if (!roles.containsKey(item.role)) item.role: item.role,
        }, (v) => item.role = v),
        null,
      ),
      const SizedBox(height: 20),
      _notice(
        Icons.sync_problem,
        'Automatic Cache Re-Evaluation Notice',
        'Role changes are saved to the demo workspace. Permission cache invalidation and token re-evaluation require backend integration.',
      ),
    ],
  );

  Widget _status() => _EditSection(
    title: 'Account Status',
    subtitle: 'Lifecycle stage state',
    compact: true,
    trailing: StatusBadge(item.status),
    children: [
      const Divider(height: 1, color: AppColors.surfaceContainer),
      const SizedBox(height: 20),
      RadioGroup<String>(
        groupValue: item.status,
        onChanged: (v) => setState(() {
          item.status = v!;
          dirty = true;
        }),
        child: Column(
          children: [
            for (final status in const [
              ('Active', 'Normal authentication permitted across endpoints'),
              ('Suspended', 'Temporarily held; authentication restricted'),
              ('Banned', 'Flagged for security infractions; access denied'),
              (
                'Deactivated',
                'Archived identity retained for historical records',
              ),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Material(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(() {
                      item.status = status.$1;
                      dirty = true;
                    }),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 24,
                            child: Radio<String>(value: status.$1),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  status.$1,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  status.$2,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    height: 1.5,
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
        ),
      ),
      _notice(
        Icons.bolt,
        null,
        'Saving Suspended, Banned, or Deactivated ends all active sessions in this demo.',
      ),
    ],
  );

  Widget _classification() => _EditSection(
    title: 'User Classification',
    compact: true,
    children: [
      const Text(
        'IDENTITY PERSONA',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: .8,
          color: AppColors.secondary,
        ),
      ),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            for (final persona in [
              ('INTERNAL', Icons.corporate_fare),
              ('EXTERNAL', Icons.storefront_outlined),
            ])
              Expanded(
                child: TextButton.icon(
                  onPressed: () => setPersona(persona.$1),
                  icon: Icon(persona.$2, size: 15),
                  label: Text(
                    persona.$1,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 12,
                    ),
                    foregroundColor: item.persona == persona.$1
                        ? AppColors.primary
                        : AppColors.secondary,
                    backgroundColor: item.persona == persona.$1
                        ? Colors.white
                        : Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Text(
        item.persona == 'INTERNAL'
            ? 'Internal personnel receive intranet-only security policy constraints.'
            : 'External identities are scoped to their selected organization.',
        style: const TextStyle(
          fontSize: 12,
          height: 1.5,
          color: AppColors.secondary,
        ),
      ),
      const Divider(height: 32, color: AppColors.surfaceContainer),
      _metadata('Created Date', item.createdDate),
      _metadata('Last Active Ping', item.lastActive),
      _metadata(
        'MFA Provider',
        item.mfaProvider,
        secure: item.mfaProvider != 'Not enrolled',
      ),
      _metadata('Password Age', item.passwordAge),
    ],
  );

  Widget _metadata(String label, String value, {bool secure = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: LayoutBuilder(
          builder: (context, box) => Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 5,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.secondary,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (secure) ...[
                    const Icon(
                      Icons.lock_outline,
                      size: 13,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      value,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: secure ? AppColors.success : AppColors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _danger() => Container(
    decoration: BoxDecoration(
      border: const Border(left: BorderSide(color: AppColors.error, width: 4)),
      borderRadius: BorderRadius.circular(12),
    ),
    child: _EditSection(
      title: 'Security & Danger Zone',
      subtitle: 'Disruptive identity controls · local demo',
      icon: Icons.warning_amber_rounded,
      danger: true,
      compact: true,
      children: [
        Material(
          color: AppColors.errorContainer.withValues(alpha: .3),
          borderRadius: BorderRadius.circular(12),
          child: CheckboxListTile(
            key: const ValueKey('force-session-flush'),
            value: flushSessions,
            onChanged: (v) => setState(() {
              flushSessions = v!;
              dirty = true;
            }),
            activeColor: AppColors.error,
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 8,
            ),
            title: const Text(
              'Force Session Flush',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            subtitle: const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Sign out on all active demo devices when you save changes.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: AppColors.secondary,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.errorContainer.withValues(alpha: .2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Soft-Delete Account',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.error,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Mark this identity as deactivated and end its demo sessions. The record remains in the local directory.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.6,
                  color: AppColors.secondary,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () async {
                  if (!await confirm(
                    'Deactivate this account?',
                    'Select Deactivated for this identity. Save Changes will apply it and end all demo sessions.',
                    'Deactivate',
                  )) {
                    return;
                  }
                  if (mounted) {
                    setState(() {
                      item.status = 'Deactivated';
                      dirty = true;
                    });
                  }
                },
                icon: const Icon(Icons.person_off_outlined, size: 18),
                label: const Text('Deactivate Account'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.error,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _notice(IconData icon, String? title, String message) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainer,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (title != null) ...[
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
              ],
              Text(
                message,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.6,
                  color: AppColors.secondary,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _field(
    String label,
    Widget input,
    String? helper, {
    Widget? badge,
    IconData? helperIcon,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
          ?badge,
        ],
      ),
      const SizedBox(height: 8),
      input,
      if (helper != null) ...[
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (helperIcon != null) ...[
              Icon(helperIcon, size: 14, color: AppColors.primary),
              const SizedBox(width: 5),
            ],
            Expanded(
              child: Text(
                helper,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.secondary,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ],
    ],
  );

  Widget _pair(Widget first, Widget second) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: first),
      const SizedBox(width: 24),
      Expanded(child: second),
    ],
  );

  InputDecoration _input({Widget? prefix}) => InputDecoration(
    filled: true,
    fillColor: AppColors.surfaceContainerLow,
    prefixIcon: prefix,
    prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide.none,
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  );

  Widget _select(
    String value,
    Map<String, String> options,
    ValueChanged<String> update,
  ) => DropdownButtonFormField<String>(
    key: ValueKey('${options.keys.join()}:$value'),
    initialValue: value,
    isExpanded: true,
    decoration: _input(),
    selectedItemBuilder: (context) => options.values
        .map(
          (e) => Align(
            alignment: Alignment.centerLeft,
            child: Text(
              e,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14),
            ),
          ),
        )
        .toList(),
    items: options.entries
        .map(
          (e) => DropdownMenuItem(
            value: e.key,
            child: Text(e.value, style: const TextStyle(fontSize: 14)),
          ),
        )
        .toList(),
    onChanged: (v) => setState(() {
      update(v!);
      dirty = true;
    }),
  );

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required' : null;
}

class _EditSection extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;
  final bool compact, danger;
  final List<Widget> children;
  const _EditSection({
    required this.title,
    required this.children,
    this.subtitle,
    this.icon,
    this.trailing,
    this.compact = false,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(
      compact
          ? 24
          : MediaQuery.sizeOf(context).width < 700
          ? 24
          : 32,
    ),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      boxShadow: [
        BoxShadow(
          color: AppColors.onSurface.withValues(alpha: .035),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null) ...[
              Container(
                width: compact ? 24 : 40,
                height: compact ? 28 : 40,
                decoration: compact
                    ? null
                    : BoxDecoration(
                        color: AppColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                child: Icon(
                  icon,
                  size: compact ? 22 : 24,
                  color: danger ? AppColors.error : AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: compact ? 22 : 24,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                      color: danger ? AppColors.error : AppColors.onSurface,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: AppColors.secondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
          ],
        ),
        const SizedBox(height: 24),
        ...children,
      ],
    ),
  );
}
