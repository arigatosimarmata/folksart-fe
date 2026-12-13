import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import '../../../core/platform/file_picker.dart';
import '../../../core/widgets/governance_widgets.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_colors.dart';
import '../data/identity_workspace.dart';

const _blue = Color(0xFF2563EB),
    _ink = Color(0xFF0F172A),
    _slate = Color(0xFF64748B),
    _muted = Color(0xFF94A3B8);
const _light = Color(0xFFF8FAFC),
    _line = Color(0xFFE2E8F0),
    _green = Color(0xFF059669);
const _blue50 = Color(0xFFEFF6FF);

class IdentityFormPage extends StatefulWidget {
  final String? draftId;
  const IdentityFormPage({super.key, this.draftId});
  @override
  State<IdentityFormPage> createState() => _IdentityFormPageState();
}

class _IdentityFormPageState extends State<IdentityFormPage> {
  final workspace = IdentityWorkspace.instance;
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController(),
      email = TextEditingController(),
      username = TextEditingController(),
      phone = TextEditingController(),
      password = TextEditingController();
  final scroll = ScrollController();
  final viewportKey = GlobalKey(),
      gridKey = GlobalKey(),
      leftKey = GlobalKey(),
      rightKey = GlobalKey();
  late IdentityRecord item;
  bool dirty = false, hydrating = false, showPassword = false;
  String country = '+62';
  static const tenants = {
    'Folksart Global': 'Folksart Global Core (Internal Root)',
    'Partner Organization': 'PT Mitra Artha Sejahtera [Merchant ID: M-8821]',
    'CV Logistik Cepat': 'CV Logistik Cepat [Vendor ID: V-4190]',
    'Artha Retail': 'ArthaPay Retail Division [Tenant ID: T-0102]',
  };
  static const apps = {
    'global_iam': 'folksart-iam-core (Global Console)',
    'merchant_portal': 'merchant-ops-portal.folksart.io',
    'arthapay_app': 'arthapay-mobile-prod (iOS / Android)',
    'partner_gateway': 'api.partner-gateway.io',
  };
  static const countries = {
    '+62': '🇮🇩 +62',
    '+65': '🇸🇬 +65',
    '+1': '🇺🇸 +1',
    '+44': '🇬🇧 +44',
    '+60': '🇲🇾 +60',
  };

  @override
  void initState() {
    super.initState();
    item =
        workspace.drafts
            .where((e) => e.id == widget.draftId)
            .firstOrNull
            ?.copy() ??
        IdentityRecord(
          id: const Uuid().v4(),
          uid: 'usr_${const Uuid().v4().replaceAll('-', '').substring(0, 10)}',
          name: 'Aditya Nugraha',
          email: 'aditya.n@folksart.io',
          username: 'aditya.nugraha',
          phone: '+6281244910023',
          role: 'Merchant Admin',
          devices: 0,
          kycStatus: 'Verified',
        );
    hydrate();
    for (final c in [name, email, username, phone]) {
      c.addListener(changed);
    }
    password.addListener(() {
      if (!hydrating) setState(() => dirty = true);
    });
  }

  void hydrate() {
    hydrating = true;
    name.text = item.name;
    email.text = item.email;
    username.text = item.username;
    country =
        countries.keys.where((e) => item.phone.startsWith(e)).firstOrNull ??
        '+62';
    final digits = item.phone.startsWith(country)
        ? item.phone.substring(country.length)
        : item.phone;
    phone.text = digits == '81244910023' ? '812-4491-0023' : digits;
    password.clear();
    hydrating = false;
  }

  void changed() {
    if (hydrating) return;
    setState(() {
      item.name = name.text;
      item.email = email.text;
      item.username = username.text;
      item.phone = '$country${phone.text.replaceAll(RegExp(r'[^0-9]'), '')}';
      dirty = true;
    });
  }

  @override
  void dispose() {
    for (final c in [name, email, username, phone, password]) {
      c.dispose();
    }
    scroll.dispose();
    super.dispose();
  }

