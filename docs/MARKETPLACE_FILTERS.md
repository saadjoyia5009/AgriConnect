# Buyer marketplace filters and pagination

## Implementation

Inspected all marketplace callers. There was one HTTP call in `CropService`, used through `CropProvider` by Browse and Dashboard (including its recommendation/featured section and search). There is no independent featured-crop HTTP endpoint or caller in this frontend. The old service accepted list/data/results wrappers but discarded pagination; the shared provider filtered only downloaded crops, and Browse sorted them locally.

The service now reads `count`, `next` and `results` from the authoritative paginated response through the existing authenticated `ApiService` and JWT session client. Unexpected legacy payloads become a retryable error instead of a silently empty marketplace. Page requests are built against the configured API host, never an arbitrary host from a pagination link.

Each buyer screen owns its marketplace provider, separate from farmer crop state. Filters and ordering are server-side, reset pagination to page 1, and omit blank values. Search waits 500 ms and immediately invalidates older requests. Generation checks protect against late successes/errors and responses arriving after disposal. Load-more requests are guarded, deduplicate crop IDs, retain successful pages on failure, and retry the same page.

Browse now has category/city/price/harvest/rating filters, removable chips, a badge counting the five filter dimensions (price and date ranges each count once), Reset, skeletons, empty and readable error/retry states. Prices are explicitly PKR per each crop's listed unit; no invented common unit or unit query parameter is used. Harvest supports today, next 7/30 calendar days and individual date pickers. No stock switch is exposed or sent. Sort options map only to `-created_at`, `-rating`, `price`, `-price`.

Dashboard categories navigate to Browse with the selected category. Search and recommendations consume the same paginated service; See More retains the search, and dashboard pagination loads further results. Existing card, favourite, inquiry and detail actions remain in place. New labels use the current LanguageProvider; sheets explicitly preserve buyer locale/RTL across the modal route.

## Files changed for this task

New:
- `lib/models/marketplace_query.dart`
- `lib/providers/marketplace_provider.dart`
- `lib/widgets/marketplace/marketplace_filter_sheet.dart`
- `lib/widgets/marketplace/marketplace_labels.dart`
- `lib/widgets/marketplace/marketplace_states.dart`
- `test/marketplace_test.dart`
- `docs/MARKETPLACE_FILTERS.md`

Updated:
- `lib/services/crop_service.dart`: typed paginated marketplace request/response.
- `lib/providers/crop_provider.dart`: remove the superseded buyer-only local marketplace logic; farmer CRUD remains unchanged.
- `lib/screens/buyer/buyer_browse_screen.dart`: filters, server search/sort, loading and pagination.
- `lib/screens/buyer/buyer_dashboard_screen.dart`: independent paginated state and category/search navigation.
- `lib/widgets/buyer/buyer_search_bar.dart`: controller, search length limit and filter callback.
- `test/buyer_favorites_test.dart`, `test/buyer_inquiry_history_test.dart`, `test/order_inquiry_sync_test.dart`, `test/session_lifecycle_test.dart`: marketplace fixtures updated to the new response contract.

Pre-existing Reviews & Ratings changes were preserved. No backend, API configuration, dependency, production data or Price Advisory changes were made.

## Verification

- Combined regression run: **109 tests passed** across marketplace, favourites, order/inquiry synchronization, buyer inquiry history, reviews, session lifecycle, crop edits/deletion/integrity, inquiry acceptance, authentication errors and secure token storage.
- Marketplace suite: **15 tests**, including exact query serialization and authentication, strict results parsing, pagination/retry/deduplication, stale results/errors, 500 ms debounce/disposal, 400 messages, filters/chips/badge, all four sort options, reset, price/date validation and date picker, scoped Urdu category navigation, dashboard search navigation, loading and load-more UI.
- Targeted marketplace analysis: **No issues found**.
- Full `flutter analyze --no-pub`: **146 existing diagnostics: 0 errors, 5 warnings, 141 infos** (exit 1). No new marketplace diagnostics. Existing unrelated diagnostics were preserved.
- Final marketplace rerun after formatting/lint cleanup: **15/15 passed**.
- `git diff --check`: passed.
- Test data uses isolated in-process HTTP fixtures matching the supplied contract. No real backend records were read or written.

## Deployment and limitations

Release with the backend's paginated `results` contract. The supplied backend contract requires its review-table/index migrations; no backend deployment or migration was performed here, and current production schema/version was not verified in this marketplace task.

No live frontend-to-Django end-to-end test, physical-device test, Android/iOS build, or full repository test run was performed. Targeted suites above were run.

An exploratory full Browse check at 320 px in Urdu exposed a bottom-navigation overflow in the existing `convex_bottom_bar` layout. That navigation component was not modified. The new filter sheet was separately verified at 320 px in Urdu with keyboard insets; full-screen narrow Urdu navigation still needs a separate fix.
