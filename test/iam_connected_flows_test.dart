import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:folksart/core/api/iam_api.dart';
import 'package:folksart/core/platform/camera_capture_types.dart';
import 'package:folksart/core/platform/local_file.dart';
import 'package:folksart/core/widgets/folksart_ui.dart';
import 'package:folksart/features/auth/presentation/register_page.dart';
import 'package:folksart/features/iam/presentation/iam_account.dart';
import 'package:folksart/features/iam/presentation/iam_admin.dart';
import 'package:folksart/features/iam/presentation/iam_kyc.dart';
import 'package:folksart/features/iam/presentation/iam_sign_in.dart';
import 'package:go_router/go_router.dart';

Widget _wrap(Widget child) => MaterialApp(home: child);

Widget _wrapRouter(Widget child) {
  final router = GoRouter(
    initialLocation: '/account',
    routes: [
      GoRoute(path: '/account', builder: (_, _) => child),
      GoRoute(
        path: '/login',
        builder: (_, _) => const Scaffold(body: Text('Signed out to login')),
      ),
    ],
  );
  return MaterialApp.router(routerConfig: router);
}

void main() {
  tearDown(() {
    IamApi.instance.requestOverride = null;
    IamApi.instance.uploadBytesOverride = null;
    IamApi.instance.setActorForTest(null);
  });

  testWidgets(
    'IamKyc renders loading, error/retry, Rejected_Infected, clean download, and permission-gated 2nd checker',
    (tester) async {
      var kycCalls = 0;
      final completer = Completer<Object?>();
      IamApi.instance.setActorForTest({
        'id': 'usr-cust',
        'userType': 'customer',
        'name': 'Alice Customer',
        'scopes': ['ciam:kyc:submit', 'ciam:profile:read'],
      });
      IamApi.instance.requestOverride =
          (method, path, {body, key, shortRevoke = false, query}) async {
            if (method == 'GET' && path == '/users/usr-cust/kyc') {
              kycCalls++;
              if (kycCalls == 1) return completer.future;
              if (kycCalls == 2) {
                throw const IamFailure(
                  503,
                  'SERVICE_UNAVAILABLE',
                  'Temporary KYC outage.',
                  {},
                  null,
                );
              }
              if (kycCalls == 3) {
                return {
                  'verificationId': 'ver-1',
                  'kycStatus': 'Rejected_Infected',
                  'submittedAt': '2026-12-09T10:00:00Z',
                  'rejectionReason':
                      'Malware detected during quarantine scan: Eicar-Signature',
                  'documents': [],
                };
              }
              return {
                'verificationId': 'ver-2',
                'kycStatus': 'Pending',
                'submittedAt': '2026-12-09T10:05:00Z',
                'isHighRisk': true,
                'reviewedBy': 'officer-1',
                'documents': [
                  {
                    'id': 'doc-clean-1',
                    'docType': 'ktp',
                    'fileName': 'ktp.png',
                    'mimeType': 'image/png',
                    'bucketStage': 'clean',
                  },
                ],
              };
            }
            return {};
          };

      await tester.pumpWidget(_wrap(const IamKyc()));
      await tester.pump();
      // Initial call is loading
      expect(find.byType(LinearProgressIndicator), findsOneWidget);

      // Trigger retry on 1st outage
      completer.completeError(
        const IamFailure(
          503,
          'SERVICE_UNAVAILABLE',
          'Initial network error.',
          {},
          null,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Initial network error.'), findsOneWidget);

      await tester.tap(find.text('Refresh status'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Temporary KYC outage.'), findsOneWidget);

      // Retry yields Rejected_Infected
      await tester.tap(find.text('Refresh status'));
      await tester.pumpAndSettle();
      expect(find.text('Status: Rejected_Infected'), findsOneWidget);
      expect(find.textContaining('Eicar-Signature'), findsOneWidget);

      // Retry yields clean document + high-risk flag
      await tester.tap(find.text('Refresh status'));
      await tester.pumpAndSettle();
      expect(find.textContaining('stage: clean'), findsOneWidget);
      expect(find.text('Status: Pending · High Risk'), findsOneWidget);
      expect(find.text('Escalate high-risk'), findsNothing);
      expect(find.text('Record 2nd Checker Decision'), findsNothing);

      // Workforce L1 officer sees Escalate high-risk when not yet high risk; L2 checker sees Record 2nd Checker Decision
      IamApi.instance.setActorForTest({
        'id': 'officer-1',
        'userType': 'workforce',
        'name': 'Officer L1',
        'scopes': [
          'kyc:verification:read',
          'kyc:verification:decide_l1',
          'kyc:document:download',
        ],
      });
      IamApi.instance.requestOverride =
          (method, path, {body, key, shortRevoke = false, query}) async => {
            'verificationId': 'ver-3',
            'kycStatus': 'Pending',
            'submittedAt': '2026-12-09T10:10:00Z',
            'isHighRisk': false,
            'documents': [
              {
                'id': 'doc-clean-1',
                'docType': 'ktp',
                'fileName': 'ktp.png',
                'mimeType': 'image/png',
                'bucketStage': 'clean',
              },
            ],
          };
      await tester.pumpWidget(
        _wrap(const IamKyc(key: ValueKey('l1'), target: 'usr-cust')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Escalate high-risk'), findsOneWidget);
      expect(find.text('Record 2nd Checker Decision'), findsNothing);
      expect(find.text('Download'), findsOneWidget);

      IamApi.instance.setActorForTest({
        'id': 'checker-2',
        'userType': 'workforce',
        'name': 'Checker L2',
        'scopes': [
          'kyc:verification:read',
          'kyc:verification:decide_checker',
          'kyc:document:download',
        ],
      });
      IamApi.instance.requestOverride =
          (method, path, {body, key, shortRevoke = false, query}) async => {
            'verificationId': 'ver-2',
            'kycStatus': 'Pending',
            'submittedAt': '2026-12-09T10:05:00Z',
            'isHighRisk': true,
            'reviewedBy': 'officer-1',
            'documents': [
              {
                'id': 'doc-clean-1',
                'docType': 'ktp',
                'fileName': 'ktp.png',
                'mimeType': 'image/png',
                'bucketStage': 'clean',
              },
            ],
          };
      await tester.pumpWidget(
        _wrap(const IamKyc(key: ValueKey('l2'), target: 'usr-cust')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Record 2nd Checker Decision'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).first,
        'different-user',
      );
      await tester.pumpAndSettle();
      expect(find.text('Record 2nd Checker Decision'), findsNothing);
      expect(find.text('Download'), findsNothing);
    },
  );

  testWidgets(
    'IamKyc supports RC.3 KTP/NIK biodata upsert, 8 docTypes, and Workforce Reviewer Queue',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      Json? savedProfilePayload;
      String? loadedQueueTarget;
      IamApi.instance.setActorForTest({
        'id': 'usr-cust',
        'userType': 'customer',
        'name': 'Budi Santoso',
        'scopes': ['ciam:kyc:submit', 'ciam:profile:read'],
      });
      IamApi.instance.requestOverride =
          (method, path, {body, key, shortRevoke = false, query}) async {
            if (method == 'GET' && path == '/users/usr-cust/kyc') {
              return {
                'verificationId': 'ver-rc3-1',
                'userId': 'usr-cust',
                'kycStatus': 'Pending',
                'hasIdentity': false,
                'documents': [],
              };
            }
            if (method == 'PUT' && path == '/users/usr-cust/kyc/profile') {
              savedProfilePayload = object(body);
              return {
                'verificationId': 'ver-rc3-1',
                'userId': 'usr-cust',
                'kycStatus': 'Pending',
                'hasIdentity': true,
                'identity': {
                  'nik': '3174010101900001',
                  'fullName': 'Budi Santoso',
                  'nationality': 'ID',
                  'npwp': '092542943407000',
                },
                'documents': [],
              };
            }
            return {};
          };

      await tester.pumpWidget(_wrap(const IamKyc(key: ValueKey('cust-rc3'))));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'NIK (16 digits)'),
        '3174010101900001',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name (per KTP)'),
        'Budi Santoso',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'NPWP (15 or 16 digits, optional)'),
        '092542943407000',
      );
      final consentBox = find.byKey(const Key('kyc-consent-checkbox'));
      await tester.ensureVisible(consentBox);
      await tester.tap(consentBox);
      await tester.pumpAndSettle();

      final saveBtn = find.text('Save identity biodata');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(savedProfilePayload?['nik'], '3174010101900001');
      expect(savedProfilePayload?['fullName'], 'Budi Santoso');
      expect(savedProfilePayload?['npwp'], '092542943407000');
      expect(savedProfilePayload?['acceptKycConsent'], isTrue);
      expect(find.text('Verified Identity Biodata'), findsOneWidget);
      expect(find.text('3174010101900001'), findsWidgets);

      final docDropdown = find.text('KTP (National ID)').first;
      await tester.ensureVisible(docDropdown);
      await tester.tap(docDropdown);
      await tester.pumpAndSettle();
      for (final label in [
        'KTP (National ID)',
        'Passport',
        'Selfie',
        'Selfie with KTP',
        'NPWP (Tax ID)',
        'SIM (Driver License)',
        'KK (Family Card)',
        'Other Supporting Document',
      ]) {
        expect(find.text(label), findsWidgets);
      }
      await tester.tap(find.text('NPWP (Tax ID)').last);
      await tester.pumpAndSettle();

      IamApi.instance.setActorForTest({
        'id': 'rev-1',
        'userType': 'workforce',
        'name': 'Reviewer RC3',
        'scopes': ['kyc:verification:read', 'kyc:verification:decide_l1'],
      });
      IamApi.instance.requestOverride =
          (method, path, {body, key, shortRevoke = false, query}) async {
            if (method == 'GET' && path == '/kyc/verifications') {
              return [
                {
                  'verificationId': 'ver-q-1',
                  'userId': 'usr-queued',
                  'kycStatus': 'Pending',
                  'hasIdentity': true,
                  'submittedAt': '2026-12-15 10:00:00',
                },
              ];
            }
            if (method == 'GET' && path == '/users/usr-queued/kyc') {
              loadedQueueTarget = path;
              return {
                'verificationId': 'ver-q-1',
                'userId': 'usr-queued',
                'kycStatus': 'Pending',
                'hasIdentity': true,
                'submittedAt': '2026-12-15 10:00:00',
                'identity': {
                  'nik': '3174010101900002',
                  'fullName': 'Siti Aminah',
                },
                'documents': [],
              };
            }
            return {};
          };

      await tester.pumpWidget(_wrap(const IamKyc(key: ValueKey('rev-rc3'))));
      await tester.pumpAndSettle();
      expect(find.text('Verification Queue'), findsOneWidget);
      expect(find.text('usr-queued'), findsOneWidget);

      await tester.tap(find.text('usr-queued'));
      await tester.pumpAndSettle();
      expect(loadedQueueTarget, '/users/usr-queued/kyc');
      expect(find.text('Siti Aminah'), findsOneWidget);
    },
  );

  testWidgets(
    'IamAccount renders Passkeys, Recovery Codes, and ArthaPay eligibility error -> retry -> eligible -> close',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      var eligAttempt = 0;
      var closed = false;
      final closeKeys = <String?>[];
      var stepUpVerified = false;
      IamApi.instance.setActorForTest({
        'id': 'usr-cust',
        'userType': 'customer',
        'name': 'Alice Customer',
        'email': 'alice@example.com',
        'mfaEnabled': true,
        'walletRef': 'ap_w_101',
      });
      IamApi.instance.requestOverride =
          (method, path, {body, key, shortRevoke = false, query}) async {
            if (method == 'GET' && path == '/sessions') {
              return [
                {'id': 'sess-1', 'device': 'Chrome Web', 'isCurrent': true},
              ];
            }
            if (method == 'GET' && path == '/auth/mfa/methods') {
              return {
                'totpEnabled': true,
                'recoveryCodesRemaining': 8,
                'passkeys': [
                  {
                    'id': 'pk-1',
                    'label': 'MacBook Passkey',
                    'credentialId': 'cred-1',
                  },
                ],
              };
            }
            if (method == 'POST' && path == '/auth/mfa/recovery-codes') {
              return {
                'codes': ['ABCD-1234', 'EFGH-5678'],
              };
            }
            if (method == 'GET' && path == '/account/closure-eligibility') {
              eligAttempt++;
              if (eligAttempt == 1) {
                throw const IamFailure(
                  503,
                  'SERVICE_UNAVAILABLE',
                  'ArthaPay timeout',
                  {},
                  null,
                );
              }
              if (eligAttempt == 2) {
                return {'eligible': false, 'reason': 'Balance must be Rp 0'};
              }
              return {'eligible': true};
            }
            if (method == 'POST' && path == '/auth/mfa/verify') {
              stepUpVerified = true;
              return {};
            }
            if (method == 'POST' && path == '/account/close') {
              closeKeys.add(key);
              if (!stepUpVerified) {
                throw const IamFailure(
                  403,
                  'STEP_UP_MFA_REQUIRED',
                  'Verify MFA first',
                  {},
                  null,
                );
              }
              closed = true;
              return {};
            }
            return {};
          };

      await tester.pumpWidget(_wrapRouter(const IamAccount()));
      await tester.pumpAndSettle();

      expect(find.text('ArthaPay wallet: ap_w_101'), findsOneWidget);
      expect(find.text('Unused recovery codes: 8'), findsOneWidget);
      expect(find.text('MacBook Passkey'), findsOneWidget);

      // Generate recovery codes
      await tester.tap(find.text('Generate recovery codes'));
      await tester.pumpAndSettle();
      expect(find.text('ABCD-1234\nEFGH-5678'), findsOneWidget);

      // Eligibility: fail -> retry -> ineligible -> eligible -> Step-Up MFA close
      await tester.tap(find.text('Check closure eligibility'));
      await tester.pumpAndSettle();
      expect(find.textContaining('ArthaPay timeout'), findsOneWidget);
      expect(find.text('Retry eligibility check'), findsOneWidget);

      await tester.tap(find.text('Retry eligibility check'));
      await tester.pumpAndSettle();
      expect(find.text('Not eligible: Balance must be Rp 0'), findsOneWidget);

      await tester.tap(find.text('Check closure eligibility'));
      await tester.pumpAndSettle();
      expect(
        find.text('Eligible to close account (wallet clear).'),
        findsOneWidget,
      );

      await tester.tap(find.text('Close account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Verify privileged action'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, '123456');
      await tester.tap(find.text('Verify'));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
      expect(stepUpVerified, isTrue);
      expect(closeKeys, hasLength(2));
      expect(closeKeys.first, isNotNull);
      expect(closeKeys.first, isNotEmpty);
      expect(closeKeys.last, closeKeys.first);
      expect(find.text('Signed out to login'), findsOneWidget);
    },
  );

  testWidgets(
    'IamAdmin enforces permission gating for Fase 3 sections and certifies access review items',
    (tester) async {
      var certifiedDecision = '';
      IamApi.instance.setActorForTest({
        'id': 'admin-1',
        'userType': 'workforce',
        'name': 'Sec Admin',
        'tenantId': 'ten-1',
        'scopes': [
          'rbac:role:read',
          'rbac:sod:manage',
          'iga:review:manage',
          'iga:review:certify',
          'support:recovery:initiate',
          'support:recovery:approve',
          'authz:policy:read',
          'tenant:killswitch:execute',
          'tenant:policy:manage',
        ],
      });
      IamApi.instance.requestOverride =
          (method, path, {body, key, shortRevoke = false, query}) async {
            if (method == 'GET' && path == '/access-reviews') {
              return [
                {
                  'id': 'rev-1',
                  'name': 'Q4 Entitlement Review',
                  'status': 'open',
                  'items': [
                    {
                      'id': 'it-1',
                      'userId': 'usr-bob',
                      'userName': 'Bob',
                      'roleId': 'role-fin',
                      'roleName': 'Finance',
                      'decision': 'pending',
                    },
                  ],
                },
              ];
            }
            if (method == 'POST' && path == '/access-reviews/rev-1/certify') {
              certifiedDecision = (body as Map)['decision'].toString();
              return {};
            }
            return [];
          };

      // Dashboard shows Fase 3 routes according to scopes
      await tester.pumpWidget(
        _wrap(const IamAdmin(key: ValueKey('dash-full'))),
      );
      await tester.pumpAndSettle();
      expect(find.text('SoD rules'), findsOneWidget);
      expect(find.text('Access reviews'), findsOneWidget);
      expect(find.text('Support recovery'), findsOneWidget);
      expect(find.text('Tenants'), findsOneWidget);

      // Limited actor without Fase 3 permissions does not see them
      IamApi.instance.setActorForTest({
        'id': 'viewer-1',
        'userType': 'workforce',
        'name': 'Audit Viewer',
        'tenantId': 'ten-1',
        'scopes': ['audit:log:read'],
      });
      await tester.pumpWidget(
        _wrap(const IamAdmin(key: ValueKey('dash-limited'))),
      );
      await tester.pumpAndSettle();
      expect(find.text('Audit log'), findsOneWidget);
      expect(find.text('SoD rules'), findsNothing);
      expect(find.text('Support recovery'), findsNothing);
      expect(find.text('Access reviews'), findsNothing);

      // Certify access review item with Keep/Revoke button
      IamApi.instance.setActorForTest({
        'id': 'admin-1',
        'userType': 'workforce',
        'name': 'Sec Admin',
        'tenantId': 'ten-1',
        'scopes': ['iga:review:manage', 'iga:review:certify'],
      });
      await tester.pumpWidget(
        _wrap(const IamAdmin(key: ValueKey('rev'), section: 'access-reviews')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Create campaign'), findsOneWidget);
      await tester.tap(find.text('Q4 Entitlement Review'));
      await tester.pumpAndSettle();
      final revokeBtn = find.text('Revoke: Bob/Finance');
      expect(revokeBtn, findsOneWidget);
      await tester.tap(revokeBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(certifiedDecision, 'revoke');
    },
  );

  testWidgets(
    'RegisterPage validates and normalizes optional E.164 phone numbers for RC.2 BE-04',
    (tester) async {
      expect(normalizeE164Phone('  +62 812-3456-789 '), '+628123456789');
      expect(validateOptionalE164Phone(''), isNull);
      expect(validateOptionalE164Phone('   '), isNull);
      expect(validateOptionalE164Phone('+62 812-3456-789'), isNull);
      expect(validateOptionalE164Phone('08123456789'), isNotNull);
      expect(validateOptionalE164Phone('+08123456789'), isNotNull);

      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(_wrap(const RegisterPage()));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Work Email'),
        'user@folksart.local',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Username'),
        'userfolksart',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Phone Number (Optional)'),
        '08123456789',
      );
      await tester.tap(find.text('Continue to Security'));
      await tester.pumpAndSettle();

      expect(
        find.text('Use E.164 format, e.g. +628123456789'),
        findsOneWidget,
      );
      expect(find.text('New Password'), findsNothing);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Phone Number (Optional)'),
        '+62 812-3456-789',
      );
      await tester.tap(find.text('Continue to Security'));
      await tester.pumpAndSettle();

      expect(find.text('New Password'), findsOneWidget);
    },
  );

  testWidgets(
    'IamAccount Personal Information shows icons, pills, handle, phone placeholder, and joined date',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      IamApi.instance.setActorForTest({
        'id': '01a269dd-7480-7328-bef0-0b880a6a3057',
        'userType': 'customer',
        'name': 'Demo Customer',
        'username': 'democustomer_0a6a3057',
        'email': 'demo.customer@folksart.local',
        'phone': '',
        'department': 'External',
        'status': 'Active',
        'kycStatus': 'Pending',
        'isVerified': true,
        'createdAt': '2026-12-12 10:47:30',
      });
      IamApi.instance.requestOverride =
          (method, path, {body, key, shortRevoke = false, query}) async {
            if (method == 'GET' && path == '/sessions') return [];
            if (method == 'GET' && path == '/auth/mfa/methods') return {};
            return {};
          };

      await tester.pumpWidget(_wrapRouter(const IamAccount()));
      await tester.pumpAndSettle();

      expect(find.text('Verified'), findsOneWidget);
      expect(find.text('@democustomer_0a6a3057'), findsOneWidget);
      expect(find.text('Not added yet'), findsOneWidget);
      expect(find.text('Member since 12 Dec 2026'), findsOneWidget);
      expect(find.text('Verification pending'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.byIcon(Icons.badge_outlined), findsOneWidget);
      expect(find.byIcon(Icons.phone_outlined), findsOneWidget);
    },
  );

  testWidgets(
    'IamAccount edits email or phone inline inside Personal Information using contact change APIs',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      Object? requestBody;
      Object? verifyBody;
      var synced = false;

      IamApi.instance.setActorForTest({
        'id': 'usr-cust',
        'userType': 'customer',
        'name': 'Demo Customer',
        'username': 'demo_cust',
        'email': 'demo.customer@folksart.local',
        'phone': '',
        'department': 'External',
        'status': 'Active',
        'kycStatus': 'Pending',
        'isVerified': true,
      });
      IamApi.instance.requestOverride =
          (method, path, {body, key, shortRevoke = false, query}) async {
            if (method == 'GET' && path == '/sessions') return [];
            if (method == 'GET' && path == '/auth/mfa/methods') return {};
            if (method == 'POST' && path == '/auth/contact/change/request') {
              requestBody = body;
              return {'accepted': true};
            }
            if (method == 'POST' && path == '/auth/contact/change/verify') {
              verifyBody = body;
              return {};
            }
            if (method == 'GET' && path == '/auth/me') {
              synced = true;
              return {
                'id': 'usr-cust',
                'userType': 'customer',
                'name': 'Demo Customer',
                'username': 'demo_cust',
                'email': 'demo.customer@folksart.local',
                'phone': '+628123456789',
                'department': 'External',
                'status': 'Active',
                'kycStatus': 'Pending',
                'isVerified': true,
              };
            }
            return {};
          };

      await tester.pumpWidget(_wrapRouter(const IamAccount()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Change email or phone'));
      await tester.pumpAndSettle();

      // Still on the same Personal Information screen (no route push).
      expect(find.text('Personal Information'), findsOneWidget);
      expect(find.text('Update Contact'), findsOneWidget);
      expect(find.text('Send Verification Code'), findsOneWidget);

      // Switch to Phone and verify E.164 validation before calling API.
      await tester.tap(find.text('Phone'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'New phone (E.164)'),
        '081234',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Current password'),
        'Pass1234!',
      );
      await tester.tap(find.text('Send Verification Code'));
      await tester.pumpAndSettle();

      expect(
        find.text('Use E.164 format, e.g. +628123456789'),
        findsOneWidget,
      );
      expect(requestBody, isNull);

      // Enter valid spaced E.164 number and submit step 1.
      await tester.enterText(
        find.widgetWithText(TextFormField, 'New phone (E.164)'),
        '+62 812-3456-789',
      );
      await tester.tap(find.text('Send Verification Code'));
      await tester.pumpAndSettle();

      expect(requestBody, {
        'channel': 'phone',
        'newValue': '+628123456789',
        'currentPassword': 'Pass1234!',
        'totpCode': '',
      });
      expect(find.text('Verify & Update'), findsOneWidget);

      // Submit OTP verification step 2.
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Verification code (OTP)'),
        '654321',
      );
      await tester.tap(find.text('Verify & Update'));
      await tester.pumpAndSettle();

      expect(verifyBody, {'channel': 'phone', 'otpCode': '654321'});
      expect(synced, isTrue);
      expect(find.text('Update Contact'), findsNothing);
      expect(
        find.text(
          'Phone number updated. 24-hour security cooling-off is now active.',
        ),
        findsOneWidget,
      );
      expect(find.text('+628123456789'), findsOneWidget);
    },
  );

  testWidgets(
    'IamAccount opens circular focus/crop studio, saves cropped photo, and supports removing photo',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(() {
        IamAccount.photoPickerOverride = null;
        ProfilePhotoEditorDialog.encodePngOverride = null;
      });

      final samplePng = Uint8List.fromList(const [
        137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0,
        1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 10, 73, 68,
        65, 84, 120, 156, 99, 0, 1, 0, 0, 5, 0, 1, 13, 10, 45, 180, 0, 0, 0, 0,
        73, 69, 78, 68, 174, 66, 96, 130,
      ]);
      Rect? exportedDstRect;
      IamAccount.photoPickerOverride = () async =>
          LocalFile('avatar.png', samplePng);
      ProfilePhotoEditorDialog.encodePngOverride =
          (image, srcRect, dstRect, outSize) async {
            exportedDstRect = dstRect;
            return samplePng;
          };

      IamApi.instance.setActorForTest({
        'id': 'usr-cust',
        'userType': 'customer',
        'name': 'Demo Customer',
        'email': 'demo.customer@folksart.local',
      });
      IamApi.instance.requestOverride =
          (method, path, {body, key, shortRevoke = false, query}) async {
            if (method == 'GET' && path == '/sessions') return [];
            if (method == 'GET' && path == '/auth/mfa/methods') return {};
            return {};
          };

      await tester.pumpWidget(_wrapRouter(const IamAccount()));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Update profile photo'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Profile Photo'), findsOneWidget);
      expect(find.text('Circular Avatar Preview'), findsOneWidget);
      expect(find.text('Choose from Device'), findsOneWidget);

      await tester.tap(find.text('Choose from Device'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Slider), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('Reset Focus'), findsOneWidget);

      // Zoom in and drag focal area inside the circular cropper.
      await tester.tap(find.byTooltip('Zoom in'));
      await tester.pumpAndSettle();
      expect(find.text('115%'), findsOneWidget);

      await tester.drag(
        find.byKey(const Key('profile-photo-crop-area')),
        const Offset(20, 12),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save Photo'));
      await tester.pumpAndSettle();

      expect(exportedDstRect, isNotNull);
      expect(exportedDstRect!.center.dx, greaterThan(256.0));
      expect(
        find.textContaining('Profile photo updated for this browser session'),
        findsOneWidget,
      );

      // Re-open dialog and verify Remove Photo clears session avatar.
      await tester.tap(find.byTooltip('Update profile photo'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Remove Photo'), findsOneWidget);

      await tester.tap(find.text('Remove Photo'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Profile photo updated for this browser session'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'IamAccount photo studio detects cameras, switches devices, and captures into crop editor',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(() {
        ProfilePhotoEditorDialog.cameraSupportedOverride = null;
        ProfilePhotoEditorDialog.listCamerasOverride = null;
        ProfilePhotoEditorDialog.openCameraOverride = null;
      });

      final samplePng = Uint8List.fromList(const [
        137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0,
        1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 10, 73, 68,
        65, 84, 120, 156, 99, 0, 1, 0, 0, 5, 0, 1, 13, 10, 45, 180, 0, 0, 0, 0,
        73, 69, 78, 68, 174, 66, 96, 130,
      ]);

      final openedDevices = <String?>[];
      final fakeSessions = <_FakeCameraSession>[];

      ProfilePhotoEditorDialog.cameraSupportedOverride = true;
      ProfilePhotoEditorDialog.listCamerasOverride = () async => const [
        CameraDeviceOption(deviceId: 'cam-1', label: 'MacBook FaceTime HD'),
        CameraDeviceOption(deviceId: 'cam-2', label: 'USB Studio Webcam'),
      ];
      ProfilePhotoEditorDialog.openCameraOverride =
          ({String? deviceId, bool preferFront = true}) async {
            openedDevices.add(deviceId);
            final session = _FakeCameraSession(samplePng);
            fakeSessions.add(session);
            return session;
          };

      IamApi.instance.setActorForTest({
        'id': 'usr-cust',
        'userType': 'customer',
        'name': 'Demo Customer',
        'email': 'demo.customer@folksart.local',
      });
      IamApi.instance.requestOverride =
          (method, path, {body, key, shortRevoke = false, query}) async {
            if (method == 'GET' && path == '/sessions') return [];
            if (method == 'GET' && path == '/auth/mfa/methods') return {};
            return {};
          };

      await tester.pumpWidget(_wrapRouter(const IamAccount()));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Update profile photo'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Use Camera'));
      await tester.pumpAndSettle();

      expect(find.text('Position face inside circle'), findsOneWidget);
      expect(find.text('MacBook FaceTime HD'), findsOneWidget);
      expect(find.text('Capture Photo'), findsOneWidget);

      // Switch to second detected camera, then cycle back to first.
      await tester.tap(find.text('Switch Camera'));
      await tester.pumpAndSettle();
      expect(openedDevices.last, 'cam-2');
      expect(fakeSessions.first.disposed, isTrue);

      await tester.tap(find.text('Switch Camera'));
      await tester.pumpAndSettle();
      expect(openedDevices.last, 'cam-1');

      // Capture photo -> camera stops and hands off into circular focus editor.
      await tester.tap(find.text('Capture Photo'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(fakeSessions.last.disposed, isTrue);
      expect(find.byType(Slider), findsOneWidget);
      expect(find.text('Save Photo'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'IamSignIn renders informative branded SSO options and opens Company SSO dialog',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(_wrap(const IamSignIn()));
      await tester.pumpAndSettle();

      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('Sign in with your Google account'), findsOneWidget);
      expect(find.text('Continue with Apple'), findsOneWidget);
      expect(find.text('Sign in privately with Apple ID'), findsOneWidget);
      expect(find.text('Company Single Sign-On'), findsOneWidget);
      expect(
        find.text('Workforce OIDC / SAML via organization IdP'),
        findsOneWidget,
      );

      await tester.tap(find.text('Company Single Sign-On'));
      await tester.pumpAndSettle();

      expect(find.text('Organization slug'), findsOneWidget);
      expect(find.text('SSO provider alias (optional)'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Provider-aware status banner shows Google message and dismisses cleanly.
      await tester.pumpWidget(
        _wrap(const IamSignIn(ssoStatus: 'not_configured', ssoProvider: 'google')),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Google sign-in is not configured yet'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Company sign-in could not be completed'),
        findsNothing,
      );

      await tester.tap(find.byTooltip('Dismiss'));
      await tester.pumpAndSettle();
      expect(
        find.text('Google sign-in is not configured yet'),
        findsNothing,
      );
    },
  );
}

class _FakeCameraSession implements CameraPreviewSession {
  _FakeCameraSession(this.bytes);

  final Uint8List bytes;
  bool disposed = false;

  @override
  Widget buildPreview() => const SizedBox.expand(
    child: ColoredBox(color: Color(0xFF1E293B)),
  );

  @override
  Future<Uint8List> capturePng() async => bytes;

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}
