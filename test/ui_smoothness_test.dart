import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:folksart/core/theme/app_theme.dart';
import 'package:folksart/core/widgets/folksart_ui.dart';
import 'package:folksart/features/auth/presentation/landing_page.dart';
import 'package:folksart/features/auth/presentation/register_page.dart';
import 'package:folksart/features/iam/presentation/iam_sign_in.dart';

Widget _wrap(Widget child, {bool disableAnimations = false}) => MaterialApp(
  theme: AppTheme.lightTheme,
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: child,
  ),
);

void main() {
  testWidgets('SmoothExpand mounts when visible and honors reduced motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const Scaffold(
          body: SmoothExpand(visible: false, child: Text('Hidden content')),
        ),
      ),
    );
    expect(find.text('Hidden content'), findsNothing);

    await tester.pumpWidget(
      _wrap(
        const Scaffold(
          body: SmoothExpand(visible: true, child: Text('Visible content')),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Visible content'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      _wrap(
        const Scaffold(
          body: SmoothExpand(visible: true, child: Text('Instant content')),
        ),
        disableAnimations: true,
      ),
    );
    expect(find.text('Instant content'), findsOneWidget);
    expect(find.byType(AnimatedSize), findsNothing);
  });

  testWidgets('SmoothSwitcher swaps keyed children with reduced motion check', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const Scaffold(
          body: SmoothSwitcher(child: Text('Step A', key: ValueKey('a'))),
        ),
      ),
    );
    expect(find.text('Step A'), findsOneWidget);

    await tester.pumpWidget(
      _wrap(
        const Scaffold(
          body: SmoothSwitcher(child: Text('Step B', key: ValueKey('b'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Step B'), findsOneWidget);
    expect(find.text('Step A'), findsNothing);

    await tester.pumpWidget(
      _wrap(
        const Scaffold(
          body: SmoothSwitcher(child: Text('Instant', key: ValueKey('c'))),
        ),
        disableAnimations: true,
      ),
    );
    expect(find.text('Instant'), findsOneWidget);
    expect(find.byType(AnimatedSwitcher), findsNothing);
  });

  testWidgets('SsoProviderButton handles hover and tap cleanly', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              child: SsoProviderButton(
                badge: const GoogleBrandBadge(),
                title: 'Continue with Google',
                subtitle: 'Sign in with your Google account',
                onPressed: () => taps++,
              ),
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(find.text('Continue with Google')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'IamSignIn uses shared mesh background and brand mark without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrap(const IamSignIn(ssoStatus: 'not_configured', ssoProvider: 'google')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(FolksartMeshBackground), findsOneWidget);
      expect(find.byType(FolksartBrandMark), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'RegisterPage smoothly steps through Account -> Security -> Profile on mobile and desktop',
    (tester) async {
      for (final size in [const Size(390, 844), const Size(1280, 900)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(_wrap(RegisterPage(key: ValueKey(size))));
        await tester.pumpAndSettle();
        expect(find.byType(FolksartMeshBackground), findsOneWidget);
        expect(find.byType(FolksartBrandMark), findsOneWidget);

        await tester.enterText(
          find.byType(TextFormField).first,
          'user@example.com',
        );
        await tester.enterText(find.byType(TextFormField).at(1), 'folksartuser');
        final contSecurity = find.text('Continue to Security');
        await tester.ensureVisible(contSecurity);
        await tester.tap(contSecurity);
        await tester.pumpAndSettle();
        expect(find.text('Setup Credentials'), findsOneWidget);

        await tester.enterText(find.byType(TextFormField).at(0), 'StrongPass1!');
        await tester.enterText(find.byType(TextFormField).at(1), 'StrongPass1!');
        final contProfile = find.text('Continue to Profile');
        await tester.ensureVisible(contProfile);
        await tester.tap(contProfile);
        await tester.pumpAndSettle();
        expect(find.text('Complete your profile'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'Editorial LandingPage renders 4 chapters and switches showcase tabs cleanly on mobile and desktop',
    (tester) async {
      for (final size in [const Size(390, 844), const Size(1440, 900)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(_wrap(LandingPage(key: ValueKey(size))));
        await tester.pumpAndSettle();

        expect(find.text('Your identity workspace'), findsOneWidget);
        expect(find.text('Core Capabilities'), findsOneWidget);
        for (final chapter in [
          'Authenticate',
          'Verify',
          'Govern',
          'Control',
        ]) {
          expect(find.text(chapter), findsWidgets);
        }

        final workforceTab = find.text('Workforce');
        await tester.ensureVisible(workforceTab);
        await tester.pumpAndSettle();
        await tester.tap(workforceTab);
        await tester.pumpAndSettle();
        expect(find.text('KYC Reviewer Queue'), findsOneWidget);

        final auditTab = find.text('Audit');
        await tester.ensureVisible(auditTab);
        await tester.pumpAndSettle();
        await tester.tap(auditTab);
        await tester.pumpAndSettle();
        expect(find.text('Signed Audit Trail'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );
}
