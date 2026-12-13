import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:folksart/core/router/app_router.dart';
import 'package:folksart/main.dart';

void main() {
  testWidgets('Landing page smoke test', (WidgetTester tester) async {
    // Set a large surface size to avoid overflows in test environment
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    AppRouter.router.go('/');
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    // Verify that landing page is shown.
    expect(find.text('Folksart IAM'), findsWidgets);
    expect(find.text('Get Started'), findsOneWidget);

    // Tap the 'Get Started' button and trigger a frame.
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    // Verify that we are on the registration page.
    expect(find.text('Create your account'), findsOneWidget);
  });

  testWidgets(
    'Header links navigate across Product, Solutions, Developers, Pricing, and back Home',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      AppRouter.router.go('/');
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();

      expect(find.text('Your identity workspace'), findsOneWidget);
      expect(find.text('Core Capabilities'), findsOneWidget);

      await tester.tap(find.text('Product').first);
      await tester.pumpAndSettle();
      expect(find.text('Unified CIAM & Workforce IAM'), findsOneWidget);

      await tester.tap(find.text('Solutions').first);
      await tester.pumpAndSettle();
      expect(find.text('Identity Built for Every Team'), findsOneWidget);

      await tester.tap(find.text('Developers').first);
      await tester.pumpAndSettle();
      expect(find.text('Clean APIs & Secure BFF Pattern'), findsOneWidget);
      expect(find.text('Core API Quick Reference'), findsOneWidget);

      await tester.tap(find.text('Pricing').first);
      await tester.pumpAndSettle();
      expect(find.text('Predictable Pricing as You Scale'), findsOneWidget);
      expect(find.text('Popular'), findsOneWidget);

      await tester.tap(find.text('Folksart IAM').first);
      await tester.pumpAndSettle();
      expect(find.text('Your identity workspace'), findsOneWidget);
    },
  );
}
