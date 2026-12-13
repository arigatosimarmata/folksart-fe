import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'directional_slide_page.dart';
import '../api/iam_api.dart';
import '../../features/iam/presentation/iam_account.dart';
import '../../features/iam/presentation/iam_admin.dart';
import '../../features/iam/presentation/iam_kyc.dart';
import '../../features/iam/presentation/iam_sign_in.dart';
import '../../features/identities/presentation/identity_form_page.dart';
import '../../features/identities/presentation/identity_edit_page.dart';
import '../../features/identities/presentation/identity_detail_page.dart';
import '../../features/auth/presentation/landing_page.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/public_info_page.dart';
import '../../features/auth/presentation/register_page.dart';
import '../../features/auth/presentation/forgot_password_page.dart';
import '../../features/auth/presentation/email_validation_page.dart';
import '../../features/dashboard/presentation/dashboard_shell.dart';
import '../../features/dashboard/presentation/identities_directory_page.dart';
import '../../features/role_mgmt/presentation/role_management_page.dart';
import '../../features/notifications/presentation/notification_center_page.dart';
import '../../features/profile/presentation/user_profile_page.dart';
import '../../features/kyc/presentation/kyc_verification_page.dart';

class AppRouter {
  static final _rootNavigatorKey = GlobalKey<NavigatorState>();
  static final _shellNavigatorKey = GlobalKey<NavigatorState>();
  static final directionTracker = RouteDirectionTracker();

  /// Wraps every route page with direction-aware horizontal slide transitions.
  /// All future `GoRoute` entries MUST use `AppRouter.page(state, child)`.
  static Page<void> page(GoRouterState state, Widget child) {
    final isBack = directionTracker.resolveIsBack(
      state.uri.path,
      state.pageKey,
    );
    return DirectionalSlidePage(
      key: state.pageKey,
      routePath: state.uri.path,
      reverseOnEnter: isBack,
      tracker: directionTracker,
      child: child,
    );
  }

