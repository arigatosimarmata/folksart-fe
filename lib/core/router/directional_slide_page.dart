import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_colors.dart';

class RouteDirectionTracker {
  static const int _maxHistory = 50;

  final List<String> _history = [];
  final Map<String, int> _customRanks = {};
  bool _lastWasBack = false;
  String? _lastHandledKey;

  bool get isBack => _lastWasBack;

  /// Registers a base rank for a route prefix so future top-level menus or
  /// feature modules inherit directional transitions automatically.
  void registerRouteRank(String prefix, int rank) {
    _customRanks[_normalize(prefix)] = rank;
  }

  void reset([String? initialPath]) {
    _history.clear();
    _lastWasBack = false;
    _lastHandledKey = null;
    if (initialPath != null && initialPath.trim().isNotEmpty) {
      _history.add(_normalize(initialPath));
    }
  }

  void onStackPop(String targetPath) {
    final normalized = _normalize(targetPath);
    final idx = _history.lastIndexOf(normalized);
    if (idx >= 0 && idx < _history.length - 1) {
      _history.removeRange(idx + 1, _history.length);
    } else if (_history.isEmpty || _history.last != normalized) {
      _history.add(normalized);
      if (_history.length > _maxHistory) {
        _history.removeAt(0);
      }
    }
    _lastWasBack = true;
    _lastHandledKey = null;
  }

  bool resolveIsBack(String rawPath, LocalKey pageKey) {
    final path = _normalize(rawPath);
    final keyToken = '${pageKey.hashCode}:$path';
    if (_lastHandledKey == keyToken) {
      return _lastWasBack;
    }
    _lastHandledKey = keyToken;

    if (_history.isEmpty) {
      _history.add(path);
      _lastWasBack = false;
      return false;
    }

    if (_history.last == path) {
      _lastWasBack = false;
      return false;
    }

    // Immediate previous route (Back button or return to prior screen)
    if (_history.length >= 2 && _history[_history.length - 2] == path) {
      _history.removeLast();
      _lastWasBack = true;
      return true;
    }

    // Earlier visited route in stack history
    final earlierIdx = _history.lastIndexOf(path);
    if (earlierIdx >= 0) {
      _history.removeRange(earlierIdx + 1, _history.length);
      _lastWasBack = true;
      return true;
    }

    // Direct jump (context.go or deep link) to a lower-ranked / parent route
    final prevRank = _routeRank(_history.last);
    final nextRank = _routeRank(path);
    _history.add(path);
    if (_history.length > _maxHistory) {
      _history.removeAt(0);
    }
    _lastWasBack = nextRank < prevRank;
    return _lastWasBack;
  }

  static String _normalize(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed == '/') return '/';
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  static const _baseRanks = <String, int>{
    '/': 0,
    '/product': 10,
    '/solutions': 20,
    '/developers': 30,
    '/pricing': 40,
    '/login': 100,
    '/register': 110,
    '/forgot-password': 110,
    '/verify-email': 120,
    '/profile': 200,
    '/kyc': 210,
    '/dashboard': 300,
    '/identities': 310,
    '/roles': 340,
    '/sod-rules': 350,
    '/access-requests': 360,
    '/access-reviews': 370,
    '/policies': 380,
    '/support-recovery': 390,
    '/tenants': 400,
    '/notifications': 410,
    '/audit': 420,
    '/reports': 430,
  };

  int _routeRank(String path) {
    final combined = {..._baseRanks, ..._customRanks};
    final exact = combined[path];
    if (exact != null) return exact;

    if (path.startsWith('/identities/')) {
      if (path.endsWith('/edit') || path.endsWith('/audit')) return 330;
      return 320;
    }

    String? matchedPrefix;
    for (final prefix in combined.keys) {
      if (prefix == '/') continue;
      if (path.startsWith('$prefix/')) {
        if (matchedPrefix == null || prefix.length > matchedPrefix.length) {
          matchedPrefix = prefix;
        }
      }
    }
    if (matchedPrefix != null) {
      final parentSegments = matchedPrefix
          .split('/')
          .where((s) => s.isNotEmpty)
          .length;
      final pathSegments = path.split('/').where((s) => s.isNotEmpty).length;
      final extraDepth = (pathSegments - parentSegments).clamp(1, 9);
      return combined[matchedPrefix]! + extraDepth;
    }

    final segments = path.split('/').where((s) => s.isNotEmpty).length;
    return 500 + segments;
  }
}

