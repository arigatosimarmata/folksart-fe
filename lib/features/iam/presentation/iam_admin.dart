import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/iam_api.dart';
import 'iam_widgets.dart';

typedef FieldSpec = ({String key, String label, String? type});
FieldSpec field(String key, String label, [String? type]) =>
    (key: key, label: label, type: type);

class IamAdmin extends StatefulWidget {
  const IamAdmin({super.key, this.section = 'dashboard', this.id, this.mode});

  final String section;
  final String? id;
  final String? mode;

  @override
  State<IamAdmin> createState() => _IamAdminState();
}

class _IamAdminState extends State<IamAdmin> with IamActions {
  Object? result;
  Object? actionResult;
  int page = 1;
  final search = TextEditingController();
  static const routes = {
    'identities': ('Identities', '/users', 'iam:member:read'),
    'roles': ('Roles and permissions', '/roles', 'rbac:role:read'),
    'sod-rules': ('SoD rules', '/sod-rules', 'rbac:role:read'),
    'access-requests': ('Access requests', '/access-requests', ''),
    'access-reviews': ('Access reviews', '/access-reviews', 'iga:review:certify'),
    'support-recovery': (
      'Support recovery',
      '/support/recovery-requests',
      'support:recovery:initiate',
    ),
    'policies': ('Authorization policies', '/policies', 'authz:policy:read'),
    'tenants': ('Tenants', '/tenants', 'tenant:killswitch:execute'),
    'audit': ('Audit log', '/audit-logs', 'audit:log:read'),
    'notifications': ('Notifications', '/notifications', ''),
    'reports': (
      'Access summary',
      '/reports/access-summary',
      'audit:report:export',
    ),
  };

  String get section => widget.section;
  String? get id => widget.id;
  bool has(String scope) =>
      scope.isEmpty ||
      ((api.actor?['scopes'] as List?)?.contains(scope) ?? false);
  String get endpoint {
    final base = routes[section]!.$2;
    if (section == 'tenants' &&
        id == null &&
        !has('tenant:killswitch:execute') &&
        api.actor?['tenantId'] != null) {
      return '$base/${Uri.encodeComponent(api.actor!['tenantId'].toString())}';
    }
    return id == null || section == 'audit'
        ? base
        : '$base/${Uri.encodeComponent(id!)}';
  }