  static final router = GoRouter(
    initialLocation: '/',
    navigatorKey: _rootNavigatorKey,
    observers: [RouteDirectionObserver(directionTracker)],
    refreshListenable: IamApi.enabled ? IamApi.instance : null,
    redirect: IamApi.enabled
        ? (context, state) async {
            final api = IamApi.instance;
            await api.initialize();
            final path = state.uri.path;
            const public = {
              '/',
              '/product',
              '/solutions',
              '/developers',
              '/pricing',
              '/login',
              '/register',
              '/forgot-password',
              '/verify-email',
            };
            if (public.contains(path)) {
              if (path == '/login' && api.actor != null) {
                return api.workforce ? '/dashboard' : '/profile';
              }
              if (path == '/verify-email' && state.extra is! String) {
                return api.actor == null ? '/register' : '/profile';
              }
              return null;
            }
            if (api.actor == null) return '/login';
            if (!api.workforce && !const {'/kyc', '/profile'}.contains(path)) {
              return '/profile';
            }
            return null;
          }
        : null,
    routes: [
      GoRoute(
        path: '/',
        pageBuilder: (context, state) => page(state, const LandingPage()),
      ),
      GoRoute(
        path: '/product',
        pageBuilder: (context, state) => page(
          state,
          const PublicInfoPage(section: PublicInfoSection.product),
        ),
      ),
      GoRoute(
        path: '/solutions',
        pageBuilder: (context, state) => page(
          state,
          const PublicInfoPage(section: PublicInfoSection.solutions),
        ),
      ),
      GoRoute(
        path: '/developers',
        pageBuilder: (context, state) => page(
          state,
          const PublicInfoPage(section: PublicInfoSection.developers),
        ),
      ),
      GoRoute(
        path: '/pricing',
        pageBuilder: (context, state) => page(
          state,
          const PublicInfoPage(section: PublicInfoSection.pricing),
        ),
      ),
      GoRoute(
        path: '/login',
        pageBuilder: (context, state) => page(
          state,
          IamApi.enabled
              ? IamSignIn(
                  ssoStatus: state.uri.queryParameters['sso'],
                  ssoProvider: state.uri.queryParameters['provider'],
                )
              : const LoginPage(),
        ),
      ),
      GoRoute(
        path: '/register',
        pageBuilder: (context, state) => page(state, const RegisterPage()),
      ),
      GoRoute(
        path: '/forgot-password',
        pageBuilder: (context, state) => page(
          state,
          IamApi.enabled
              ? const IamPasswordRecovery()
              : const ForgotPasswordPage(),
        ),
      ),
      GoRoute(
        path: '/verify-email',
        pageBuilder: (context, state) => page(
          state,
          EmailValidationPage(
            email: IamApi.enabled
                ? (state.extra as String? ?? '')
                : (state.uri.queryParameters['email'] ?? 'admin@acmecorp.com'),
          ),
        ),
      ),
      if (IamApi.enabled) ...[
        GoRoute(
          path: '/dashboard',
          pageBuilder: (_, state) => page(state, const IamAdmin()),
        ),
        for (final section in [
          'identities',
          'roles',
          'sod-rules',
          'notifications',
          'audit',
          'access-requests',
          'access-reviews',
          'support-recovery',
          'policies',
          'tenants',
          'reports',
        ])
          GoRoute(
            path: '/$section',
            pageBuilder: (_, state) =>
                page(state, IamAdmin(section: section)),
          ),
        GoRoute(
          path: '/identities/new',
          pageBuilder: (_, state) =>
              page(state, const IamAdmin(section: 'identities', mode: 'new')),
        ),
        GoRoute(
          path: '/identities/:id/edit',
          pageBuilder: (_, state) => page(
            state,
            IamAdmin(
              section: 'identities',
              id: state.pathParameters['id'],
              mode: 'edit',
            ),
          ),
        ),
        GoRoute(
          path: '/identities/:id/audit',
          pageBuilder: (_, state) => page(
            state,
            IamAdmin(section: 'audit', id: state.pathParameters['id']),
          ),
        ),
        GoRoute(
          path: '/identities/:id',
          pageBuilder: (_, state) => page(
            state,
            IamAdmin(section: 'identities', id: state.pathParameters['id']),
          ),
        ),
        ShellRoute(
          navigatorKey: _shellNavigatorKey,
          observers: [RouteDirectionObserver(directionTracker)],
          pageBuilder: (context, state, child) => NoTransitionPage<void>(
            key: state.pageKey,
            child: DashboardShell(child: child),
          ),
          routes: [
            GoRoute(
              path: '/profile',
              pageBuilder: (context, state) =>
                  page(state, const IamAccount()),
            ),
            GoRoute(
              path: '/kyc',
              pageBuilder: (context, state) => page(
                state,
                IamKyc(target: state.uri.queryParameters['user']),
              ),
            ),
          ],
        ),
      ],
      if (!IamApi.enabled) ...[
        ShellRoute(
          navigatorKey: _shellNavigatorKey,
          observers: [RouteDirectionObserver(directionTracker)],
          pageBuilder: (context, state, child) => NoTransitionPage<void>(
            key: state.pageKey,
            child: DashboardShell(child: child),
          ),
          routes: [
            GoRoute(
              path: '/dashboard',
              pageBuilder: (context, state) =>
                  page(state, const IdentitiesDirectoryPage()),
            ),
            GoRoute(
              path: '/identities',
              pageBuilder: (context, state) =>
                  page(state, const IdentitiesDirectoryPage()),
            ),
            GoRoute(
              path: '/identities/new',
              pageBuilder: (context, state) => page(
                state,
                IdentityFormPage(draftId: state.uri.queryParameters['draft']),
              ),
            ),
            GoRoute(
              path: '/identities/:id/edit',
              pageBuilder: (context, state) => page(
                state,
                IdentityEditPage(
                  key: ValueKey(state.pathParameters['id']),
                  identityId: state.pathParameters['id']!,
                ),
              ),
            ),
            GoRoute(
              path: '/identities/:id/audit',
              pageBuilder: (context, state) => page(
                state,
                IdentityAuditPage(identityId: state.pathParameters['id']),
              ),
            ),
            GoRoute(
              path: '/identities/:id',
              pageBuilder: (context, state) => page(
                state,
                IdentityDetailPage(identityId: state.pathParameters['id']!),
              ),
            ),
            GoRoute(
              path: '/audit',
              pageBuilder: (context, state) =>
                  page(state, const IdentityAuditPage()),
            ),
            GoRoute(
              path: '/roles',
              pageBuilder: (context, state) =>
                  page(state, const RoleManagementPage()),
            ),
            GoRoute(
              path: '/notifications',
              pageBuilder: (context, state) =>
                  page(state, const NotificationCenterPage()),
            ),
            GoRoute(
              path: '/profile',
              pageBuilder: (context, state) =>
                  page(state, const UserProfilePage()),
            ),
          ],
        ),
        GoRoute(
          path: '/kyc',
          pageBuilder: (context, state) =>
              page(state, const KYCVerificationPage()),
        ),
      ],
    ],
  );
}
