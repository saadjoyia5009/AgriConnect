# Farmer Sales Dashboard

Added a Sales Dashboard entry to the existing farmer quick-action grid. It opens
a route-owned provider and preserves the calling LanguageProvider, including
Urdu directionality. Existing quick actions and dashboard statistics are unchanged.

The service makes one authenticated GET through ApiService/SessionClient to
`/farmer/sales-summary/?months=6` or `months=12`; ApiConfig already supplies `/api`.
The existing session refresh/expiry handling is retained. No backend, dependency,
platform configuration or API-contract changes were made.

## Behavior

- Main card: **Completed sales value**, lifetime scope and the Cash on Delivery
  note distinguishing completed-deal value from confirmed payments/profit.
- This month, comparison with last month, completed/active orders and average
  completed-order value. Cancelled count is displayed separately.
- Zero last month yields a meaningful no-previous-sales message; zero/zero is
  0%. Non-finite percentage results are never rendered.
- Monthly bar chart preserves every API month, including zeros, in chronological
  order. A horizontal scroll keeps all 6/12 labels readable, with values/orders
  available through tooltips and semantics. Labels use numeric MM/YY.
- Top crops retain their IDs even when names match. Each quantity/unit pair is
  shown separately; units and crops are never summed on the client.
- Rs values have thousands separators and two decimals. Int/double inputs are
  accepted; malformed/missing required fields produce an error rather than
  fabricated zero totals. Unsupported currency is rejected rather than relabelled.
- Loading skeleton, empty state, localized 400/401/403/general errors, retry and
  pull-to-refresh. Active-order counts remain visible when there are no completed
  sales. No requests use farmer IDs supplied by the client.
- Switching the monthly range reloads data. Duplicate same-range in-flight
  requests coalesce; late older responses cannot replace newer state. Disposed
  providers ignore pending responses and data is not cached across sessions.
- Lifetime/monthly values are taken directly from the API, with no inference
  from creation/update dates or reconstruction of missing completion history.

## Files

Added:
- `lib/models/farmer_sales_summary.dart`
- `lib/services/farmer_sales_service.dart`
- `lib/providers/farmer_sales_provider.dart`
- `lib/utils/sales_format.dart`
- `lib/screens/farmer/sales_dashboard_screen.dart`
- `test/farmer_sales_test.dart`
- `docs/FARMER_SALES_DASHBOARD.md`

Updated:
- `lib/widgets/farmer_dashboard/quick_actions.dart`
- `lib/providers/language_provider.dart`

Previous uncommitted work was preserved. Existing fl_chart, intl, shimmer and
provider dependencies are reused.

## Verification

- Focused sales suite: **15 passed**, covering typed contract parsing, zero and
  extreme percentage inputs, lifetime/window separation, exact authenticated
  path, months=1 retaining last_month, stale responses/disposal, retries,
  skeleton/empty/error states, chart zero months and 6/12 toggle, distinct crop
  IDs/mixed units, refresh, and 320px Urdu quick-action navigation/return.
- Full `flutter test --no-pub`: **198 passed, 2 skipped, 1 failed**. The unchanged
  legacy `test/widget_test.dart:21` counter assertion expects text `0` and fails.
  The opt-in local-Django tests skip without their explicit isolated fixture.
- `flutter analyze --no-pub`: **0 errors, 5 existing warnings, 117 infos**
  (122 diagnostics, exit 1). No diagnostics in the new sales files.
- `git diff --check`: passed.

Tests use isolated HTTP fixtures matching the supplied contract. Live backend
deployment/API, physical-device behavior and Android/iOS builds were not tested.
No production records or backend files were changed. Backend deployment must
provide the supplied endpoint; this frontend task does not verify its live status.
