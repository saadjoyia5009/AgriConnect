# Reviews and ratings UI

Frontend implementation is complete and regression-tested against the supplied API contract and the local backend review serializers/views. Live deployed API and device verification have not been performed.

## Behavior

- Completed buyer orders check `GET /orders/{id}/review/` before offering **Rate Farmer**. A missing review (404) enables creation; loading, permission, transport, and other failures do not. Confirming receipt exposes the review section immediately without changing order/inquiry synchronization.
- The rating sheet supports 1–5 stars, optional comments, the 500-character limit, validation, loading, success/error feedback, and duplicate-submit protection. The Unicode validation also respects Django's code-point length limit.
- Authors can edit their existing reviews. PATCH sends only intentionally changed `rating`/`comment`; identities, moderation, replies, and timestamps never enter buyer update payloads. Duplicate-create errors reload the existing review after the form is dismissed.
- Hidden reviews remain visible and marked as hidden to order participants; editing and replying preserve the server's moderation flag.
- Farmer profiles and crop details display the server's `avg_rating` and `rating_count`, including the unrated state. Ratings represent the farmer, not individual crops. Read-only summary fields are preserved by models but excluded from crop writes.
- Tapping a summary opens the reviews list. It supports load-more pagination, pull-to-refresh, loading, empty/error states, retry, and duplicate-page suppression. Page numbers are requested from the existing API origin; pagination links never receive credentials directly.
- Farmers can view their own visible reviews and reply, including clearing an existing reply with an empty string. Own-profile navigation uses the authenticated farmer **user ID**, not the profile-record ID. Hidden reviews can be replied to from the related order detail.
- Successful mutations adopt the server response and reload relevant review data. Returning from the list refreshes the farmer profile and updates the crop-detail rating summary.
- New labels and known business errors support English/Urdu. Unknown backend validation details are retained with localized context. Buyer language and RTL are explicitly preserved across pushed routes and bottom sheets. Narrow screens with keyboard insets are covered.
- All review requests use `ApiService` with `auth: true`, preserving existing JWT refresh/session handling. API URLs and contracts were not changed. No admin moderation screen was added; moderation remains backend-controlled.

## Files changed

Models:
- `lib/models/review_model.dart` (new)
- `lib/models/crop_model.dart`
- `lib/models/user_profile_model.dart`

Service and providers:
- `lib/services/review_service.dart` (new)
- `lib/providers/review_provider.dart` (new, screen-owned state)
- `lib/providers/language_provider.dart`

Screens and widgets:
- `lib/screens/orders/order_detail_screen.dart`
- `lib/screens/farmer/farmer_profile_screen.dart`
- `lib/screens/buyer/buyer_crop_detail_screen.dart`
- `lib/screens/reviews/farmer_reviews_screen.dart` (new)
- `lib/widgets/reviews/order_review_section.dart` (new)
- `lib/widgets/reviews/review_editor_sheet.dart` (new)
- `lib/widgets/reviews/review_widgets.dart` (new)

Tests and documentation:
- `test/reviews_test.dart` (new)
- `test/order_inquiry_sync_test.dart` (completion-to-rating regression)
- `docs/REVIEWS_RATINGS_UI.md` (this report)

## Verification

- Broad regression run: **110 passed**, covering reviews plus existing authentication, sessions, crops, deletion/integrity, order/inquiry synchronization, favourites, and admin support/report tests.
- After adding boundary/layout coverage and correcting the Urdu action-button overflow, final `flutter test --no-pub -r expanded test/reviews_test.dart test/order_inquiry_sync_test.dart`: **24 passed** (17 review tests, 7 order/inquiry tests). These overlap the broad run; they are not 134 distinct tests.
- Targeted analysis of the new review model/service/provider/screens/widgets and affected tests: **no issues**.
- Full `flutter analyze --no-pub`: **0 errors, 5 existing warnings, 141 existing informational notices**; exit status 1. Existing warnings are in farmer dashboard/weather and farmer overview/crop-card widgets. The existing crop-detail opacity deprecations were not altered.
- `git diff --check`: passed.

The automated HTTP tests use fixtures matching the real contract. They do not create production accounts, reviews, notifications, or other records. Backend tests, backend deployment/migrations, live end-to-end authentication/review submission, and physical-device testing were not run for this frontend task.

## Deployment dependency

The backend review code and `inquiries.0005_order_reviews` must already be deployed/applied before enabling the new UI. Follow the supplied backup, migration-plan, and isolated-restore procedure; do not fake migrations or reverse a populated review table. No Django files or production data were changed in this task. Publish the Flutter update after that backend prerequisite is satisfied.
