import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:folksart/features/dashboard/presentation/dashboard_shell.dart';
import 'package:folksart/features/dashboard/presentation/identities_directory_page.dart';
import 'package:folksart/core/theme/app_theme.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('Identity table fills the extra space when sidebar collapses', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(
      initialLocation: '/dashboard',
      routes: [
        ShellRoute(
          builder: (context, state, child) => DashboardShell(child: child),
          routes: [
            for (final path in ['/dashboard', '/identities'])
              GoRoute(
                path: path,
                builder: (context, state) => const IdentitiesDirectoryPage(),
              ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(routerConfig: router, theme: AppTheme.lightTheme),
    );
    await tester.pumpAndSettle();
    final table = find.byType(DataTable);
    final identityCell = find
        .ancestor(of: find.text('Sarah Jenkins'), matching: find.byType(Row))
        .first;
    final originalWidth = tester.getSize(table).width;
    final originalCellWidth = tester.getSize(identityCell).width;
    void expectActionsAligned() {
      final heading = find.text('ACTIONS');
      final headingLeft = tester.getRect(heading).left;
      expect(tester.widget<Text>(heading).textAlign, TextAlign.start);
      double? firstViewX;
      for (final name in [
        'Sarah Jenkins',
        'Marcus Rodriguez',
        'David Chen',
        'Elena Lutece',
      ]) {
        final view = tester.getCenter(find.byTooltip('View $name'));
        final edit = tester.getCenter(find.byTooltip('Edit $name'));
        final more = tester.getCenter(find.byTooltip('More actions for $name'));
        firstViewX ??= view.dx;
        expect(view.dx, closeTo(firstViewX, .1));
        expect(edit.dy, closeTo(view.dy, .1));
        expect(more.dy, closeTo(view.dy, .1));
        expect(edit.dx - view.dx, closeTo(32, .1));
        expect(more.dx - edit.dx, closeTo(32, .1));
        expect(
          headingLeft,
          closeTo(tester.getRect(find.byTooltip('View $name')).left, .1),
        );
      }
    }

    expect(originalWidth, 1600 - 256 - 64 - 2);
    expectActionsAligned();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('sidebar-toggle')));
    await tester.pumpAndSettle();
    expect(tester.getSize(table).width, 1440 - 2);
    expect(tester.getSize(identityCell).width, greaterThan(originalCellWidth));
    expectActionsAligned();
    expect(tester.takeException(), isNull);

    router.go('/identities');
    await tester.pumpAndSettle();
    expect(tester.getSize(table).width, 1440 - 2);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('sidebar-toggle')));
    await tester.pumpAndSettle();
    expect(tester.getSize(table).width, originalWidth);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Sidebar toggles smoothly and stays collapsed across navigation',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final router = GoRouter(
        initialLocation: '/dashboard',
        routes: [
          ShellRoute(
            builder: (context, state, child) => DashboardShell(child: child),
            routes: [
              GoRoute(
                path: '/dashboard',
                builder: (context, state) => const SizedBox.expand(),
              ),
              GoRoute(
                path: '/roles',
                builder: (context, state) =>
                    const Center(child: Text('Roles page')),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      final sidebar = find.byKey(const ValueKey('dashboard-sidebar'));
      final toggle = find.byKey(const ValueKey('sidebar-toggle'));
      expect(tester.getSize(sidebar).width, 256);
      expect(find.text('Identities'), findsOneWidget);

      await tester.tap(toggle);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.getSize(sidebar).width, inExclusiveRange(80, 256));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(tester.getSize(sidebar).width, 80);
      expect(find.text('Identities'), findsNothing);
      expect(find.byTooltip('Identities'), findsOneWidget);
      expect(find.byTooltip('Expand sidebar'), findsOneWidget);

      await tester.tap(find.byTooltip('Access Control'));
      await tester.pumpAndSettle();
      expect(find.text('Roles page'), findsOneWidget);
      expect(tester.getSize(sidebar).width, 80);
      final activeIcon = tester.widget<IconButton>(
        find.descendant(
          of: find.byTooltip('Access Control'),
          matching: find.byType(IconButton),
        ),
      );
      expect(activeIcon.isSelected, isTrue);

      await tester.tap(toggle);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.getSize(sidebar).width, inExclusiveRange(80, 256));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(tester.getSize(sidebar).width, 256);
      expect(find.text('Identities'), findsOneWidget);
      expect(find.byTooltip('Collapse sidebar'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
