# FolksArt IAM Frontend — Engineering & UI Architecture Standards

These rules apply to **every future screen, route, menu item, dialog, and UI component** developed in this repository.

## 1. Directional Page Transitions (Mandatory for All Routes & Menus)

1. **Always use `AppRouter.page(state, child)`** in [`lib/core/router/app_router.dart`](lib/core/router/app_router.dart) for every new `GoRoute` (public pages, auth screens, customer pages, workforce pages, and nested details). Never add raw `builder:` routes on `GoRouter`.
   - `AppRouter.page(...)` wraps routes in `DirectionalSlidePage` powered by `AppRouter.directionTracker` and `RouteDirectionObserver`:
     - **Forward navigation** enters from right → left.
     - **Back / return navigation** (browser Back, `context.pop()`, or `context.go(...)` to a previous, earlier, or lower-ranked route) slides **left → right**.
2. **Register new top-level menus in `RouteDirectionTracker`:**
   - When adding a new top-level route or navigation section, add its base rank (multiples of `10`) to `_baseRanks` or via `AppRouter.directionTracker.registerRouteRank(...)` in [`lib/core/router/directional_slide_page.dart`](lib/core/router/directional_slide_page.dart) following left-to-right / shallow-to-deep navigation order.
   - Nested child routes (e.g., `/product/sso`, `/roles/:id`) automatically inherit `parentRank + depth`, so returning to the parent route always animates toward the right.
3. **Direct `Navigator.push` routes & drawers:**
   - Keep `AppTheme.pageTransitionsTheme` (`CupertinoPageTransitionsBuilder`) on all platforms in [`lib/core/theme/app_theme.dart`](lib/core/theme/app_theme.dart) so pushed modal/secondary pages always slide left on push and right on pop.
   - Always honor `MediaQuery.disableAnimationsOf(context)` (*reduced motion*).

## 2. Reusable Components & Shared Brand Assets First

Before creating any widget, icon badge, background, dialog, or platform helper inside `lib/features/`, check the shared core library in [`lib/core/widgets/folksart_ui.dart`](lib/core/widgets/folksart_ui.dart) and [`lib/core/platform/`](lib/core/platform/):

| Component / Helper | Purpose | Location |
| --- | --- | --- |
| `FolksartBrandMark`, `FolksartMeshBackground` | Official FolksArt IAM brand logo/wordmark & radial mesh background | [`lib/core/widgets/brand_widgets.dart`](lib/core/widgets/brand_widgets.dart) |
| `SsoProviderButton`, `GoogleBrandBadge`, `AppleBrandBadge`, `EnterpriseSsoBadge` | Vector-rendered Google/Apple/Company SSO buttons & informative captions | [`lib/core/widgets/sso_provider_buttons.dart`](lib/core/widgets/sso_provider_buttons.dart) |
| `showProfilePhotoEditor`, `ProfilePhotoEditorDialog` | Reusable circular focus/crop studio (`512x512` PNG) & live laptop/phone camera capture with circular viewfinder | [`lib/core/widgets/profile_photo_editor.dart`](lib/core/widgets/profile_photo_editor.dart) |
| `InfoFieldTile`, `StatusPill`, `InlineAlertBanner` | Structured label/value cards with icon + optional edit/meta, semantic pill badges, and dismissible alerts | [`lib/core/widgets/info_widgets.dart`](lib/core/widgets/info_widgets.dart) |
| `GovernanceCard`, `GovernancePage`, `PageHeading`, `StatusBadge`, `MetricCard`, `ResponsiveMetrics`, `FormSection`, `showFeedback`, `showGovernanceDrawer`, `DemoNotice` | Page containers, headers, metric grids, drawers, snackbar feedback | [`lib/core/widgets/governance_widgets.dart`](lib/core/widgets/governance_widgets.dart) |
| `pickLocalFile`, `camera_capture`, `webauthn`, `open_location`, `csv_export` | Cross-platform Web/fallback browser & device integrations | `lib/core/platform/` |

- **Rule of Promotion:** Do not duplicate brand assets, icons, backgrounds, alert boxes, or interactive widgets across feature modules. When a UI pattern appears in two or more places, extract it into `lib/core/widgets/` and export it from [`lib/core/widgets/folksart_ui.dart`](lib/core/widgets/folksart_ui.dart).

## 3. Connected Web Build & Verification

After frontend changes, verify with:

```sh
flutter analyze
flutter test
flutter build web --dart-define=FOLKSART_API=true --no-web-resources-cdn --pwa-strategy=none
```
