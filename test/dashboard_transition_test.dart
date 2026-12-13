import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:folksart/core/router/dashboard_transition_page.dart';
import 'package:folksart/core/router/directional_slide_page.dart';
import 'package:folksart/core/theme/app_colors.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('Previous page remains blurred behind the incoming content', (
    tester,
  ) async {
    final boundaryKey = GlobalKey();
    final router = GoRouter(
      initialLocation: '/old',
      routes: [
        GoRoute(
          path: '/old',
          pageBuilder: (context, state) => DashboardTransitionPage(
            key: state.pageKey,
            child: const ColoredBox(color: Color(0xFFFF0000)),
          ),
        ),
        GoRoute(
          path: '/new',
          pageBuilder: (context, state) => DashboardTransitionPage(
            key: state.pageKey,
            child: const Center(child: Text('New dashboard content')),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    Future<List<int>> backgroundPixel() async {
      final boundary =
          boundaryKey.currentContext!.findRenderObject()
              as RenderRepaintBoundary;
      final pixel = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        return data!.buffer.asUint8List().sublist(0, 4);
      });
      return pixel!;
    }

    expect(await backgroundPixel(), [255, 0, 0, 255]);
    router.go('/new');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    expect(find.byType(BackdropFilter), findsWidgets);
    final firstPixel = await backgroundPixel();
    // The outgoing red page is still visible beneath the translucent blur,
    // rather than being replaced immediately by the plain background.
    expect(firstPixel[1], greaterThan(0));
    expect(firstPixel[1], lessThan(249));
    await tester.pump(const Duration(milliseconds: 270));
    expect(find.byType(BackdropFilter), findsWidgets);
    final middlePixel = await backgroundPixel();
    expect(middlePixel[1], lessThan(249));
    await tester.pumpAndSettle();
    expect(find.text('New dashboard content'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
    final argb = AppColors.background.toARGB32();
    expect(await backgroundPixel(), [
      (argb >> 16) & 255,
      (argb >> 8) & 255,
      argb & 255,
      (argb >> 24) & 255,
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Reduced motion renders content without a fade', (tester) async {
    final route = DashboardTransitionPage(
      key: const ValueKey('reduced-motion'),
      child: const Text('Dashboard'),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) => SizedBox(
              key: const ValueKey('transition-content'),
              child: route.transitionsBuilder(
                context,
                const AlwaysStoppedAnimation(0),
                const AlwaysStoppedAnimation(0),
                route.child,
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Dashboard'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('transition-content')),
        matching: find.byType(FadeTransition),
      ),
      findsNothing,
    );
  });

  test('RouteDirectionTracker detects back navigation from history and rank', () {
    final tracker = RouteDirectionTracker();
    const k1 = ValueKey('1');
    const k2 = ValueKey('2');
    const k3 = ValueKey('3');
    const k4 = ValueKey('4');
    const k5 = ValueKey('5');
    const k6 = ValueKey('6');

    expect(tracker.resolveIsBack('/', k1), isFalse);
    expect(tracker.resolveIsBack('/product', k2), isFalse);
    expect(tracker.resolveIsBack('/solutions', k3), isFalse);

    // Returning to immediate previous route is back
    expect(tracker.resolveIsBack('/product', k4), isTrue);
    // Returning to earlier route in stack is back
    expect(tracker.resolveIsBack('/', k5), isTrue);

    // Idempotent rebuild for identical page key keeps resolved direction
    expect(tracker.resolveIsBack('/', k5), isTrue);

    // Direct jump to lower-ranked route even without visiting it prior
    expect(tracker.resolveIsBack('/pricing', k6), isFalse);
    expect(tracker.resolveIsBack('/login', const ValueKey('7')), isFalse);
    expect(tracker.resolveIsBack('/forgot-password', const ValueKey('8')), isFalse);
    expect(tracker.resolveIsBack('/login', const ValueKey('9')), isTrue);
    expect(tracker.resolveIsBack('/profile', const ValueKey('10')), isFalse);
    expect(tracker.resolveIsBack('/kyc', const ValueKey('11')), isFalse);
    expect(tracker.resolveIsBack('/profile', const ValueKey('12')), isTrue);
    expect(tracker.resolveIsBack('/login', const ValueKey('13')), isTrue);

    // Future nested sub-routes automatically inherit deeper rank than parent
    tracker.reset('/product');
    expect(tracker.resolveIsBack('/product/sso', const ValueKey('14')), isFalse);
    expect(tracker.resolveIsBack('/product', const ValueKey('15')), isTrue);

    // Custom registered future module rank works consistently
    tracker.registerRouteRank('/reports/audit', 440);
    tracker.reset('/reports');
    expect(tracker.resolveIsBack('/reports/audit', const ValueKey('16')), isFalse);
    expect(tracker.resolveIsBack('/reports', const ValueKey('17')), isTrue);
  });

  testWidgets(
    'DirectionalSlidePage slides left on forward and right on go-back & pop',
    (tester) async {
      final tracker = RouteDirectionTracker();
      Page<void> buildPage(GoRouterState state, Widget child) {
        final isBack = tracker.resolveIsBack(state.uri.path, state.pageKey);
        return DirectionalSlidePage(
          key: state.pageKey,
          routePath: state.uri.path,
          reverseOnEnter: isBack,
          tracker: tracker,
          child: child,
        );
      }

      final router = GoRouter(
        initialLocation: '/',
        observers: [RouteDirectionObserver(tracker)],
        routes: [
          GoRoute(
            path: '/',
            pageBuilder: (_, state) =>
                buildPage(state, const Center(child: Text('Home Screen'))),
          ),
          GoRoute(
            path: '/product',
            pageBuilder: (_, state) =>
                buildPage(state, const Center(child: Text('Product Screen'))),
          ),
          GoRoute(
            path: '/solutions',
            pageBuilder: (_, state) =>
                buildPage(state, const Center(child: Text('Solutions Screen'))),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MaterialApp.router(routerConfig: router),
      );
      await tester.pumpAndSettle();

      // Forward go('/product'): incoming Product Screen starts at right (dx > 0)
      router.go('/product');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final forwardIncomingX = tester.getTopLeft(find.text('Product Screen')).dx;
      final forwardOutgoingX = tester.getTopLeft(find.text('Home Screen')).dx;
      expect(forwardIncomingX, greaterThan(0));
      expect(forwardOutgoingX, lessThan(0));
      await tester.pumpAndSettle();

      // Back go('/'): incoming Home Screen enters from left (dx < 0 -> moving right)
      // while outgoing Product Screen shifts right (dx > 0)
      router.go('/');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final backIncomingX = tester.getTopLeft(find.text('Home Screen')).dx;
      final backOutgoingX = tester.getTopLeft(find.text('Product Screen')).dx;
      expect(backIncomingX, lessThan(0));
      expect(backOutgoingX, greaterThan(0));
      await tester.pumpAndSettle();

      // Push + Pop: popping Solutions Screen slides it out to the right (dx > 0)
      router.push('/solutions');
      await tester.pumpAndSettle();
      router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final popOutgoingX = tester.getTopLeft(find.text('Solutions Screen')).dx;
      final popReturningX = tester.getTopLeft(find.text('Home Screen')).dx;
      expect(popOutgoingX, greaterThan(0));
      expect(popReturningX, lessThan(0));
      await tester.pumpAndSettle();
    },
  );
}
