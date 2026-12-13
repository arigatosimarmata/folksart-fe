import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:folksart/main.dart';
import 'package:folksart/core/router/app_router.dart';
import 'package:folksart/features/identities/data/identity_workspace.dart';

void main() {
  setUpAll(() async {
    await (FontLoader(
      'PlusJakartaSans',
    )..addFont(rootBundle.load('assets/fonts/PlusJakartaSans.ttf'))).load();
    await (FontLoader(
          'MaterialSymbolsOutlined',
        )..addFont(rootBundle.load('assets/fonts/MaterialSymbolsOutlined.ttf')))
        .load();
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  final captureKey = GlobalKey();
  Future<void> capture(WidgetTester tester, String name) async {
    if (!const bool.fromEnvironment('FOLKSART_CAPTURE')) return;
    await tester.runAsync(() async {
      final boundary =
          captureKey.currentContext!.findRenderObject()
              as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final directory = Directory('storage/dsn2-preview-2026-10-16');
      await directory.create(recursive: true);
      await File(
        '${directory.path}/$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  test('Drafts are snapshots and demo identity changes stay consistent', () {
    final workspace = IdentityWorkspace();
    final item = workspace.identities.first.copy();
    workspace.saveDraft(item);
    item.name = 'Changed later';
    item.appScopes.clear();
    expect(workspace.drafts.first.name, 'Sarah Jenkins');
    expect(workspace.drafts.first.appScopes, {'global', 'arthapay-app'});
    expect(workspace.drafts.first.phone, '+628110000001');
    item.quota = 1;
    workspace.save(item);
    expect(workspace.find(item.id)!.devices, 1);
    workspace.setStatus(item, 'Suspended');
    expect(item.devices, 0);
    expect(workspace.events.first.status, 'Warning');
    workspace.discardAllDrafts();
    expect(workspace.drafts, isEmpty);
  });

  Future<void> mount(WidgetTester tester, String path, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    AppRouter.router.go(path);
    await tester.pumpWidget(
      RepaintBoundary(key: captureKey, child: const MyApp()),
    );
    await tester.pumpAndSettle();
    ScaffoldMessenger.of(
      tester.element(find.byType(Scaffold).last),
    ).removeCurrentSnackBar();
    await tester.runAsync(
      () => precacheImage(
        const AssetImage('assets/images/sarah-jenkins.jpg'),
        captureKey.currentContext!,
      ),
    );
    await tester.runAsync(
      () => precacheImage(
        const AssetImage('assets/images/david-chen.png'),
        captureKey.currentContext!,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Edit profile validates phone and saves scopes and session flush',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = IdentityWorkspace.instance;
      final original = workspace.find('sarah')!.copy();
      addTearDown(() => workspace.save(original));
      await mount(tester, '/identities/sarah/edit', const Size(1600, 1050));
      await tester.enterText(find.byKey(const ValueKey('edit-phone')), '0811');
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      expect(find.text('Use E.164 format, e.g. +628110000001'), findsOneWidget);
      expect(workspace.find('sarah')!.phone, original.phone);
      await tester.enterText(
        find.byKey(const ValueKey('edit-phone')),
        '+628123456789',
      );
      await tester.ensureVisible(find.text('merchant-portal'));
      await tester.tap(find.text('merchant-portal'));
      await tester.ensureVisible(
        find.byKey(const ValueKey('force-session-flush')),
      );
      await tester.tap(find.byKey(const ValueKey('force-session-flush')));
      await tester.ensureVisible(find.text('Save Changes'));
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      expect(workspace.find('sarah')!.phone, '+628123456789');
      expect(workspace.find('sarah')!.appScopes, contains('merchant-portal'));
      expect(workspace.find('sarah')!.devices, 0);
      expect(
        find.textContaining('Changes saved to the demo workspace'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Directory KYC batch, advanced filter, shortcut and CSV use the displayed records',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = IdentityWorkspace.instance;
      final original = workspace.find('sarah')!.copy();
      addTearDown(() => workspace.save(original));
      String? copiedCsv;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedCsv = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await mount(tester, '/identities', const Size(1600, 1050));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('directory-search')))
            .focusNode!
            .hasFocus,
        isTrue,
      );
      await tester.tap(find.byType(Checkbox).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Batch Actions (1)'));
      await tester.pumpAndSettle();
      await capture(tester, 'directory-batch-1600');
      await tester.tap(find.text('Request KYC'));
      await tester.pumpAndSettle();
      expect(workspace.find('sarah')!.kycStatus, 'Pending');
      await tester.tap(find.text('More Filters'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(DropdownButtonFormField<String>, 'KYC status'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pending').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply Filters'));
      await tester.pumpAndSettle();
      expect(find.text('Sarah Jenkins'), findsOneWidget);
      expect(find.text('Marcus Rodriguez'), findsOneWidget);
      expect(find.text('David Chen'), findsNothing);
      expect(find.text('More Filters (1)'), findsOneWidget);
      await tester.tap(find.text('Export CSV'));
      await tester.pumpAndSettle();
      expect(copiedCsv, contains('Marcus Rodriguez'));
      expect(copiedCsv, isNot(contains('David Chen')));
      await tester.tap(find.byTooltip('Reset filters'));
      await tester.pumpAndSettle();
      expect(find.text('David Chen'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find.widgetWithIcon(IconButton, Icons.edit_outlined).at(2),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.byTooltip('Collapse sidebar'));
      await tester.pumpAndSettle();
      ScaffoldMessenger.of(
        tester.element(find.byType(Scaffold).last),
      ).removeCurrentSnackBar();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await capture(tester, 'directory-collapsed-1600');
      await tester.tap(find.byTooltip('Expand sidebar'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Directory pagination follows actual pages and narrow viewports remain usable',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = IdentityWorkspace.instance;
      final additions = List.generate(
        11,
        (i) => IdentityRecord(
          id: 'page-demo-$i',
          name: 'Pagination Demo $i',
          email: 'page$i@example.com',
          role: 'Contractor',
          devices: 0,
        ),
      );
      workspace.identities.addAll(additions);
      addTearDown(
        () => workspace.identities.removeWhere(
          (e) => e.id.startsWith('page-demo-'),
        ),
      );
      await mount(tester, '/identities', const Size(1600, 1050));
      await tester.ensureVisible(find.text('Next'));
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Showing 11 to 15 of 15 identities'), findsOneWidget);
      expect(find.text('Sarah Jenkins'), findsNothing);
      await tester.tap(find.text('Prev'));
      await tester.pumpAndSettle();
      expect(find.text('Sarah Jenkins'), findsOneWidget);
      workspace.identities.removeWhere((e) => e.id.startsWith('page-demo-'));
      for (final size in [
        const Size(1440, 900),
        const Size(1024, 900),
        const Size(320, 700),
      ]) {
        await mount(tester, '/identities', size);
        await tester.ensureVisible(find.text('Rows:'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Directory at $size');
      }
    },
  );

  testWidgets(
    'Edit cancel preserves the record and external persona restricts global access',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final original = IdentityWorkspace.instance.find('sarah')!.copy();
      await mount(tester, '/identities/sarah/edit', const Size(1600, 1050));
      await tester.enterText(
        find.byKey(const ValueKey('edit-full-name')),
        'Unsaved Name',
      );
      await tester.ensureVisible(find.text('EXTERNAL'));
      await tester.tap(find.text('EXTERNAL'));
      await tester.pumpAndSettle();
      expect(
        find.text('Global scope is restricted for external identities.'),
        findsOneWidget,
      );
      final disabledScope = tester
          .widgetList<Checkbox>(find.byType(Checkbox))
          .where((e) => e.onChanged == null);
      expect(disabledScope.length, 1);
      expect(disabledScope.first.value, false);
      await tester.ensureVisible(find.text('Cancel'));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Discard unsaved changes?'), findsOneWidget);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      final saved = IdentityWorkspace.instance.find('sarah')!;
      expect(saved.name, original.name);
      expect(saved.persona, original.persona);
      expect(saved.appScopes, original.appScopes);
      expect(find.text('Security & Active Device Sessions'), findsOneWidget);
    },
  );

  testWidgets(
    'Edit lifecycle is staged until save and every panel fits responsive layouts',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = IdentityWorkspace.instance;
      final original = workspace.find('sarah')!.copy();
      addTearDown(() => workspace.save(original));
      await mount(tester, '/identities/sarah/edit', const Size(1600, 1900));
      await capture(tester, 'edit-user-full-1600');
      await tester.tap(find.byTooltip('Collapse sidebar'));
      await tester.pumpAndSettle();
      await capture(tester, 'edit-user-collapsed-1600');
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Expand sidebar'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Deactivate Account'));
      await tester.tap(find.text('Deactivate Account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Deactivate'));
      await tester.pumpAndSettle();
      expect(workspace.find('sarah')!.status, original.status);
      await tester.ensureVisible(find.text('Save Changes'));
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      expect(workspace.find('sarah')!.status, 'Deactivated');
      expect(workspace.find('sarah')!.devices, 0);
      for (final size in [
        const Size(1440, 1000),
        const Size(1024, 900),
        const Size(390, 844),
      ]) {
        await mount(tester, '/identities/elena/edit', size);
        expect(find.text('Edit User: Elena Lutece'), findsOneWidget);
        await tester.ensureVisible(find.text('Deactivate Account'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Edit panels at $size');
        if (size.width == 390) await capture(tester, 'edit-user-bottom-390');
      }
    },
  );

  testWidgets('DSN2 pages render on desktop and mobile without overflow', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final size in [const Size(1600, 1050), const Size(390, 844)]) {
      for (final path in [
        '/identities',
        '/identities/new',
        '/identities/sarah',
        '/identities/sarah/edit',
        '/identities/elena/edit',
        '/identities/sarah/audit',
        '/audit',
        '/roles',
        '/notifications',
        '/register',
        '/verify-email',
        '/kyc',
      ]) {
        await mount(tester, path, size);
        expect(tester.takeException(), isNull, reason: '$path at $size');
        await capture(
          tester,
          '${path == '/' ? 'landing' : path.substring(1).replaceAll('/', '-')}-${size.width.toInt()}',
        );
      }
    }
  });

  testWidgets('Draft drawer saves, resumes and dismisses with Escape', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await mount(tester, '/identities/new', const Size(1600, 1050));
    await tester.enterText(
      find.byKey(const ValueKey('provision-name')),
      'Demo Draft',
    );
    await tester.ensureVisible(find.text('Save Draft'));
    await tester.tap(find.text('Save Draft'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Drafts (1)'));
    await tester.tap(find.text('Drafts (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Saved Provisioning Drafts'), findsOneWidget);
    expect(find.text('Resume Draft'), findsOneWidget);
    await capture(tester, 'draft-drawer-1600');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Saved Provisioning Drafts'), findsNothing);
    expect(tester.takeException(), isNull);
    IdentityWorkspace.instance.discardAllDrafts();
  });

  testWidgets('Directory search and contextual detail navigation work', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await mount(tester, '/identities', const Size(1600, 1050));
    await tester.enterText(find.byType(TextField).first, 'no-such-identity');
    await tester.pumpAndSettle();
    expect(find.text('No matching identities'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Sarah');
    await tester.pumpAndSettle();
    expect(find.text('Sarah Jenkins'), findsOneWidget);
    await tester.tap(find.byTooltip('View Sarah Jenkins'));
    await tester.pumpAndSettle();
    expect(find.text('Security & Active Device Sessions'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Register has one consistent validated three-step flow', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await mount(tester, '/register', const Size(1600, 1050));
    await tester.tap(find.text('Continue to Security'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Work Email'),
      'demo@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Username'),
      'demo-user',
    );
    await tester.tap(find.text('Continue to Security'));
    await tester.pumpAndSettle();
    expect(find.text('Setup Credentials'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'New Password'),
      'Example123!',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm Password'),
      'Example123!',
    );
    await tester.ensureVisible(find.text('Continue to Profile'));
    await tester.tap(find.text('Continue to Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Complete your profile'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full Name'),
      'Demo User',
    );
    await tester.ensureVisible(find.text('Preview Email Verification'));
    await tester.tap(find.text('Preview Email Verification'));
    await tester.pumpAndSettle();
    expect(find.text('Check your email'), findsOneWidget);
    expect(find.textContaining('demo@example.com'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Provisioning saves a demo identity and opens its detail', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(
      () => IdentityWorkspace.instance.identities.removeWhere(
        (e) => e.email == 'new@example.com',
      ),
    );
    await mount(tester, '/identities/new', const Size(1600, 1050));
    await tester.enterText(
      find.byKey(const ValueKey('provision-name')),
      'New Demo Identity',
    );
    await tester.enterText(
      find.byKey(const ValueKey('provision-email')),
      'new@example.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('provision-username')),
      'new-demo',
    );
    await tester.ensureVisible(find.text('Provision & Dispatch Credentials'));
    await tester.tap(find.text('Provision & Dispatch Credentials'));
    await tester.pumpAndSettle();
    expect(
      IdentityWorkspace.instance.identities.any(
        (e) => e.email == 'new@example.com',
      ),
      isTrue,
    );
    expect(find.text('New Demo Identity'), findsWidgets);
    expect(find.text('Security & Active Device Sessions'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Provisioning matches all three reference sections and reactive manifest',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await mount(tester, '/identities/new', const Size(1600, 2300));
      for (final label in [
        'Classification & Multi-Identifiers',
        'Tenant & Role Mapping',
        'Security & Session Rules',
        'STEP 1 OF 3',
        'STEP 2 OF 3',
        'STEP 3 OF 3',
        'LIVE IDENTITY MANIFEST',
        'Effective RBAC Permission Scopes Preview',
        'IAM Provisioning FAQ',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('96 / 100 (Hardened)'), findsOneWidget);
      final name = find.byKey(const ValueKey('provision-name'));
      expect(
        DefaultTextStyle.of(
          tester.element(find.text('Classification & Multi-Identifiers')),
        ).style.fontFamily,
        'PlusJakartaSans',
      );
      await capture(tester, 'provision-full-1600');
      await tester.enterText(name, 'Preview Operator');
      expect(find.text('Preview Operator'), findsWidgets);
      await tester.tap(find.text('Financial Analyst'));
      await tester.pumpAndSettle();
      expect(find.text('Analyst'), findsOneWidget);
      expect(find.text('5 Granted Scopes'), findsOneWidget);
      await tester.tap(
        find.bySemanticsLabel('Mandatory Multi-Factor (MFA)').last,
      );
      await tester.pumpAndSettle();
      expect(find.text('68 / 100 (Review Needed)'), findsOneWidget);
      await tester.tap(find.text('Manual Master Override'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Initial Passphrase'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('classification-EXTERNAL')));
      await tester.pumpAndSettle();
      expect(find.text('EXTERNAL_PARTNER'), findsOneWidget);
      expect(
        find.text('PT Mitra Artha Sejahtera [Merchant ID: M-8821]'),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
      for (final size in [
        const Size(1600, 1050),
        const Size(1024, 900),
        const Size(390, 844),
      ]) {
        await mount(tester, '/identities/new', size);
        await tester.ensureVisible(
          find.text('Concurrent Active Devices Quota'),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Provisioning scrolled at $size',
        );
        await capture(tester, 'provision-security-${size.width.toInt()}');
        await tester.ensureVisible(
          find.text('Provision & Dispatch Credentials'),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    },
  );
}
