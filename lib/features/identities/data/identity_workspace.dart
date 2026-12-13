import 'package:flutter/foundation.dart';

class IdentityRecord {
  final String id;
  String name, email, username, role, status, persona, tenant, department;
  int devices, quota;
  bool mfa;
  String phone, uid, createdDate, lastActive, mfaProvider, passwordAge;
  bool portrait;
  Set<String> appScopes;
  String avatarAsset, lastSignIn, lastIp, lastRegion, activityNote, kycStatus;
  int desktopDevices;
  String primaryApp, credentialMode;
  bool forcePasswordChange;
  int avatarSeed;
  Uint8List? avatarBytes;
  IdentityRecord({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.username = '',
    this.status = 'Active',
    this.persona = 'INTERNAL',
    this.tenant = 'Folksart Global',
    this.department = 'Engineering',
    this.devices = 2,
    this.quota = 5,
    this.mfa = true,
    this.phone = '',
    this.uid = '',
    this.createdDate = 'Not available',
    this.lastActive = 'Not available',
    this.mfaProvider = 'Not enrolled',
    this.passwordAge = 'Not available',
    this.portrait = false,
    Set<String>? appScopes,
    this.avatarAsset = '',
    this.lastSignIn = 'Not available',
    this.lastIp = '',
    this.lastRegion = '',
    this.activityNote = '',
    this.kycStatus = 'Not requested',
    this.desktopDevices = 2,
    this.primaryApp = 'global_iam',
    this.credentialMode = 'auto_temp',
    this.forcePasswordChange = true,
    this.avatarSeed = 0,
    this.avatarBytes,
  }) : appScopes = {...?appScopes};
  String get initials => name
      .trim()
      .split(RegExp(r'\s+'))
      .where((s) => s.isNotEmpty)
      .take(2)
      .map((s) => s[0])
      .join()
      .toUpperCase();
  IdentityRecord copy() => IdentityRecord(
    id: id,
    name: name,
    email: email,
    username: username,
    role: role,
    status: status,
    persona: persona,
    tenant: tenant,
    department: department,
    devices: devices,
    quota: quota,
    mfa: mfa,
    phone: phone,
    uid: uid,
    createdDate: createdDate,
    lastActive: lastActive,
    mfaProvider: mfaProvider,
    passwordAge: passwordAge,
    portrait: portrait,
    appScopes: appScopes,
    avatarAsset: avatarAsset,
    lastSignIn: lastSignIn,
    lastIp: lastIp,
    lastRegion: lastRegion,
    activityNote: activityNote,
    kycStatus: kycStatus,
    desktopDevices: desktopDevices,
    primaryApp: primaryApp,
    credentialMode: credentialMode,
    forcePasswordChange: forcePasswordChange,
    avatarSeed: avatarSeed,
    avatarBytes: avatarBytes == null ? null : Uint8List.fromList(avatarBytes!),
  );
}

class IdentityEvent {
  final String identityId, title, detail, status;
  final DateTime time;
  IdentityEvent(this.identityId, this.title, this.detail, this.status)
    : time = DateTime.now();
  Map<String, Object> toJson() => {
    'identity_id': identityId,
    'event': title,
    'description': detail,
    'status': status,
    'timestamp': time.toUtc().toIso8601String(),
    'environment': 'local-demo',
  };
}