class RouteDirectionObserver extends NavigatorObserver {
  RouteDirectionObserver(this.tracker);

  final RouteDirectionTracker tracker;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    if (route.settings is DirectionalSlidePage &&
        previousRoute?.settings is DirectionalSlidePage) {
      tracker.onStackPop(
        (previousRoute!.settings as DirectionalSlidePage).routePath,
      );
    }
  }
}

class DirectionalSlidePage extends CustomTransitionPage<void> {
  DirectionalSlidePage({
    required LocalKey key,
    required this.routePath,
    required this.reverseOnEnter,
    required this.tracker,
    required super.child,
  }) : super(
         key: key,
         transitionDuration: const Duration(milliseconds: 280),
         reverseTransitionDuration: const Duration(milliseconds: 280),
         transitionsBuilder: (context, animation, secondaryAnimation, child) {
           if (MediaQuery.disableAnimationsOf(context)) {
             return ColoredBox(color: AppColors.background, child: child);
           }

           final beginOffset = reverseOnEnter
               ? const Offset(-1.0, 0.0)
               : const Offset(1.0, 0.0);
           final enterSlide = animation
               .drive(CurveTween(curve: Curves.easeOutCubic))
               .drive(Tween<Offset>(begin: beginOffset, end: Offset.zero));

           final primaryChild = SlideTransition(
             position: enterSlide,
             child: AnimatedBuilder(
               animation: animation,
               child: ColoredBox(color: AppColors.background, child: child),
               builder: (context, inner) {
                 final p = animation.value;
                 if (p <= 0 || p >= 1) return inner!;
                 final curved = Curves.easeOutCubic.transform(p);
                 final edgeX = reverseOnEnter ? 8.0 : -8.0;
                 return DecoratedBox(
                   decoration: BoxDecoration(
                     boxShadow: [
                       BoxShadow(
                         color: AppColors.onSurface.withValues(
                           alpha: 0.08 * (1.0 - curved),
                         ),
                         blurRadius: 18,
                         offset: Offset(edgeX, 0),
                       ),
                     ],
                   ),
                   child: Opacity(
                     opacity: 0.96 + 0.04 * curved,
                     child: inner,
                   ),
                 );
               },
             ),
           );

           return ClipRect(
             child: AnimatedBuilder(
               animation: secondaryAnimation,
               child: primaryChild,
               builder: (context, builtChild) {
                 final t = secondaryAnimation.value;
                 if (t == 0) return builtChild!;

                 // When popped (secondaryAnimation reversing 1 -> 0), the
                 // underlying page glides back in from the left (-0.28 -> 0).
                 // When pushed or replaced on top, slide the outgoing page to
                 // the right if navigating back, or left if navigating forward.
                 final exitEnd =
                     secondaryAnimation.status == AnimationStatus.reverse
                     ? const Offset(-0.28, 0.0)
                     : (tracker.isBack
                           ? const Offset(0.32, 0.0)
                           : const Offset(-0.28, 0.0));
                 final curved = Curves.easeOutCubic.transform(t);
                 final dx = Offset.lerp(Offset.zero, exitEnd, curved)!;

                 return FractionalTranslation(
                   translation: dx,
                   child: Opacity(
                     opacity: 1.0 - 0.08 * curved,
                     child: builtChild,
                   ),
                 );
               },
             ),
           );
         },
       );

  final String routePath;
  final bool reverseOnEnter;
  final RouteDirectionTracker tracker;
}