  @override
  void initState() {
    super.initState();
    if (section != 'dashboard' && widget.mode != 'new') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) load();
      });
    }
  }

  @override
  void didUpdateWidget(covariant IamAdmin oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.section != widget.section ||
        oldWidget.id != widget.id ||
        oldWidget.mode != widget.mode) {
      result = null;
      actionResult = null;
      message = null;
      if (section != 'dashboard' && widget.mode != 'new') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) load();
        });
      }
    }
  }

  Future<void> load() => run(() async {
    final value = await loadRows();
    if (mounted) setState(() => result = value);
  });

  Future<Object?> loadRows() async {
    final items = await api.request(
      'GET',
      endpoint,
      query: section == 'identities' && id == null
          ? {'search': search.text.trim(), 'page': page, 'limit': 20}
          : null,
    );
    if (section != 'audit' || id == null) return items;
    return records(
      items,
    ).where((item) => item['target'] == id || item['actorId'] == id).toList();
  }

  Future<void> mutate(
    String method,
    String path,
    String title,
    List<FieldSpec> fields, {
    Json initial = const {},
    bool keepResult = false,
  }) async {
    final payload = fields.isEmpty
        ? <String, dynamic>{}
        : await showDialog<Json>(
            context: context,
            builder: (_) =>
                _InputDialog(title: title, fields: fields, initial: initial),
          );
    if (payload == null || !mounted) return;
    if (method == 'DELETE' &&
        !await confirmIam(
          context,
          title,
          'This action may affect active access. Continue?',
        )) {
      return;
    }
    await _sendMutate(
      method,
      path,
      payload,
      successMessage: keepResult ? 'Request completed.' : 'Change saved.',
      keepResult: keepResult,
    );
  }

  List<FieldSpec> get roleFields => [
    field('displayName', 'Display name'),
    field('description', 'Description', 'optional'),
    field('permissions', 'Permission keys separated by commas', 'list'),
  ];
  List<FieldSpec> get policyFields => [
    field('name', 'Name'),
    field('description', 'Description', 'optional'),
    field('effect', 'Effect (allow or deny)'),
    field('resourcePattern', 'Resource pattern'),
    field('actionPattern', 'Action pattern'),
    field('celExpression', 'CEL expression', 'optional'),
    field('enforcementMode', 'Enforcement mode (dry_run or enforced)', 'optional'),
    field('priority', 'Priority', 'number'),
    field('isActive', 'Active', 'boolean'),
  ];

  List<FieldSpec> get sodCreateFields => [
    field('ruleCode', 'Rule code (e.g. SOD-10)'),
    field('roleAId', 'Role A ID'),
    field('roleBId', 'Role B ID'),
    field(
      'enforcementMode',
      'Enforcement mode (block or require_security_approval)',
    ),
    field('reason', 'Reason'),
  ];

  List<FieldSpec> get sodEditFields => [
    field(
      'enforcementMode',
      'Enforcement mode (block or require_security_approval)',
    ),
    field('reason', 'Reason'),
    field('isActive', 'Active', 'boolean'),
  ];

  List<Widget> topActions() => switch (section) {
    'identities' when id == null && has('iam:member:manage') => [
      button('Enroll identity', () => context.go('/identities/new')),
    ],
    'access-requests' when has('iga:request:create') => [
      button(
        'Request access',
        () => mutate('POST', endpoint, 'Request access', [
          field('roleId', 'Role ID'),
          field('reason', 'Business reason'),
          field('durationHours', 'Duration in hours', 'number'),
          field('multiStage', 'Require multi-stage approval', 'boolean'),
          field(
            'delegateApproverId',
            'Delegate approver ID (optional)',
            'optional',
          ),
        ], initial: const {'multiStage': false}),
      ),
    ],
    'sod-rules' => [
      if (has('rbac:sod:manage'))
        button(
          'Create SoD rule',
          () => mutate('POST', endpoint, 'Create SoD rule', sodCreateFields),
        ),
    ],
    'access-reviews' => [
      if (has('iga:review:manage'))
        button(
          'Create campaign',
          () => mutate('POST', endpoint, 'Create access review campaign', [
            field('name', 'Campaign name'),
          ]),
        ),
    ],
    'support-recovery' => [
      if (has('support:recovery:initiate'))
        button(
          'Initiate recovery',
          () => mutate('POST', endpoint, 'Initiate support recovery', [
            field('targetUserId', 'Target user ID'),
            field('evidenceRef', 'Evidence reference'),
            field('reason', 'Recovery reason'),
          ]),
        ),
    ],
    'roles' => [
      if (has('rbac:role:manage'))
        button(
          'Create role',
          () => mutate('POST', endpoint, 'Create role', [
            field('name', 'Role key'),
            ...roleFields,
          ]),
        ),
      button(
        'Permission catalog',
        () => run(() async {
          final data = await api.request('GET', '/permissions');
          if (mounted) setState(() => actionResult = data);
        }),
      ),
      if (has('rbac:role:assign')) button('Assign role', assignRole),
    ],
    'policies' => [
      if (has('authz:policy:manage'))
        button(
          'Create policy',
          () => mutate('POST', endpoint, 'Create policy', policyFields),
        ),
      button(
        'Evaluate policy',
        () => mutate('POST', '/policies/evaluate', 'Evaluate policy', [
          field('userId', 'User ID'),
          field('resource', 'Resource'),
          field('action', 'Action'),
        ], keepResult: true),
      ),
    ],
    'tenants' => [
      if (has('tenant:killswitch:execute'))
        button(
          'Create tenant',
          () => mutate('POST', endpoint, 'Create tenant', [
            field('name', 'Tenant name'),
            field('slug', 'Tenant slug'),
            field('dataRegion', 'Data region'),
          ]),
        ),
      if (has('tenant:policy:manage') && api.actor?['tenantId'] != null)
        button(
          'Tenant settings',
          () => tenantSettings(api.actor!['tenantId'].toString()),
        ),
    ],
    'audit' => [
      if (has('audit:log:read'))
        button(
          'Verify / Sign audit chain',
          () => mutate(
            'POST',
            '/audit-logs/sign',
            'Sign audit chain',
            [],
            keepResult: true,
          ),
        ),
    ],
    'notifications' => [
      if (has('tenant:policy:manage')) ...[
        button(
          'Notification rules',
          () => run(() async {
            final data = await api.request('GET', '/notification-rules');
            if (mounted) setState(() => actionResult = data);
          }),
        ),
        button(
          'Create rule',
          () => mutate(
            'POST',
            '/notification-rules',
            'Create notification rule',
            [
              field('name', 'Rule name'),
              field('trigger', 'Trigger event', 'optional'),
              field('severity', 'Severity (Low, Medium, High, Critical)'),
              field('channels', 'Channels separated by commas', 'list'),
              field('fallbackChannel', 'Fallback channel', 'optional'),
            ],
            keepResult: true,
          ),
        ),
      ],
    ],
    'reports' => [
      button(
        'Risk score trend',
        () => run(() async {
          final data = await api.request('GET', '/reports/risk-score-trend');
          if (mounted) setState(() => actionResult = data);
        }),
      ),
    ],
    _ => [],
  };

  Future<void> assignRole() async {
    final data = await showDialog<Json>(
      context: context,
      builder: (_) => _InputDialog(
        title: 'Assign role',
        fields: [
          field('userId', 'User or membership ID'),
          field('roleId', 'Role ID'),
        ],
      ),
    );
    if (data == null || !mounted) return;
    await _sendMutate(
      'POST',
      '/roles/assign/${Uri.encodeComponent(data['userId'].toString())}',
      {'roleId': data['roleId'], 'source': 'direct'},
      successMessage: 'Role assigned.',
      keepResult: true,
    );
  }

  Future<void> tenantSettings(String tid) async {
    await mutate(
      'PUT',
      '/tenants/${Uri.encodeComponent(tid)}/security-policy',
      'Tenant security policy',
      [field('securityPolicy', 'Security policy (JSON object)', 'json')],
      keepResult: true,
    );
  }

  Future<void> _sendMutate(
    String method,
    String path,
    Object? payload, {
    String successMessage = 'Change saved.',
    bool keepResult = false,
  }) async {
    final key = actionKey();
    Future<void> send() async {
      final response = await api.request(
        method,
        path,
        body: method == 'DELETE' ? null : payload,
        key: key,
      );
      if (!mounted) return;
      if (widget.mode == 'new' || (method == 'DELETE' && id != null)) {
        context.go('/identities');
        return;
      }
      if (!keepResult) {
        try {
          result = await loadRows();
        } on IamFailure catch (failure) {
          if (mounted) {
            setState(
              () =>
                  message = 'Change saved. Refresh failed: ${failure.message}',
            );
          }
          return;
        }
      }
      if (mounted) {
        setState(() {
          message = successMessage;
          actionResult = keepResult ? response : null;
        });
      }
    }

    await run(
      send,
      handle: (failure) async {
        if (failure.code == 'REQUEST_ALREADY_FINALIZED') {
          try {
            final items = await loadRows();
            if (mounted) setState(() => result = items);
          } on IamFailure {
            // Keep the decision conflict visible even if reloading failed.
          }
          return false;
        }
        if (failure.code != 'STEP_UP_MFA_REQUIRED') return false;
        if (api.actor?['mfaEnabled'] != true) {
          setState(() {
            message =
                'Set up your authenticator from Account and security first.';
            error = true;
          });
          return true;
        }
        final factor = await showDialog<Json>(
          context: context,
          builder: (_) => _InputDialog(
            title: 'Verify privileged action',
            fields: [field('code', 'Authenticator code', 'secret')],
          ),
        );
        if (factor == null || !mounted) return true;
        try {
          await api.request('POST', '/auth/mfa/verify', body: factor);
          await send();
        } on IamFailure catch (failure) {
          if (mounted) {
            setState(() {
              message = failure.message;
              error = true;
            });
          }
        }
        return true;
      },
    );
  }

  List<Widget> rowActions(Json item) {
    final itemId = Uri.encodeComponent(item['id'].toString());
    final path = '${routes[section]!.$2}/$itemId';
    switch (section) {
      case 'identities':
        return [
          if (id == null)
            button('View', () => context.go('/identities/$itemId')),
          if (id != null && widget.mode != 'edit' && has('iam:member:manage'))
            button('Edit', () => context.go('/identities/$itemId/edit')),
          if (id != null && has('kyc:verification:read'))
            button('KYC', () => context.go('/kyc?user=$itemId')),
          if (id != null && has('audit:log:read'))
            button('Audit', () => context.go('/identities/$itemId/audit')),
          if (widget.mode == 'edit' && has('iam:member:manage')) ...[
            button(
              'Update status',
              () => mutate('PATCH', path, 'Update status', [
                field('status', 'Status'),
              ], initial: item),
            ),
            button(
              'Offboard',
              () => mutate('DELETE', path, 'Offboard identity', []),
            ),
          ],
        ];
      case 'roles' when has('rbac:role:manage') && item['isSystem'] != true:
        return [
          button(
            'Edit',
            () => mutate('PATCH', path, 'Edit role', roleFields, initial: item),
          ),
          button('Delete', () => mutate('DELETE', path, 'Delete role', [])),
        ];
      case 'sod-rules' when has('rbac:sod:manage'):
        return [
          button(
            'Edit',
            () => mutate(
              'PATCH',
              path,
              'Edit SoD rule',
              sodEditFields,
              initial: item,
            ),
          ),
          button('Delete', () => mutate('DELETE', path, 'Delete SoD rule', [])),
        ];
      case 'policies':
        return [
          if (has('authz:policy:manage')) ...[
            button(
              'Edit',
              () => mutate(
                'PATCH',
                path,
                'Edit policy',
                policyFields,
                initial: item,
              ),
            ),
            button('Delete', () => mutate('DELETE', path, 'Delete policy', [])),
          ],
          if (has('authz:policy:read'))
            button(
              'Validate CEL',
              () => mutate(
                'POST',
                '$path/validate',
                'Validate / Dry-run CEL policy',
                [
                  field('userId', 'Test User ID (optional)', 'optional'),
                  field('resource', 'Test Resource (optional)', 'optional'),
                  field('action', 'Test Action (optional)', 'optional'),
                ],
                keepResult: true,
              ),
            ),
        ];
      case 'access-requests'
          when item['userId'] != api.actor?['id'] &&
              item['status'].toString().toLowerCase() == 'pending' &&
              (has('iga:request:approve_l1') ||
                  has('iga:request:approve_l2') ||
                  item['delegateApproverId'] == api.actor?['id']):
        final step = item['currentStep']?.toString() ?? 'l1_manager';
        final canDecide =
            (step == 'l2_security' && has('iga:request:approve_l2')) ||
            (step != 'l2_security' &&
                (has('iga:request:approve_l1') ||
                    has('iga:request:approve_l2') ||
                    item['delegateApproverId'] == api.actor?['id']));
        return [
          if (canDecide) ...[
            button(
              'Approve',
              () => mutate('POST', '$path/approve', 'Approve request', [
                field('note', 'Note', 'optional'),
              ]),
            ),
            button(
              'Reject',
              () => mutate('POST', '$path/reject', 'Reject request', [
                field('reason', 'Reason'),
              ]),
            ),
          ],
          button(
            'Delegate',
            () => mutate('PATCH', '$path/delegate', 'Delegate JIT approval', [
              field('delegateApproverId', 'Delegate approver user ID'),
            ]),
          ),
        ];
      case 'access-reviews'
          when has('iga:review:certify') &&
              item['status'].toString().toLowerCase() != 'completed':
        final reviewItems = records(item['items']);
        return [
          for (final entry in reviewItems)
            if (entry['decision'].toString().toLowerCase() == 'pending' &&
                entry['userId'] != api.actor?['id']) ...[
              button(
                'Keep: ${entry['userName'] ?? entry['userId']}/${entry['roleName'] ?? entry['roleId']}',
                () => mutate('POST', '$path/certify', 'Certify Keep', [
                  field('itemId', 'Review item ID'),
                  field('decision', 'Decision (keep or revoke)'),
                  field('note', 'Certification note', 'optional'),
                ], initial: {
                  'itemId': entry['id'],
                  'decision': 'keep',
                }),
              ),
              button(
                'Revoke: ${entry['userName'] ?? entry['userId']}/${entry['roleName'] ?? entry['roleId']}',
                () => mutate('POST', '$path/certify', 'Certify Revoke', [
                  field('itemId', 'Review item ID'),
                  field('decision', 'Decision (keep or revoke)'),
                  field('note', 'Revocation reason', 'optional'),
                ], initial: {
                  'itemId': entry['id'],
                  'decision': 'revoke',
                }),
              ),
            ],
        ];
      case 'support-recovery'
          when item['status'].toString().toLowerCase() == 'pending' &&
              item['makerAdminId'] != api.actor?['id'] &&
              has('support:recovery:approve'):
        return [
          button(
            'Approve',
            () => mutate('POST', '$path/approve', 'Approve support recovery', []),
          ),
          button(
            'Reject',
            () => mutate('POST', '$path/reject', 'Reject support recovery', [
              field('reason', 'Reason'),
            ]),
          ),
        ];
      case 'tenants':
        return [
          if (has('tenant:killswitch:execute')) ...[
            button(
              'Deactivate tenant',
              () => mutate(
                'DELETE',
                path,
                'Deactivate tenant ${item['slug']}',
                [],
              ),
            ),
            button(
              'Kill-Switch (4-Eyes)',
              () => mutate(
                'POST',
                '$path/kill-switch',
                'Tenant Kill-Switch (${item['slug']})',
                [
                  field('scope', 'Scope (all_sessions or tenant)', 'optional'),
                  field('reason', 'Reason'),
                  field('emergency', 'Emergency break-glass', 'boolean'),
                  field(
                    'approveRequestId',
                    'Pending request ID (for 2nd admin approval)',
                    'optional',
                  ),
                ],
                initial: const {'scope': 'all_sessions', 'emergency': false},
                keepResult: true,
              ),
            ),
            button(
              'View kill-switch requests',
              () => run(() async {
                final data = await api.request('GET', '$path/kill-switch');
                if (mounted) setState(() => actionResult = data);
              }),
            ),
          ],
          if (has('tenant:policy:manage')) ...[
            button(
              'Edit',
              () => mutate('PATCH', path, 'Edit tenant', [
                field('name', 'Name'),
                field('dataRegion', 'Data region'),
              ], initial: item),
            ),
            button(
              'OIDC / SAML settings',
              () => mutate(
                'PUT',
                '$path/idp-configs',
                'Configure OIDC / SAML provider',
                [
                  field('providerAlias', 'Provider alias'),
                  field('protocol', 'Protocol (oidc or saml)', 'optional'),
                  field('issuerUrl', 'Issuer / SSO URL'),
                  field('clientId', 'Client ID / SP Entity ID'),
                  field(
                    'clientSecret',
                    'Client secret (OIDC)',
                    'optional-secret',
                  ),
                  field('jwksUri', 'JWKS URI (OIDC)', 'optional'),
                  field(
                    'samlMetadataXml',
                    'SAML IdP metadata XML / PEM',
                    'optional',
                  ),
                ],
                initial: const {'protocol': 'oidc'},
              ),
            ),
            button(
              'Rotate SCIM token',
              () => mutate(
                'PUT',
                '$path/scim-config',
                'Rotate SCIM provisioning config',
                [
                  field(
                    'providerAlias',
                    'Provider alias (default scim)',
                    'optional',
                  ),
                  field(
                    'ipAllowlist',
                    'Allowed CIDRs/IPs (comma separated)',
                    'list',
                  ),
                ],
                initial: const {'providerAlias': 'scim'},
                keepResult: true,
              ),
            ),
          ],
        ];
      case 'notifications' when item['read'] != true:
        return [
          button(
            'Mark as read',
            () => mutate('PATCH', '$path/read', 'Mark as read', []),
          ),
        ];
      default:
        return [];
    }
  }

  Widget button(String title, VoidCallback onPressed) => OutlinedButton(
    onPressed: busy || retryIn > 0 ? null : onPressed,
    child: Text(title),
  );

  Widget record(Json item) {
    final title =
        item['title'] ??
        item['displayName'] ??
        item['name'] ??
        item['ruleCode'] ??
        item['roleName'] ??
        item['action'] ??
        item['id'];
    final actions = rowActions(item);
    return ExpansionTile(
      title: Text(title?.toString() ?? 'Details'),
      subtitle: Text(
        [
          item['email'],
          item['status'],
          item['severity'],
        ].whereType<String>().join(' · '),
      ),
      children: [
        _RecordDetails(item),
        if (actions.isNotEmpty)
          Wrap(spacing: 8, runSpacing: 6, children: actions),
      ],
    );
  }

  String _details(Object? value) =>
      const JsonEncoder.withIndent('  ').convert(value);

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (section == 'dashboard') {
      return IamPage(
        title: 'Governance Console',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            IamMessage('${api.actor?['name'] ?? 'Workforce account'}'),
            for (final route in routes.entries)
              if (has(route.value.$3) ||
                  (route.key == 'tenants' && has('tenant:policy:manage')) ||
                  (route.key == 'access-reviews' && has('iga:review:manage')) ||
                  (route.key == 'support-recovery' &&
                      has('support:recovery:approve')))
                ListTile(
                  title: Text(route.value.$1),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go('/${route.key}'),
                ),
            if (has('kyc:verification:read') ||
                has('kyc:verification:decide_l1'))
              ListTile(
                title: const Text('KYC review'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/kyc'),
              ),
            if (has('tenant:policy:manage') &&
                !has('tenant:killswitch:execute'))
              ListTile(
                title: const Text('Tenant settings'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => tenantSettings(api.actor!['tenantId'].toString()),
              ),
            ListTile(
              title: const Text('Account and security'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go('/profile'),
            ),
            feedback(),
          ],
        ),
      );
    }
    final items = records(result);
    return IamPage(
      title: widget.mode == 'new' ? 'Enroll identity' : routes[section]!.$1,
      back: id == null && widget.mode != 'new' ? '/dashboard' : '/identities',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.mode == 'new')
            button(
              'Enter identity details',
              () => mutate('POST', '/users', 'Enroll identity', [
                field('name', 'Name'),
                field('email', 'Email'),
                field('department', 'Department'),
                field('role', 'Role key (optional)', 'optional'),
              ]),
            ),
          if (widget.mode != 'new') ...[
            if (section == 'identities' && id == null) ...[
              IamField('Search identities', search, required: false),
              button('Search', () {
                setState(() => page = 1);
                load();
              }),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [button('Refresh', load), ...topActions()],
            ),
            if (result is Json &&
                (id != null ||
                    (section == 'tenants' &&
                        !has('tenant:killswitch:execute')))) ...[
              _RecordDetails(object(result)),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: rowActions(object(result)),
              ),
            ] else if (result is Json)
              _RecordDetails(object(result)),
            if (result is List && items.isEmpty)
              const IamMessage('No records found.'),
            for (final item in items) record(item),
            if (section == 'identities' && id == null)
              Row(
                children: [
                  if (page > 1)
                    button('Previous', () {
                      setState(() => page--);
                      load();
                    }),
                  const SizedBox(width: 8),
                  Text('Page $page'),
                  const SizedBox(width: 8),
                  if (items.length == 20)
                    button('Next', () {
                      setState(() => page++);
                      load();
                    }),
                ],
              ),
          ],
          if (actionResult != null) SelectableText(_details(actionResult)),
          feedback(),
        ],
      ),
    );
  }
}

