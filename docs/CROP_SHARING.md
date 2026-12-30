# Crop listing sharing

Active crops expose the system share sheet from the buyer crop-detail app bar
and a share icon over the farmer My Crops card image. Existing edit/delete,
favourites, farmer-profile navigation and layout remain intact. Each button
disables itself and shows progress until sharing completes or is dismissed.

`buildCropShareText` is the single English/Urdu message builder. It uses the
current route's LanguageProvider, the existing amount/date helpers, and unit
translations, including `per 40 kg`. The message contains crop name, price/unit,
available quantity/unit, safe city, valid harvest date, farmer name and an
optional app link. IDs, description, contact fields and image URLs are excluded.
Email/phone-looking farmer-name fallbacks are suppressed. Free-form locations
are never shared: only exact matches from the existing Pakistan city list are
included; otherwise the city is shown as not shared.

`AppConfig.shareLink` is empty. Configure it only with an approved public URL;
the entire link line is omitted while empty. No URL was invented.

Photo requests use a separate unauthenticated HTTP client and an 8-second
timeout. Supported nonempty JPEG/PNG/WebP/GIF responses are written to a unique
temporary directory and passed to `Share.shareXFiles` with the message and an
iPad popover origin. Download, timeout, file-storage or photo-sharing failures
fall back to text. Native sharing errors produce a localized retry message.
Temporary source files are cleaned up after the share operation. No API/session
contract or backend code was changed.

## Files and dependencies

Added:
- `lib/config/app_config.dart`
- `lib/utils/crop_share_text.dart`
- `lib/services/crop_share_service.dart`
- `lib/widgets/crop_share_button.dart`
- `test/crop_share_test.dart`
- This report.

Updated: buyer crop detail, My Crops card, language translations, `pubspec.yaml`
and `pubspec.lock`. Previous uncommitted public-profile work was preserved.

Added `share_plus ^10.1.4` (resolved 10.1.4); this version supports the existing
Flutter SDK and requested `Share.shareXFiles` API. Declared `path_provider
^2.1.5` directly, keeping its previously resolved 2.1.5 version. Existing `http`
was reused. The lockfile adds share_plus's platform interface and transitive URL
launcher platform packages; existing dependency versions were not upgraded.

No Android/iOS configuration, permission, Gradle or Podfile edits were made.
The sharing plugin supplies its Android FileProvider through manifest merging.
Flutter regenerated the tracked Linux/Windows plugin registrants/CMake lists
and macOS plugin registrant for the new dependency.

## Verification

- `flutter test --no-pub test/crop_share_test.dart`: **19 passed**. Covers English,
  Urdu, units/date/link omission, privacy, active-only controls on both surfaces,
  photo/text native-channel arguments, unauthenticated downloading, timeout and
  error fallbacks, file cleanup, duplicate taps, dismissal and readable errors.
- Full `flutter test --no-pub`: **183 passed, 2 skipped, 1 failed**. The failure
  is the unchanged legacy counter-template assertion in `test/widget_test.dart:21`
  expecting text `0`. The two opt-in live-Django tests skip without an isolated
  fixture. This is not a fully passing repository suite.
- `flutter analyze --no-pub`: **0 errors, 5 existing warnings, 141 infos**;
  exit 1. Targeted analysis of the new implementation/tests: **no issues**.
- `git diff --check`: passed.

Real-device Android/iOS share sheets, WhatsApp delivery, APK/iOS builds and exact
recipient-app handling of photo captions were not tested. Automated tests mock
HTTP/native channels and use disposable local files; they do not send messages
or change production data. No backend tests were needed or run for this change.
