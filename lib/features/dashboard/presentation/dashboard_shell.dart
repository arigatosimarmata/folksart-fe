import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/api/iam_api.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../identities/data/identity_workspace.dart';

class DashboardShell extends StatefulWidget {
  final Widget child;

  const DashboardShell({super.key, required this.child});

  @override
  State<DashboardShell> createState() => _DashboardShellState();
}

class _DashboardShellState extends State<DashboardShell> {
  bool _isCollapsed = false;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppMotion.sidebar;
    if (MediaQuery.sizeOf(context).width < 760) {
      return Scaffold(
        appBar: AppBar(
          title: const Text(
            'Folksart IAM',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
        ),
        drawer: const Drawer(
          width: 256,
          child: _SideNavBar(isCollapsed: false),
        ),
        body: widget.child,
      );
    }
    return Scaffold(
      body: Stack(
        children: [
          Row(
            children: [
              _SideNavBar(isCollapsed: _isCollapsed),
              Expanded(child: widget.child),
            ],
          ),
          AnimatedPositioned(
            duration: duration,
            curve: Curves.easeInOutCubic,
            left: (_isCollapsed ? 80.0 : 256.0) - 14,
            top: 0,
            bottom: 0,
            width: 28,
            child: Center(
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: IconButton(
                  key: const ValueKey('sidebar-toggle'),
                  tooltip: _isCollapsed ? 'Expand sidebar' : 'Collapse sidebar',
                  onPressed: () => setState(() => _isCollapsed = !_isCollapsed),
                  icon: AnimatedRotation(
                    turns: _isCollapsed ? 0.5 : 0.0,
                    duration: duration,
                    curve: AppMotion.shellCurve,
                    child: const Icon(Icons.chevron_left, size: 16),
                  ),
                  style: IconButton.styleFrom(
                    fixedSize: const Size(28, 28),
                    minimumSize: const Size(28, 28),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: AppColors.primary,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: AppColors.outlineVariant),
                    shape: const CircleBorder(),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SideNavBar extends StatelessWidget {
  final bool isCollapsed;
  const _SideNavBar({required this.isCollapsed});

  @override
  Widget build(BuildContext context) {
    final width = isCollapsed ? 80.0 : 256.0;
    final connected = IamApi.enabled;
    final workforce = IamApi.instance.workforce;
    final currentPath = GoRouterState.of(context).uri.path;
    Future<void> signOutConnected() async {
      try {
        await IamApi.instance.logout();
      } on IamFailure {
        IamApi.instance.clearActor();
      }
      if (context.mounted) context.go('/login');
    }

    return AnimatedContainer(
      key: const ValueKey('dashboard-sidebar'),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppMotion.sidebar,
      curve: Curves.easeInOutCubic,
      width: width,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: AppColors.surfaceContainerLow)),
      ),
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.centerLeft,
          minWidth: width,
          maxWidth: width,
          child: Column(
            children: [
              _SideNavHeader(
                isCollapsed: isCollapsed,
                connected: connected,
                workforce: workforce,
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    if (!connected || workforce) ...[
                      _NavTile(
                        isCollapsed: isCollapsed,
                        icon: Icons.dashboard_outlined,
                        label: 'Dashboard',
                        onTap: () => context.go('/dashboard'),
                        isActive: currentPath == '/dashboard',
                      ),
                      _NavTile(
                        isCollapsed: isCollapsed,
                        icon: Icons.group_outlined,
                        label: 'Identities',
                        trailing: connected
                            ? null
                            : ListenableBuilder(
                                listenable: IdentityWorkspace.instance,
                                builder: (context, _) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.secondaryContainer
                                        .withValues(alpha: .6),
                                    borderRadius: BorderRadius.circular(100),
                                  ),
                                  child: Text(
                                    '${IdentityWorkspace.instance.identities.length}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ),
                        onTap: () => context.go('/identities'),
                        isActive: currentPath.startsWith('/identities'),
                      ),
                      _NavTile(
                        isCollapsed: isCollapsed,
                        icon: Icons.lock_person_outlined,
                        label: 'Access Control',
                        onTap: () => context.go('/roles'),
                        isActive: currentPath == '/roles',
                      ),
                      _NavTile(
                        isCollapsed: isCollapsed,
                        icon: Icons.notifications_none_outlined,
                        label: 'Notifications',
                        onTap: () => context.go('/notifications'),
                        isActive: currentPath == '/notifications',
                      ),
                    ],
                    _NavTile(
                      isCollapsed: isCollapsed,
                      icon: Icons.account_circle_outlined,
                      label: 'User Profile',
                      onTap: () => context.go('/profile'),
                      isActive: currentPath == '/profile',
                    ),
                    _NavTile(
                      isCollapsed: isCollapsed,
                      icon: Icons.verified_user_outlined,
                      label: 'KYC Status',
                      onTap: () => context.go('/kyc'),
                      isActive: currentPath == '/kyc',
                    ),
                    if (!connected || workforce)
                      _NavTile(
                        isCollapsed: isCollapsed,
                        icon: Icons.history_edu_outlined,
                        label: 'Audit Logs',
                        onTap: () => context.go('/audit'),
                        isActive: currentPath == '/audit',
                      ),
                    if (!connected) ...[
                      _NavTile(
                        isCollapsed: isCollapsed,
                        icon: Icons.shield_outlined,
                        label: 'Security Settings',
                        onTap: () {},
                      ),
                      _NavTile(
                        isCollapsed: isCollapsed,
                        icon: Icons.key_outlined,
                        label: 'API Keys',
                        onTap: () {},
                      ),
                    ],
                  ],
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  children: [
                    if (!connected) ...[
                      _EnterpriseCard(isCollapsed: isCollapsed),
                      const SizedBox(height: 8),
                      _NavTile(
                        isCollapsed: isCollapsed,
                        icon: Icons.help_outline,
                        label: 'Help Center & Docs',
                        onTap: () {},
                      ),
                    ],
                    _NavTile(
                      isCollapsed: isCollapsed,
                      icon: Icons.logout,
                      label: 'Log Out',
                      onTap: connected ? signOutConnected : () => context.go('/'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SideNavHeader extends StatelessWidget {
  final bool isCollapsed;
  final bool connected;
  final bool workforce;
  const _SideNavHeader({
    required this.isCollapsed,
    this.connected = false,
    this.workforce = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        isCollapsed ? 20 : 24,
        20,
        isCollapsed ? 20 : 24,
        20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.admin_panel_settings_outlined,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              if (!isCollapsed)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          connected ? 'Folksart IAM' : 'Folksart Admin',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          !connected || workforce
                              ? 'Enterprise Governance'
                              : 'Customer Portal',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.onSurfaceVariant,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NavTile extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;
  final bool isCollapsed;
  final Widget? trailing;

  const _NavTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = false,
    required this.isCollapsed,
    this.trailing,
  });

  @override
  State<_NavTile> createState() => _NavTileState();
}

class _NavTileState extends State<_NavTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.duration(context, AppMotion.micro);
    void navigate() {
      Scaffold.maybeOf(context)?.closeDrawer();
      widget.onTap();
    }

    final bgColor = widget.isActive
        ? AppColors.surfaceContainerLow
        : (_hovered
              ? AppColors.surfaceContainerLow.withValues(alpha: 0.55)
              : Colors.transparent);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: duration,
        curve: AppMotion.standardCurve,
        margin: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            AnimatedContainer(
              duration: duration,
              curve: AppMotion.standardCurve,
              width: 3,
              height: widget.isActive && !widget.isCollapsed ? 20 : 0,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            AnimatedSwitcher(
              duration: duration,
              switchInCurve: AppMotion.standardCurve,
              switchOutCurve: AppMotion.standardCurve,
              child: widget.isCollapsed
                  ? Tooltip(
                      key: const ValueKey('nav-collapsed'),
                      message: widget.label,
                      child: IconButton(
                        onPressed: navigate,
                        tooltip: null,
                        isSelected: widget.isActive,
                        style: IconButton.styleFrom(
                          minimumSize: const Size(48, 44),
                          foregroundColor: widget.isActive
                              ? AppColors.primary
                              : AppColors.onSurfaceVariant,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        icon: Icon(widget.icon, semanticLabel: widget.label),
                      ),
                    )
                  : ListTile(
                      key: const ValueKey('nav-expanded'),
                      onTap: navigate,
                      dense: true,
                      visualDensity: const VisualDensity(vertical: -2),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                      ),
                      minLeadingWidth: 20,
                      horizontalTitleGap: 12,
                      trailing: widget.trailing,
                      leading: Icon(
                        widget.icon,
                        size: 19,
                        color: widget.isActive
                            ? AppColors.primary
                            : AppColors.onSurfaceVariant,
                      ),
                      title: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: widget.isActive
                              ? AppColors.primary
                              : AppColors.onSurfaceVariant,
                          fontWeight: widget.isActive
                              ? FontWeight.w600
                              : FontWeight.normal,
                          fontSize: 13,
                        ),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EnterpriseCard extends StatelessWidget {
  final bool isCollapsed;
  const _EnterpriseCard({required this.isCollapsed});

  void preview(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Pro Enterprise Tier'),
      content: const Text(
        'Plan preview for this demo workspace. Subscription management and multi-region configuration are not connected.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => isCollapsed
      ? IconButton(
          tooltip: 'Pro Enterprise Tier',
          onPressed: () => preview(context),
          icon: const Icon(
            Icons.rocket_launch_outlined,
            size: 20,
            color: AppColors.primaryContainer,
          ),
        )
      : Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.primaryContainer.withValues(alpha: .05),
                AppColors.surfaceContainerLow.withValues(alpha: .6),
              ],
            ),
            border: Border.all(
              color: AppColors.primaryContainer.withValues(alpha: .12),
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.rocket_launch_outlined,
                    size: 17,
                    color: AppColors.primaryContainer,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pro Enterprise Tier',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Explore multi-region IAM and extended audit retention.',
                style: TextStyle(
                  fontSize: 11,
                  height: 1.5,
                  color: AppColors.secondary,
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => preview(context),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 30),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.primary,
                  side: BorderSide(
                    color: AppColors.primaryContainer.withValues(alpha: .2),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                child: const Text('Manage Subscription'),
              ),
            ],
          ),
        );
}