class _RecordDetails extends StatelessWidget {
  const _RecordDetails(this.record);

  final Json record;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(:key, :value) in record.entries)
          if (value != null && value.toString().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    key.replaceAllMapped(
                      RegExp(r'([a-z])([A-Z])'),
                      (match) => '${match[1]} ${match[2]!.toLowerCase()}',
                    ),
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  SelectableText(
                    value is List ? value.join(', ') : value.toString(),
                  ),
                ],
              ),
            ),
      ],
    ),
  );
}

class _InputDialog extends StatefulWidget {
  const _InputDialog({
    required this.title,
    required this.fields,
    this.initial = const {},
  });

  final String title;
  final List<FieldSpec> fields;
  final Json initial;

  @override
  State<_InputDialog> createState() => _InputDialogState();
}

class _InputDialogState extends State<_InputDialog> {
  final form = GlobalKey<FormState>();
  late final controllers = {
    for (final entry in widget.fields)
      entry.key: TextEditingController(text: initialValue(entry)),
  };
  String? error;

  String initialValue(FieldSpec field) {
    final value = widget.initial[field.key];
    if (value is List) return value.join(', ');
    if (field.type == 'json') return jsonEncode(value ?? {});
    if (field.type == 'boolean') return (value ?? true).toString();
    return value?.toString() ?? '';
  }

