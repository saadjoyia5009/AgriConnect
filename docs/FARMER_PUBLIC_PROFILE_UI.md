# Farmer Public Profile Flutter UI

## Connected flow

Crop detail's existing farmer card now opens the public farmer profile using
`crop.farmerId` (the backend user ID, not a profile ID). Missing/invalid IDs do
not navigate or invent a request. The screen uses only these authenticated APIs
through the existing `ApiService`/JWT session client:

- `GET /api/farmers/<user_id>/`
- `GET /api/farmers/<user_id>/crops/?page=1&page_size=20`
- Existing `GET /api/farmers/<user_id>/reviews/?page=1&page_size=20`

The header displays the actual public name, optional photo, safe location,
account creation date including the year, visible rating summary, active listing
count and completed order count. Null location is shown as not shared; there is
no fallback to private profile or crop addresses. Missing/failed photos have an
icon fallback. No private account profile API is requested.

Active crops and reviews are separate sections with independent load-more,
loading, empty, error and retry states. Crops open the existing crop detail
screen. Reviews reuse `FarmerReviewsProvider` and `ReviewCard`, including farmer
replies. The rating summary opens the existing reviews screen, preserving its
author edit/farmer reply workflow. Returning from crop detail or reviews refreshes
the public profile and first pages. Pull-to-refresh is also available.

A profile 404 displays an unavailable message and does not start crops/reviews
requests. Failed section requests leave other successful sections available.
Load-more is guarded against duplicates, crop IDs are deduplicated, existing rows
survive page failures, and retry requests the failed page. Pagination URLs are
rebuilt on the configured API host, never followed to an arbitrary link host.
Providers are route-owned and ignore responses after disposal.

The new profile, its dialogs/routes and crop drilldown preserve the caller's
LanguageProvider, including buyer-only Urdu/English settings. Dashboard and
Browse now use the same language-preserving crop-detail navigation helper.
Existing crops, favourites, inquiry, review and session logic is retained.

## Files

New:
- `lib/models/farmer_public_profile.dart`
- `lib/services/farmer_public_service.dart`
- `lib/providers/farmer_public_provider.dart`
- `lib/screens/farmers/farmer_public_profile_screen.dart`
- `test/farmer_public_profile_test.dart`
- `docs/FARMER_PUBLIC_PROFILE_UI.md`

Updated:
- `lib/screens/buyer/buyer_crop_detail_screen.dart`: tappable farmer card and scoped navigation helper.
- `lib/screens/buyer/buyer_dashboard_screen.dart`: use scoped crop-detail navigation.
- `lib/screens/buyer/buyer_browse_screen.dart`: use scoped crop-detail navigation.
- `lib/providers/language_provider.dart`: English/Urdu public profile labels.

## Verification

- Combined run: **125 tests passed**, covering the 16 new public-profile tests
  plus marketplace, favourites, reviews, order/inquiry synchronization, buyer
  inquiry history, sessions, crop editing/deletion/integrity, inquiry acceptance,
  authentication errors and token storage.
- Final public-profile rerun: **16/16 passed**.
- Targeted analysis of the new feature files/tests: **no issues found**.
- Full `flutter analyze --no-pub`: **0 errors, 5 existing warnings, 141 infos**
  (146 existing diagnostics; exit 1). No new feature diagnostics.
- `git diff --check`: passed.
- Public-profile coverage: contract parsing and actual user IDs, authenticated
  paths, unavailable-profile gating, independent section failures, duplicate
  pagination protection/deduplication/retry, late responses after disposal,
  member-since year, counts, crop drilldown/return refresh, review replies and
  pagination, readable 404/retry, null metadata, empty results, loading, invalid
  farmer IDs and locale preservation across routes.
- New profile/crop-detail/reviews flow passes a 320 px Urdu widget test. The real
  buyer-scoped dashboard-to-detail-to-profile route passes at 800 px.
- Tests use isolated HTTP fixtures matching the documented backend contract.
  No production records were fetched or changed.

## Deployment and limits

Requires deployment of the already-implemented Django public-profile endpoints
and existing crop/review schema. This frontend change adds no dependency or
migration and does not deploy the backend or change production data.

At initial UI implementation, live Flutter-to-Django testing was not run.
Subsequent isolated real-Django verification and current deployment observations
are recorded in [FARMER_PUBLIC_PROFILE_E2E.md](FARMER_PUBLIC_PROFILE_E2E.md).
Physical devices, Android/iOS builds and the entire repository test suite remain
unverified; the targeted regression suites above were run.

An exploratory 480 px Urdu dashboard check reproduced pre-existing promo-card
and bottom-navigation overflow. Those components were not changed in this task;
this remains a separate layout limitation, not a passing narrow-dashboard claim.