/// In-memory UI demonstration data. No credentials, remote requests or storage.
class IdentityWorkspace extends ChangeNotifier {
  static final instance = IdentityWorkspace();
  final identities = <IdentityRecord>[
    IdentityRecord(
      id: 'sarah',
      name: 'Sarah Jenkins',
      email: 's.jenkins@folksart.io',
      username: 'sjenkins.admin',
      role: 'System Administrator',
      devices: 3,
      phone: '+628110000001',
      uid: 'USR-892401',
      department: 'Engineering — Cloud & Infrastructure Security',
      createdDate: '2023-04-12 09:14 UTC',
      lastActive: '12 mins ago (Jakarta, ID)',
      mfaProvider: 'FIDO2 WebAuthn',
      passwordAge: '41 days',
      portrait: true,
      appScopes: {'global', 'arthapay-app'},
      avatarAsset: 'assets/images/sarah-jenkins.jpg',
      lastSignIn: 'Today, 09:41 AM',
      lastIp: '192.168.1.42',
      lastRegion: 'US-East',
      kycStatus: 'Verified',
    ),
    IdentityRecord(
      id: 'marcus',
      name: 'Marcus Rodriguez',
      email: 'm.rodriguez@folksart.io',
      username: 'mrodriguez',
      role: 'Financial Analyst',
      department: 'Finance',
      devices: 3,
      lastSignIn: 'Yesterday, 04:20 PM',
      lastIp: '104.28.19.11',
      lastRegion: 'US-West',
      kycStatus: 'Pending',
    ),
    IdentityRecord(
      id: 'david',
      name: 'David Chen',
      email: 'd.chen@folksart.io',
      role: 'Contractor',
      status: 'Deactivated',
      devices: 0,
      portrait: true,
      avatarAsset: 'assets/images/david-chen.png',
      lastSignIn: 'Oct 12, 2023',
      activityNote: 'Offboarded by Admin',
    ),
    IdentityRecord(
      id: 'elena',
      name: 'Elena Lutece',
      email: 'e.lutece@external.org',
      role: 'Guest User',
      status: 'Banned',
      persona: 'EXTERNAL',
      tenant: 'Partner Organization',
      devices: 0,
      lastSignIn: 'Sep 01, 2023',
      activityNote: 'Security policy #402',
    ),
  ];
  final drafts = <IdentityRecord>[];
  final events = <IdentityEvent>[
    IdentityEvent(
      'sarah',
      'Sign-in completed',
      'Demo sign-in with a registered device.',
      'Success',
    ),
    IdentityEvent(
      'sarah',
      'Role assigned',
      'System Administrator permissions assigned.',
      'Elevated',
    ),
    IdentityEvent(
      'marcus',
      'Identity verified',
      'Profile information was reviewed.',
      'Success',
    ),
  ];
  IdentityRecord? find(String id) =>
      identities.where((e) => e.id == id).firstOrNull;
  void record(
    IdentityRecord item,
    String title,
    String detail, [
    String status = 'Success',
  ]) {
    events.insert(0, IdentityEvent(item.id, title, detail, status));
    notifyListeners();
  }

  void save(IdentityRecord item) {
    item.devices = item.status == 'Active'
        ? item.devices.clamp(0, item.quota)
        : 0;
    final index = identities.indexWhere((e) => e.id == item.id);
    if (index == -1) {
      identities.add(item);
    } else {
      identities[index] = item;
    }
    drafts.removeWhere((e) => e.id == item.id);
    record(
      item,
      index == -1 ? 'Identity provisioned' : 'Profile updated',
      'Changes applied to the local demo workspace.',
    );
  }

  void saveDraft(IdentityRecord item) {
    drafts.removeWhere((e) => e.id == item.id);
    drafts.insert(0, item.copy());
    notifyListeners();
  }

  void discardDraft(String id) {
    drafts.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  void discardAllDrafts() {
    drafts.clear();
    notifyListeners();
  }

  void revoke(IdentityRecord item, {bool all = true}) {
    item.devices = all ? 0 : (item.devices - 1).clamp(0, item.quota);
    record(
      item,
      'Session revoked',
      all
          ? 'All demo device sessions ended.'
          : 'One demo device session ended.',
      'Revoked',
    );
  }

  void setStatus(IdentityRecord item, String status) {
    item.status = status;
    if (status != 'Active') item.devices = 0;
    record(
      item,
      'Account status changed',
      'Status changed to $status.',
      status == 'Active' ? 'Success' : 'Warning',
    );
  }
}