  void submit() {
    if (!form.currentState!.validate()) return;
    final payload = <String, dynamic>{};
    try {
      for (final item in widget.fields) {
        final value = controllers[item.key]!.text.trim();
        payload[item.key] = switch (item.type) {
          'number' => int.parse(value),
          'list' =>
            value
                .split(',')
                .map((part) => part.trim())
                .where((part) => part.isNotEmpty)
                .toList(),
          'json' => jsonDecode(value) as Map<String, dynamic>,
          'boolean' => bool.parse(value, caseSensitive: false),
          'secret' || 'optional-secret' => controllers[item.key]!.text,
          _ => value,
        };
      }
    } catch (_) {
      setState(
        () => error = 'Check numbers, true/false values, and JSON format.',
      );
      return;
    }
    Navigator.of(context).pop(payload);
  }

  @override
  void dispose() {
    for (final controller in controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final item in widget.fields)
                IamField(
                  item.label,
                  controllers[item.key]!,
                  required: !const [
                    'optional',
                    'list',
                    'optional-secret',
                  ].contains(item.type),
                  secret:
                      item.type == 'secret' || item.type == 'optional-secret',
                  keyboard: item.type == 'number' ? TextInputType.number : null,
                ),
              if (error != null) IamMessage(error!, error: true),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: submit, child: const Text('Continue')),
    ],
  );
}