  bool get unique => !workspace.identities.any(
    (e) =>
        e.id != item.id &&
        (e.email.toLowerCase() == email.text.trim().toLowerCase() ||
            e.username.toLowerCase() == username.text.trim().toLowerCase() ||
            (e.phone.isNotEmpty && e.phone == item.phone)),
  );
  bool get validEmail =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email.text.trim());
  bool get validPhone => RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(item.phone);
  bool get identifiersReady =>
      name.text.trim().isNotEmpty &&
      username.text.trim().isNotEmpty &&
      validEmail &&
      validPhone &&
      unique;
  int get score =>
      40 +
      (item.mfa ? 28 : 0) +
      (item.forcePasswordChange ? 16 : 0) +
      (item.credentialMode == 'auto_temp' ? 12 : 0);
  String get tier => switch (item.role) {
    'System Administrator' => 'Super Admin',
    'Financial Analyst' => 'Analyst',
    _ => 'Org Admin',
  };

  Future<void> cancel() async {
    if (dirty) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Discard unsaved changes?'),
          content: const Text('Your latest edits have not been saved.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep editing'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Discard'),
            ),
          ],
        ),
      );
      if (leave != true || !mounted) return;
    }
    if (mounted) context.go('/identities');
  }

  void save() {
    if (!formKey.currentState!.validate()) {
      showFeedback(
        context,
        'Review the required identity fields.',
        error: true,
      );
      return;
    }
    if (!unique) {
      showFeedback(
        context,
        'An email, username, or phone already belongs to another demo identity.',
        error: true,
      );
      return;
    }
    item.name = name.text.trim();
    item.email = email.text.trim();
    item.username = username.text.trim();
    item.appScopes = {
      switch (item.primaryApp) {
        'global_iam' => 'global',
        'arthapay_app' => 'arthapay-app',
        _ => 'merchant-portal',
      },
    };
    workspace.save(item.copy());
    password.clear();
    dirty = false;
    context.go('/identities/${item.id}');
    showFeedback(
      context,
      'Demo identity created. No credentials have been dispatched.',
    );
  }

  void saveDraft() {
    workspace.saveDraft(item);
    password.clear();
    setState(() => dirty = false);
    showFeedback(
      context,
      'Draft saved for this demo session. Passwords are not retained.',
    );
  }

  void persona(String value) => setState(() {
    item.persona = value;
    if (value == 'EXTERNAL') {
      item.tenant = 'Partner Organization';
      item.kycStatus = 'Not requested';
      if (item.role == 'System Administrator') item.role = 'Merchant Admin';
    }
    dirty = true;
  });

  Future<void> upload() async {
    try {
      final file = await pickLocalFile(
        accept: 'image/png,image/jpeg,image/webp',
        maxBytes: 2 * 1024 * 1024,
      );
      if (file != null && mounted) {
        setState(() {
          item.avatarBytes = file.bytes;
          dirty = true;
        });
      }
    } catch (error) {
      if (mounted) {
        showFeedback(context, 'Unable to load image: $error', error: true);
      }
    }
  }

  Future<void> bulkImport() async {
    try {
      final file = await pickLocalFile(
        accept: '.csv,text/csv',
        maxBytes: 1024 * 1024,
      );
      if (file == null || !mounted) return;
      final rows = _parseCsv(
        utf8.decode(file.bytes).replaceFirst('\uFEFF', ''),
      );
      if (rows.length < 2) {
        throw const FormatException(
          'Include a header and at least one identity.',
        );
      }
      final header = rows.first.map((s) => s.trim().toLowerCase()).toList();
      if (!['name', 'email', 'username'].every(header.contains)) {
        throw const FormatException('Required columns: name,email,username.');
      }
      final imported = <IdentityRecord>[];
      for (final row in rows.skip(1)) {
        String cell(String key) {
          final index = header.indexOf(key);
          return index >= 0 && index < row.length ? row[index].trim() : '';
        }

        if (cell('name').isEmpty ||
            !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(cell('email')) ||
            cell('username').isEmpty) {
          throw const FormatException(
            'Each row needs a name, valid email and username.',
          );
        }
        imported.add(
          IdentityRecord(
            id: const Uuid().v4(),
            name: cell('name'),
            email: cell('email'),
            username: cell('username'),
            phone: cell('phone'),
            role: 'Merchant Admin',
            devices: 0,
          ),
        );
      }
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Import ${imported.length} draft identities?'),
          content: const Text(
            'CSV rows will become local provisioning drafts for review. No accounts or credentials are dispatched.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Import Drafts'),
            ),
          ],
        ),
      );
      if (confirm == true && mounted) {
        for (final draft in imported) {
          workspace.saveDraft(draft);
        }
        setState(() {});
        showFeedback(context, '${imported.length} drafts imported.');
      }
    } catch (error) {
      if (mounted) {
        showFeedback(context, 'CSV import failed: $error', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final theme = base.copyWith(
      textTheme: base.textTheme.apply(
        fontFamily: 'PlusJakartaSans',
        bodyColor: _ink,
        displayColor: _ink,
      ),
      colorScheme: base.colorScheme.copyWith(
        primary: _blue,
        onPrimary: Colors.white,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _light.withValues(alpha: .7),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _line.withValues(alpha: .8)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _blue, width: 2),
        ),
      ),
    );
    return Theme(
      data: theme,
      child: Builder(
        builder: (context) => DefaultTextStyle.merge(
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 14,
            height: 4 / 3,
          ),
          child: ColoredBox(
            key: viewportKey,
            color: _light,
            child: LayoutBuilder(
              builder: (context, viewport) {
                final wide =
                    MediaQuery.sizeOf(context).width >= 1024 &&
                    viewport.maxWidth >= 700;
                final pad = MediaQuery.sizeOf(context).width >= 1024
                    ? 32.0
                    : 24.0;
                return Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    controller: scroll,
                    padding: EdgeInsets.all(pad),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1376),
                        child: SizedBox(
                          width: double.infinity,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _header(),
                              const SizedBox(height: 24),
                              LayoutBuilder(
                                builder: (context, box) {
                                  final left = Column(
                                    key: leftKey,
                                    children: [
                                      _classification(),
                                      const SizedBox(height: 24),
                                      _mapping(),
                                      const SizedBox(height: 24),
                                      _security(),
                                    ],
                                  );
                                  final right = Column(
                                    key: rightKey,
                                    children: [
                                      _manifest(),
                                      const SizedBox(height: 24),
                                      _faq(),
                                    ],
                                  );
                                  if (!wide) {
                                    return Column(
                                      children: [
                                        left,
                                        const SizedBox(height: 32),
                                        right,
                                      ],
                                    );
                                  }
                                  final rightWidth = (box.maxWidth - 64) / 3;
                                  return Row(
                                    key: gridKey,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(child: left),
                                      const SizedBox(width: 32),
                                      SizedBox(
                                        width: rightWidth,
                                        child: AnimatedBuilder(
                                          animation: scroll,
                                          builder: (context, child) {
                                            final grid =
                                                gridKey.currentContext
                                                        ?.findRenderObject()
                                                    as RenderBox?;
                                            final viewport =
                                                viewportKey.currentContext
                                                        ?.findRenderObject()
                                                    as RenderBox?;
                                            final left =
                                                leftKey.currentContext
                                                        ?.findRenderObject()
                                                    as RenderBox?;
                                            final right =
                                                rightKey.currentContext
                                                        ?.findRenderObject()
                                                    as RenderBox?;
                                            var offset = 0.0;
                                            if (scroll.hasClients &&
                                                grid?.hasSize == true &&
                                                viewport?.hasSize == true &&
                                                left?.hasSize == true &&
                                                right?.hasSize == true) {
                                              final origin =
                                                  grid!
                                                      .localToGlobal(
                                                        Offset.zero,
                                                        ancestor: viewport,
                                                      )
                                                      .dy +
                                                  scroll.offset;
                                              final limit =
                                                  (left!.size.height -
                                                          right!.size.height)
                                                      .clamp(
                                                        0.0,
                                                        double.infinity,
                                                      );
                                              offset =
                                                  (scroll.offset - origin + 24)
                                                      .clamp(0.0, limit);
                                            }
                                            return Transform.translate(
                                              offset: Offset(0, offset),
                                              child: child,
                                            );
                                          },
                                          child: right,
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                              const SizedBox(height: 20),
                              const Text(
                                'Design preview · Local demo only. Cluster, RBAC, posture, HSM and pre-flight claims are illustrative; no email, SMS or credentials are sent.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: _slate,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() => LayoutBuilder(
    builder: (context, box) {
      final info = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 7,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _crumb('Governance'),
              _symbol(_Symbols.chevronRight, size: 14, color: _muted),
              _crumb('Identities Directory', onTap: cancel),
              _symbol(_Symbols.chevronRight, size: 14, color: _muted),
              const Text(
                'Provision New Identity',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _blue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Provision New Identity',
                style: TextStyle(
                  height: 4 / 3,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.6,
                ),
              ),
              _tag(
                'Cluster v4.9 Active',
                color: const Color(0xFF047857),
                background: const Color(0xFFECFDF5),
                dot: true,
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Create organizational credentials, assign tenant roles, and enforce security policies across distributed clusters.',
            style: TextStyle(fontSize: 12, color: _slate, height: 1.5),
          ),
        ],
      );
      final actions = Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _topButton('Bulk CSV Import', _Symbols.download, bulkImport),
          _topButton(
            'Drafts (${workspace.drafts.length})',
            _Symbols.history,
            drafts,
          ),
        ],
      );
      return box.maxWidth >= 1100
          ? Row(
              children: [
                Expanded(child: info),
                const SizedBox(width: 16),
                actions,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [info, const SizedBox(height: 16), actions],
            );
    },
  );

  Widget _classification() => _StepCard(
    number: 1,
    title: 'Classification & Multi-Identifiers',
    subtitle:
        'Determine IAM partition tier and register multi-credential identifiers.',
    children: [
      _label('Identity Classification', required: true, upper: true),
      const SizedBox(height: 10),
      _columns(
        [
          _classificationCard(
            'INTERNAL',
            'Internal Identity',
            'Folksart core staff, root systems engineers, and operations delegates.',
            _Symbols.verifiedUser,
            ['SSO / Okta Binding', 'Privileged Access'],
          ),
          _classificationCard(
            'EXTERNAL',
            'External Identity',
            'Merchants, logistics vendors, external API partners, and retail consumers.',
            _Symbols.storefront,
            ['Tenant Scoped', 'OAuth2 Client'],
          ),
        ],
        breakpoint: 500,
        stretch: true,
        gap: 12,
      ),
      const SizedBox(height: 24),
      _avatarEditor(),
      const SizedBox(height: 24),
      _columns([
        _field(
          'Full Legal Name',
          TextFormField(
            key: const ValueKey('provision-name'),
            controller: name,
            style: const TextStyle(
              height: 10 / 7,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
            decoration: _input(_Symbols.badge, 'e.g. Aditya Nugraha'),
            validator: _required,
          ),
        ),
        _field(
          'Canonical Username',
          TextFormField(
            key: const ValueKey('provision-username'),
            controller: username,
            style: const TextStyle(height: 10 / 7, fontSize: 14),
            decoration: _input(_Symbols.alternateEmail, 'username'),
            validator: (v) =>
                _required(v) ??
                (RegExp(r'^[a-zA-Z0-9._-]+$').hasMatch(v!.trim())
                    ? null
                    : 'Use letters, numbers, dots, dashes or underscores'),
          ),
        ),
      ]),
      const SizedBox(height: 16),
      _columns([
        _field(
          'Primary Work Email',
          TextFormField(
            key: const ValueKey('provision-email'),
            controller: email,
            keyboardType: TextInputType.emailAddress,
            style: const TextStyle(
              height: 10 / 7,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
            decoration: _input(_Symbols.mail, 'aditya.n@folksart.io'),
            validator: (_) => validEmail ? null : 'Enter a valid email',
          ),
          helper: validEmail && email.text.endsWith('@folksart.io')
              ? 'Domain matches registered organization cluster'
              : 'Enter the primary organizational email address.',
          helperIcon: validEmail && email.text.endsWith('@folksart.io')
              ? _Symbols.checkCircle
              : null,
        ),
        _field(
          'Security Phone (E.164)',
          _phoneInput(),
          helper:
              'Used for fallback SMS OTP and critical root-revocation tokens.',
        ),
      ]),
      const SizedBox(height: 24),
      _toggle(
        'KYC Verification State',
        'Enable instant internal pre-approval for certified corporate operators.',
        _Symbols.verified,
        item.kycStatus == 'Verified',
        (v) => item.kycStatus = v ? 'Verified' : 'Not requested',
      ),
    ],
  );

  Widget _phoneInput() => Container(
    decoration: BoxDecoration(
      color: _light.withValues(alpha: .7),
      border: Border.all(color: _line.withValues(alpha: .8)),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 104,
          child: DropdownButtonFormField<String>(
            key: ValueKey(country),
            initialValue: country,
            isExpanded: true,
            decoration: const InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              fillColor: Colors.transparent,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
            icon: _symbol(_Symbols.expandMore, size: 16, color: _slate),
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
            ),
            items: countries.entries
                .map(
                  (e) => DropdownMenuItem(value: e.key, child: Text(e.value)),
                )
                .toList(),
            onChanged: (v) {
              setState(() => country = v!);
              changed();
            },
          ),
        ),
        Expanded(
          child: TextFormField(
            key: const ValueKey('provision-phone'),
            controller: phone,
            keyboardType: TextInputType.phone,
            style: const TextStyle(height: 10 / 7, fontSize: 14),
            decoration: const InputDecoration(
              hintText: '812-3456-7890',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              fillColor: Colors.transparent,
            ),
            validator: (_) =>
                validPhone ? null : 'Enter a valid E.164 phone number',
          ),
        ),
      ],
    ),
  );

  Widget _classificationCard(
    String value,
    String title,
    String description,
    IconData icon,
    List<String> chips,
  ) => _choiceCard(
    key: ValueKey('classification-$value'),
    selected: item.persona == value,
    onTap: () => persona(value),
    padding: 16,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _radio(item.persona == value),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      height: 10 / 7,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  _symbol(
                    icon,
                    size: 15,
                    color: value == 'INTERNAL'
                        ? _blue
                        : const Color(0xFFF59E0B),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 12,
                  color: _slate,
                  height: 4 / 3,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 5,
                children: [
                  for (int i = 0; i < chips.length; i++)
                    _tag(
                      chips[i],
                      fontSize: 10,
                      color: i == 0
                          ? (value == 'INTERNAL'
                                ? const Color(0xFF1E40AF)
                                : const Color(0xFF92400E))
                          : const Color(0xFF334155),
                      background: i == 0
                          ? (value == 'INTERNAL'
                                ? const Color(0xFFDBEAFE)
                                : const Color(0xFFFEF3C7))
                          : _line,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _avatarEditor() => _mutedBox(
    child: LayoutBuilder(
      builder: (context, box) {
        final picture = SizedBox(
          width: 70,
          height: 70,
          child: Stack(
            children: [
              _avatar(64),
              Positioned(
                right: 0,
                bottom: 0,
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: IconButton(
                    tooltip: 'Regenerate Seed Avatar',
                    onPressed: () => setState(() {
                      item.avatarSeed++;
                      item.avatarBytes = null;
                      dirty = true;
                    }),
                    padding: EdgeInsets.zero,
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: _slate,
                      shape: const CircleBorder(),
                    ),
                    icon: _symbol(_Symbols.refresh, size: 14),
                  ),
                ),
              ),
            ],
          ),
        );
        final info = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  'Deterministic Seed Avatar',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                Text(
                  'UUID based hash (identicon system)',
                  style: TextStyle(height: 1.5, fontSize: 11, color: _muted),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Visual seed hashes dynamically onto enterprise authorization audit screens.',
              style: TextStyle(fontSize: 11, color: _slate, height: 1.5),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _textLink('Upload Corporate Headshot', upload),
                const Text('•', style: TextStyle(color: Color(0xFFCBD5E1))),
                _textLink(
                  'Clear Image',
                  () => setState(() {
                    item.avatarBytes = null;
                    dirty = true;
                  }),
                  color: _slate,
                  underline: false,
                ),
              ],
            ),
          ],
        );
        return box.maxWidth >= 450
            ? Row(
                children: [
                  picture,
                  const SizedBox(width: 20),
                  Expanded(child: info),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [picture, const SizedBox(height: 16), info],
              );
      },
    ),
  );

  Widget _mapping() => _StepCard(
    number: 2,
    title: 'Tenant & Role Mapping',
    subtitle:
        'Bind identity into multi-tenant cluster boundaries and privilege matrix.',
    children: [
      _columns([
        _field(
          'Tenant Organization',
          _select(
            item.tenant,
            {
              for (final e in tenants.entries)
                if (item.persona == 'INTERNAL' || e.key != 'Folksart Global')
                  e.key: e.value,
            },
            (v) => item.tenant = v,
            _Symbols.corporateFare,
          ),
          helper:
              'Tenant ID determines PostgreSQL row-level isolation & KMS keys.',
        ),
        _field(
          'Primary Client Application (App ID)',
          _select(
            item.primaryApp,
            apps,
            (v) => item.primaryApp = v,
            _Symbols.apps,
          ),
          helper:
              'Issues scoped client credential tokens during session exchange.',
        ),
      ]),
      const SizedBox(height: 24),
      _label('Assigned Role & Permission Tier', upper: true),
      const SizedBox(height: 12),
      _columns(
        [
          _roleCard(
            'System Administrator',
            'Super Administrator',
            'Root IAM controls, audit bypass, and security cluster management.',
            'Tier 0 (Root)',
            _Symbols.adminPanel,
            const Color(0xFF9333EA),
            disabled: item.persona == 'EXTERNAL',
          ),
          _roleCard(
            'Merchant Admin',
            'Organization Admin',
            'Full management of organization users, roles, settlement & API keys.',
            'Tier 1 (Scoped)',
            _Symbols.manageAccounts,
            _blue,
          ),
          _roleCard(
            'Financial Analyst',
            'Financial Analyst',
            'Read-only transaction ledgers, CSV export, reconciliation telemetry.',
            'Tier 2 (Read Only)',
            _Symbols.analytics,
            const Color(0xFF475569),
          ),
        ],
        breakpoint: 650,
        stretch: true,
        gap: 12,
      ),
      const SizedBox(height: 24),
      _mutedBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 16,
                runSpacing: 8,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _symbol(_Symbols.tune, size: 16, color: _blue),
                      const SizedBox(width: 6),
                      const Flexible(
                        child: Text(
                          'Effective RBAC Permission Scopes Preview',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    item.role == 'Merchant Admin'
                        ? '14 Granted Scopes'
                        : item.role == 'System Administrator'
                        ? '42 Granted Scopes'
                        : '5 Granted Scopes',
                    style: const TextStyle(
                      height: 1.5,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _slate,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final scope in _scopePreview)
                  _tag(
                    scope,
                    fontSize: 11,
                    vertical: 4,
                    background: scope.startsWith('+')
                        ? const Color(0xFFDBEAFE)
                        : Colors.white,
                    color: scope.startsWith('+')
                        ? const Color(0xFF1E40AF)
                        : const Color(0xFF334155),
                  ),
              ],
            ),
          ],
        ),
      ),
    ],
  );

  List<String> get _scopePreview => switch (item.role) {
    'System Administrator' => [
      'iam:users.read',
      'iam:users.write',
      'iam:roles.manage',
      'tenants:all.manage',
      'security:cluster.manage',
      '+37 more',
    ],
    'Financial Analyst' => [
      'billing:invoices.view',
      'billing:reports.read',
      'transactions:read',
      'exports:csv',
      'reconciliation:read',
    ],
    _ => [
      'iam:users.read',
      'iam:users.write',
      'tenants:merchant.manage',
      'billing:invoices.view',
      'webhooks:dispatch',
      '+9 more',
    ],
  };

  Widget _roleCard(
    String role,
    String title,
    String description,
    String tag,
    IconData icon,
    Color color, {
    bool disabled = false,
  }) => Opacity(
    opacity: disabled ? .45 : 1,
    child: _choiceCard(
      selected: item.role == role,
      outlined: true,
      onTap: disabled
          ? null
          : () => setState(() {
              item.role = role;
              dirty = true;
            }),
      padding: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _symbol(icon, size: 22, color: color),
              _radio(item.role == role),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 3),
          Text(
            description,
            style: const TextStyle(fontSize: 11, color: _slate, height: 1.35),
          ),
          const SizedBox(height: 12),
          _tag(
            tag,
            fontSize: 10,
            color: color,
            background: color.withValues(alpha: .12),
          ),
        ],
      ),
    ),
  );

  Widget _security() => _StepCard(
    number: 3,
    title: 'Security & Session Rules',
    subtitle:
        'Enforce hardware MFA tokens, concurrent device boundaries, and password resets.',
    children: [
      _label('Initial Password Delivery Mode', upper: true),
      const SizedBox(height: 10),
      _columns(
        [
          _credentialCard(
            'auto_temp',
            'Generate 32-char Temporary Token',
            'Auto-dispatches encrypted activation link to registered email and SMS.',
          ),
          _credentialCard(
            'manual',
            'Manual Master Override',
            'Admin specifies initial passphrase manually (Requires air-gapped terminal).',
          ),
        ],
        breakpoint: 500,
        stretch: true,
        gap: 12,
      ),
      if (item.credentialMode == 'manual') ...[
        const SizedBox(height: 16),
        _field(
          'Initial Passphrase',
          TextFormField(
            controller: password,
            obscureText: !showPassword,
            style: const TextStyle(height: 10 / 7, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Session-only; never saved in drafts',
              suffixIcon: IconButton(
                onPressed: () => setState(() => showPassword = !showPassword),
                icon: Icon(
                  showPassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 18,
                ),
              ),
            ),
            validator: (v) => (v?.length ?? 0) >= 8
                ? null
                : 'Use at least 8 characters for this demo',
          ),
        ),
      ],
      const SizedBox(height: 24),
      _columns([
        _toggle(
          'Force Password Change',
          'Requires immediate secret regeneration on first authorized TLS session.',
          _Symbols.keyVertical,
          item.forcePasswordChange,
          (v) => item.forcePasswordChange = v,
          compact: true,
        ),
        _toggle(
          'Mandatory Multi-Factor (MFA)',
          'Requires WebAuthn FIDO2 / TOTP Authenticator app enrollment before API access.',
          _Symbols.phoneLock,
          item.mfa,
          (v) => item.mfa = v,
          compact: true,
          iconColor: _green,
        ),
      ]),
      const SizedBox(height: 24),
      _mutedBox(
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _symbol(_Symbols.devices, size: 17, color: _blue),
                          const SizedBox(width: 6),
                          const Expanded(
                            child: Text(
                              'Concurrent Active Devices Quota',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Exceeding quota revokes the oldest opaque refresh token session.',
                        style: TextStyle(
                          fontSize: 11,
                          color: _slate,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _tag(
                  '${item.quota} Device${item.quota == 1 ? '' : 's'}${item.quota == 5 ? ' (Max)' : ''}',
                  color: const Color(0xFF1D4ED8),
                  background: const Color(0xFFDBEAFE),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text(
                  '1',
                  style: TextStyle(
                    fontSize: 12,
                    color: _muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 8,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 7,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 12,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      inactiveTrackColor: _line,
                    ),
                    child: Slider(
                      value: item.quota.toDouble(),
                      min: 1,
                      max: 5,
                      onChanged: (v) => setState(() {
                        item.quota = v.round();
                        dirty = true;
                      }),
                    ),
                  ),
                ),
                const Text(
                  '5',
                  style: TextStyle(
                    fontSize: 12,
                    color: _muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );

  Widget _credentialCard(String value, String title, String description) =>
      _choiceCard(
        selected: item.credentialMode == value,
        onTap: () => setState(() {
          item.credentialMode = value;
          dirty = true;
        }),
        padding: 14,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _radio(item.credentialMode == value),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    description,
                    style: const TextStyle(
                      fontSize: 11,
                      color: _slate,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _manifest() => _Panel(
    padding: const EdgeInsets.all(24),
    accent: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'LIVE IDENTITY MANIFEST',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _muted,
                  letterSpacing: .6,
                ),
              ),
              _tag(
                'Pre-Dispatch Stage',
                fontSize: 11,
                color: const Color(0xFFB45309),
                background: const Color(0xFFFFFBEB),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            _avatar(56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name.trim().isEmpty
                        ? 'Unnamed Identity'
                        : item.name.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      height: 10 / 7,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.email.trim().isEmpty
                        ? 'no-email-specified'
                        : item.email.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: _slate),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.uid,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      height: 1.5,
                      fontSize: 10,
                      color: _muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _columns(
          [
            _attribute(
              'Classification',
              item.persona == 'INTERNAL'
                  ? 'INTERNAL_STAFF'
                  : 'EXTERNAL_PARTNER',
            ),
            _attribute('Access Tier', tier, color: _blue),
          ],
          breakpoint: 0,
          gap: 8,
        ),
        const SizedBox(height: 8),
        _attribute('Partition Tenant', tenants[item.tenant] ?? item.tenant),
        const SizedBox(height: 20),
        _mutedBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _symbol(_Symbols.shield, size: 15, color: _green),
                        const SizedBox(width: 6),
                        const Text(
                          'Posture Score',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '$score / 100 (${score >= 90 ? 'Hardened' : 'Review Needed'})',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: score >= 90
                            ? const Color(0xFF047857)
                            : const Color(0xFFB45309),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(100),
                child: LinearProgressIndicator(
                  value: score / 100,
                  minHeight: 8,
                  color: const Color(0xFF10B981),
                  backgroundColor: _line,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'FIDO2 MFA + Temporary token entropy qualifies for ISO-27001 tier.',
                style: TextStyle(fontSize: 10, color: _muted, height: 1.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'PRE-FLIGHT CHECKS',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: _slate,
            letterSpacing: .6,
          ),
        ),
        const SizedBox(height: 10),
        _check(
          'Unique Multi-Identifier verified in partition',
          identifiersReady,
        ),
        const SizedBox(height: 8),
        _check(
          'Tenant row-level isolation binding verified',
          item.tenant.isNotEmpty,
        ),
        const SizedBox(height: 8),
        _check(
          'Opaque token session limits initialized (${item.quota} dev)',
          true,
        ),
        const SizedBox(height: 8),
        _check('Zero-Trust MFA challenge will be required', item.mfa),
        const SizedBox(height: 20),
        _mutedBox(
          color: _blue50.withValues(alpha: .6),
          padding: 14,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _symbol(_Symbols.verifiedUser, size: 20, color: _blue),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Provisioning is signed with your sysadmin HSM token and recorded to the immutable ledger.',
                  style: TextStyle(
                    fontSize: 11,
                    color: Color(0xFF475569),
                    height: 1.6,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        ElevatedButton.icon(
          onPressed: save,
          icon: _symbol(_Symbols.key, size: 18, color: Colors.white),
          label: const Text(
            'Provision & Dispatch Credentials',
            textAlign: TextAlign.center,
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: _blue,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 46),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            textStyle: const TextStyle(
              height: 10 / 7,
              fontFamily: 'PlusJakartaSans',
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextButton(
                onPressed: saveDraft,
                style: _secondaryStyle(background: const Color(0xFFF1F5F9)),
                child: const Text('Save Draft'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextButton(
                onPressed: cancel,
                style: _secondaryStyle(),
                child: const Text('Cancel'),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _faq() => _Panel(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _symbol(_Symbols.help, size: 18, color: _blue),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'IAM Provisioning FAQ',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        InkWell(
          onTap: () => showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Directory Integrations'),
              content: const Text(
                'SAML/SCIM/LDAP integrations are not connected in this local demo.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
          child: const Text.rich(
            TextSpan(
              text:
                  'Need to link SAML/SCIM directory sync? Configure active LDAP connectors inside ',
              children: [
                TextSpan(
                  text: 'Security Settings > Integrations',
                  style: TextStyle(color: _blue, fontWeight: FontWeight.w600),
                ),
                TextSpan(text: '.'),
              ],
            ),
            style: TextStyle(fontSize: 11, color: _slate, height: 1.625),
          ),
        ),
      ],
    ),
  );

  Widget _attribute(
    String title,
    String value, {
    Color color = const Color(0xFF1E293B),
  }) => _mutedBox(
    padding: 10,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.toUpperCase(),
          style: const TextStyle(
            height: 1.5,
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: _muted,
            letterSpacing: .5,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: color,
            height: 1.35,
          ),
        ),
      ],
    ),
  );
  Widget _check(String text, bool ready) => Row(
    children: [
      _symbol(
        ready ? _Symbols.checkCircle : _Symbols.help,
        size: 18,
        color: ready ? _green : _muted,
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 12,
            color: Color(0xFF334155),
            height: 1.5,
          ),
        ),
      ),
    ],
  );
  Widget _avatar(double size) => Container(
    width: size,
    height: size,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      gradient: LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: item.avatarSeed.isEven
            ? [_blue, const Color(0xFF4F46E5)]
            : [const Color(0xFF0284C7), const Color(0xFF7C3AED)],
      ),
    ),
    child: item.avatarBytes != null
        ? Image.memory(
            item.avatarBytes!,
            fit: BoxFit.cover,
            errorBuilder: (_, error, stack) => Center(
              child: Text(
                item.initials,
                style: TextStyle(
                  fontSize: size * .32,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          )
        : Center(
            child: Text(
              item.initials.isEmpty ? 'ID' : item.initials,
              style: TextStyle(
                fontSize: size * .32,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
  );

  Widget _toggle(
    String title,
    String description,
    IconData icon,
    bool value,
    ValueChanged<bool> change, {
    bool compact = false,
    Color iconColor = _blue,
  }) => _mutedBox(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!compact) ...[
          _symbol(icon, size: 22, color: iconColor),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (compact) ...[
                    _symbol(icon, size: 18, color: iconColor),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 11,
                  color: _slate,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Semantics(
          label: title,
          toggled: value,
          button: true,
          child: InkWell(
            onTap: () => setState(() {
              change(!value);
              dirty = true;
            }),
            borderRadius: BorderRadius.circular(100),
            child: AnimatedContainer(
              duration: AppMotion.duration(context, AppMotion.micro),
              width: 44,
              height: 24,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: value ? _blue : _line,
                borderRadius: BorderRadius.circular(100),
              ),
              child: Align(
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _field(
    String label,
    Widget input, {
    String? helper,
    IconData? helperIcon,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _label(label, required: true),
      const SizedBox(height: 6),
      input,
      if (helper != null) ...[
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (helperIcon != null) ...[
              _symbol(helperIcon, size: 13, color: _green),
              const SizedBox(width: 4),
            ],
            Expanded(
              child: Text(
                helper,
                style: const TextStyle(
                  fontSize: 11,
                  color: _muted,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ],
    ],
  );
  Widget _label(String label, {bool required = false, bool upper = false}) =>
      Text.rich(
        TextSpan(
          text: upper ? label.toUpperCase() : label,
          children: [
            if (required)
              const TextSpan(
                text: ' *',
                style: TextStyle(color: Color(0xFFF43F5E)),
              ),
          ],
        ),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF475569),
          letterSpacing: upper ? .6 : 0,
        ),
      );
  InputDecoration _input(IconData icon, String hint) => InputDecoration(
    hintText: hint,
    prefixIcon: _symbol(icon, size: 18, color: _muted),
    prefixIconConstraints: const BoxConstraints(minWidth: 40),
  );
  Widget _select(
    String value,
    Map<String, String> values,
    ValueChanged<String> change,
    IconData icon,
  ) => DropdownButtonFormField<String>(
    key: ValueKey('$value:${values.keys.join()}'),
    initialValue: value,
    isExpanded: true,
    style: const TextStyle(
      height: 10 / 7,
      fontFamily: 'PlusJakartaSans',
      fontSize: 14,
      fontWeight: FontWeight.w500,
      color: _ink,
    ),
    decoration: _input(icon, ''),
    icon: _symbol(_Symbols.expandMore, size: 16, color: _slate),
    selectedItemBuilder: (context) => values.values
        .map(
          (e) => Align(
            alignment: Alignment.centerLeft,
            child: Text(e, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        )
        .toList(),
    items: values.entries
        .map(
          (e) => DropdownMenuItem(
            value: e.key,
            child: Text(e.value, style: const TextStyle(fontSize: 13)),
          ),
        )
        .toList(),
    onChanged: (v) => setState(() {
      change(v!);
      dirty = true;
    }),
  );
  Widget _crumb(String label, {VoidCallback? onTap}) => InkWell(
    onTap: onTap,
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: _slate,
      ),
    ),
  );
  Widget _topButton(String text, IconData icon, VoidCallback onTap) =>
      TextButton.icon(
        onPressed: onTap,
        icon: _symbol(icon, size: 16, color: const Color(0xFF475569)),
        label: Text(text),
        style: TextButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF475569),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          minimumSize: const Size(0, 36),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
  ButtonStyle _secondaryStyle({Color? background}) => TextButton.styleFrom(
    backgroundColor: background,
    foregroundColor: background == null ? _slate : const Color(0xFF334155),
    minimumSize: const Size(0, 40),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    textStyle: const TextStyle(
      fontFamily: 'PlusJakartaSans',
      fontSize: 12,
      fontWeight: FontWeight.w600,
    ),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  );
  Widget _textLink(
    String text,
    VoidCallback onTap, {
    Color color = _blue,
    bool underline = true,
    double fontSize = 12,
  }) => InkWell(
    onTap: onTap,
    child: Text(
      text,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w600,
        color: color,
        decoration: underline ? TextDecoration.underline : null,
        decorationColor: color,
      ),
    ),
  );
  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required' : null;
  Future<void> drafts() async {
    final resumed = await showGovernanceDrawer<IdentityRecord>(
      context,
      StatefulBuilder(
        builder: (context, update) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Saved Provisioning Drafts',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close drafts',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'Drafts are available for this demo session. No passwords are stored.',
                style: TextStyle(fontSize: 12, color: AppColors.secondary),
              ),
            ),
            const SizedBox(height: 20),
            const Divider(height: 1),
            Expanded(
              child: workspace.drafts.isEmpty
                  ? const Center(child: Text('No saved drafts yet'))
                  : ListView.separated(
                      padding: const EdgeInsets.all(24),
                      itemCount: workspace.drafts.length,
                      separatorBuilder: (_, i) => const SizedBox(height: 16),
                      itemBuilder: (context, i) {
                        final draft = workspace.drafts[i];
                        return GovernanceCard(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                draft.name.isEmpty
                                    ? 'Unnamed identity'
                                    : draft.name,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                draft.email,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.secondary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              StatusBadge(draft.persona),
                              const SizedBox(height: 20),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  ElevatedButton(
                                    onPressed: () =>
                                        Navigator.pop(context, draft.copy()),
                                    child: const Text('Resume Draft'),
                                  ),
                                  IconButton(
                                    tooltip: 'Delete draft',
                                    onPressed: () => update(
                                      () => workspace.discardDraft(draft.id),
                                    ),
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: AppColors.error,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(
                          text: jsonEncode(
                            workspace.drafts
                                .map(
                                  (e) => {
                                    'id': e.id,
                                    'name': e.name,
                                    'email': e.email,
                                    'role': e.role,
                                    'tenant': e.tenant,
                                  },
                                )
                                .toList(),
                          ),
                        ),
                      );
                      if (context.mounted) {
                        showFeedback(context, 'Draft JSON copied.');
                      }
                    },
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text('Copy JSON'),
                  ),
                  TextButton(
                    onPressed: workspace.drafts.isEmpty
                        ? null
                        : () => update(workspace.discardAllDrafts),
                    child: const Text(
                      'Discard All',
                      style: TextStyle(color: AppColors.error),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (resumed != null && mounted) {
      setState(() {
        item = resumed;
        hydrate();
        dirty = false;
      });
    }
  }
}

Widget _symbol(IconData icon, {double size = 20, Color color = _ink}) => Icon(
  icon,
  size: size,
  color: color,
  weight: 400,
  fill: 0,
  grade: 0,
  opticalSize: 20,
);
Widget _tag(
  String label, {
  Color color = const Color(0xFF334155),
  Color background = Colors.white,
  double fontSize = 12,
  double vertical = 2,
  bool dot = false,
}) => Container(
  padding: EdgeInsets.symmetric(horizontal: dot ? 10 : 8, vertical: vertical),
  decoration: BoxDecoration(
    color: background,
    borderRadius: BorderRadius.circular(dot ? 100 : 4),
  ),
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (dot) ...[
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
      ],
      Flexible(
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: fontSize,
            height: fontSize == 12 ? 4 / 3 : 1.5,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ),
    ],
  ),
);
Widget _mutedBox({
  required Widget child,
  Color color = _light,
  double padding = 16,
}) => Container(
  width: double.infinity,
  padding: EdgeInsets.all(padding),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(12),
  ),
  child: child,
);
Widget _columns(
  List<Widget> children, {
  double breakpoint = 600,
  double gap = 16,
  bool stretch = false,
}) => LayoutBuilder(
  builder: (context, box) {
    if (box.maxWidth >= breakpoint) {
      final row = Row(
        crossAxisAlignment: stretch
            ? CrossAxisAlignment.stretch
            : CrossAxisAlignment.start,
        children: [
          for (int i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(width: gap),
            Expanded(child: children[i]),
          ],
        ],
      );
      return stretch ? IntrinsicHeight(child: row) : row;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(height: gap),
          children[i],
        ],
      ],
    );
  },
);
Widget _radio(bool selected) => Padding(
  padding: const EdgeInsets.only(top: 3),
  child: Container(
    width: 16,
    height: 16,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: selected ? _blue : Colors.white,
      border: Border.all(
        color: selected ? _blue : const Color(0xFF6B7280),
        width: 1.5,
      ),
    ),
    child: selected
        ? Center(
            child: Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          )
        : null,
  ),
);
Widget _choiceCard({
  Key? key,
  required bool selected,
  required VoidCallback? onTap,
  required Widget child,
  bool outlined = false,
  double padding = 16,
}) => Semantics(
  checked: selected,
  button: true,
  child: Material(
    key: key,
    color: selected ? _blue50.withValues(alpha: .6) : _light,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: EdgeInsets.all(padding),
        foregroundDecoration: selected && outlined
            ? BoxDecoration(
                border: Border.all(color: _blue, width: 2),
                borderRadius: BorderRadius.circular(12),
              )
            : null,
        child: child,
      ),
    ),
  ),
);

class _Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final bool accent;
  const _Panel({
    required this.child,
    this.padding = const EdgeInsets.all(28),
    this.accent = false,
  });
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: .04),
          blurRadius: 3,
          offset: const Offset(0, 1),
        ),
      ],
    ),
    child: Stack(
      children: [
        Padding(padding: padding, child: child),
        if (accent)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              height: 6,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [_blue, Color(0xFF4F46E5), Color(0xFF38BDF8)],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _StepCard extends StatelessWidget {
  final int number;
  final String title, subtitle;
  final List<Widget> children;
  const _StepCard({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.children,
  });
  @override
  Widget build(BuildContext context) => _Panel(
    padding: EdgeInsets.all(MediaQuery.sizeOf(context).width >= 640 ? 28 : 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _blue,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: _blue.withValues(alpha: .15),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Text(
                '$number',
                style: const TextStyle(
                  height: 10 / 7,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: _muted,
                      height: 4 / 3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _tag(
              'STEP $number OF 3',
              fontSize: 11,
              vertical: 4,
              color: const Color(0xFF1D4ED8),
              background: _blue50,
            ),
          ],
        ),
        const SizedBox(height: 24),
        ...children,
      ],
    ),
  );
}

class _Symbols {
  static const adminPanel = IconData(
    0xef3d,
    fontFamily: 'MaterialSymbolsOutlined',
  );
  static const verifiedUser = IconData(
    0xf013,
    fontFamily: 'MaterialSymbolsOutlined',
  );
  static const storefront = IconData(
    0xea12,
    fontFamily: 'MaterialSymbolsOutlined',
  );
  static const refresh = IconData(
    0xe5d5,
    fontFamily: 'MaterialSymbolsOutlined',
  );
  static const badge = IconData(0xea67, fontFamily: 'MaterialSymbolsOutlined');
  static const alternateEmail = IconData(
    0xe0e6,
    fontFamily: 'MaterialSymbolsOutlined',
  );
  static const mail = IconData(0xe159, fontFamily: 'MaterialSymbolsOutlined');
  static const verified = IconData(
    0xef76,
    fontFamily: 'MaterialSymbolsOutlined',
  );
  static const corporateFare = IconData(
    0xf1d0,
    fontFamily: 'MaterialSymbolsOutlined',
  );
  static const apps = IconData(0xe5c3, fontFamily: 'MaterialSymbolsOutlined');
  static const manageAccounts = IconData(
    0xf02e,
    fontFamily: 'MaterialSymbolsOutlined',
  );
  static const analytics = IconData(
    0xef3e,
    fontFamily: 'MaterialSymbolsOutlined',
  );
  static const tune = IconData(0xe429, fontFamily: 'MaterialSymbolsOutlined');
  static const keyVertical = IconData(
    0xf51a,
    fontFamily: 'MaterialSymbolsOutlined',
  );
  static const phoneLock = IconData(
    0xf2be,
    fontFamily: 'MaterialSymbolsOutlined',
  );
  static const devices = IconData(
    0xe326,
    fontFamily: 'MaterialSymbolsOutlined',
  );
  static const shield = IconData(0xe9e0, fontFamily: 'MaterialSymbolsOutlined');
  static const checkCircle = IconData(
    0xf0be,
    fontFamily: 'MaterialSymbolsOutlined',
  );
  static const help = IconData(0xe8fd, fontFamily: 'MaterialSymbolsOutlined');
  static const key = IconData(0xe73c, fontFamily: 'MaterialSymbolsOutlined');
  static const download = IconData(
    0xf090,
    fontFamily: 'MaterialSymbolsOutlined',
  );
  static const history = IconData(
    0xe8b3,
    fontFamily: 'MaterialSymbolsOutlined',
  );
  static const chevronRight = IconData(
    0xe5cc,
    fontFamily: 'MaterialSymbolsOutlined',
  );
  static const expandMore = IconData(
    0xe5cf,
    fontFamily: 'MaterialSymbolsOutlined',
  );
}

List<List<String>> _parseCsv(String input) {
  final rows = <List<String>>[], row = <String>[];
  var value = '', quoted = false;
  for (int i = 0; i < input.length; i++) {
    final char = input[i];
    if (char == '"') {
      if (quoted && i + 1 < input.length && input[i + 1] == '"') {
        value += '"';
        i++;
      } else {
        quoted = !quoted;
      }
    } else if (char == ',' && !quoted) {
      row.add(value);
      value = '';
    } else if (char == '\n' && !quoted) {
      row.add(value.replaceAll(RegExp(r'\r$'), ''));
      if (row.any((e) => e.trim().isNotEmpty)) rows.add(List.of(row));
      row.clear();
      value = '';
    } else {
      value += char;
    }
  }
  if (quoted) throw const FormatException('Unclosed quoted CSV field.');
  row.add(value.replaceAll(RegExp(r'\r$'), ''));
  if (row.any((e) => e.trim().isNotEmpty)) rows.add(row);
  return rows;
}
