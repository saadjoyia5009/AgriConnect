# Farmer Public Profile: deployment and isolated verification

## Live deployment observation (2026-12-29 UTC)

Read-only, unauthenticated GET requests against the configured backend,
`https://agriconnect-backend-4ntm.onrender.com`, returned:

| Path | Result |
| --- | --- |
| `/api/farmers/2147483647/` | 404, HTML Not Found |
| `/api/farmers/2147483647/crops/` | 404, HTML Not Found |
| `/api/farmers/2147483647/reviews/` | 401, JSON authentication-required error |

The new views require authentication before target lookup; a deployed route
would return JSON 401 for these requests, as the existing reviews route does.
The observed production service does not expose the new routes. Render access
became available afterward and independently confirmed the deployment gap below.

The local backend HEAD is `5dbb548`. The public-profile implementation remains
uncommitted: `accounts/urls.py` is modified; `accounts/public_farmer.py`,
`accounts/public_locations.py`, `accounts/test_public_farmer.py`, and
`FARMER_PROFILE_API.md` are untracked. Local worktree status alone does not prove
which code is deployed; the HTTP observations above are the live evidence.

### Render confirmation

Read-only inspection in the previously approved **My Workspace** confirmed:

- Service: [AgriConnect-Backend](https://dashboard.render.com/web/srv-d92oqhmh2hms73ckelmg),
  not suspended, Python web service, `main` branch.
- Latest deployment `dep-dcpr8t0m7kps73ba5k1g` is **live**, completed
  **2026-12-29 13:25:11 UTC**, commit
  `5dbb548890ffd6cd9a6fd078da3ef3a99cd3f81e`.
- Inspection of that exact Git tree confirms it contains neither
  `accounts/public_farmer.py` nor `accounts/public_locations.py`, and its
  `accounts/urls.py` does not register the new public-profile/crops routes.
- Auto-deploy is enabled on commits to `main`. Build command is `./build.sh`;
  startup command is `python manage.py migrate && gunicorn core.wsgi:application`.
- Service logs record **`Applying inquiries.0005_order_reviews... OK`** at
  **2026-12-29 10:27:59 UTC**. Subsequent startups, including the latest queried
  startup at **18:00:40 UTC**, report **`No migrations to apply.`**

This verifies deployed code identity and recorded migration success. It is not
a direct inspection of production database tables or migration-history rows.
No production credentials or environment-variable values were requested.

No deploy, push, production migration, account creation, authenticated production
request or production record mutation was performed.

## Reproduce isolated verification

From the Flutter project, using installed backend dependencies, Flutter and
PostgreSQL 17 tools:

```sh
python3 tool/verify_farmer_public_profile.py \
  --backend /Users/muhammadsaad/Desktop/AgriConnect-Backend
```

Use `--pg-bin` for a different installed PostgreSQL binary directory.
The runner creates a fresh socket-only PostgreSQL cluster in a private temporary
directory. It overrides all database connection settings, asserts the isolated
database name/socket, disables external service keys, and uses local email/media
storage. It runs Django checks/tests and applies migrations to the disposable
database only. Credentials are randomly generated and stored in a temporary
0600 manifest; credentials/tokens are not printed.

The live test is opt-in via `FARMER_E2E_FIXTURE`, supplied by this runner. Ordinary
Flutter test discovery skips it. It accepts only a loopback HTTP server that
returns the runner's isolation marker. A test transport redirects application
API calls to that server without changing `ApiConfig`. Real Django routes,
serializers, authentication, PostgreSQL queries and HTTP responses are used;
API responses and application providers are not mocked.

Both English and Urdu cases exercise:

- Actual local login, token saving, startup session restoration and buyer route.
- Dashboard → crop detail → farmer profile using user ID, deliberately different
  from profile ID.
- Public name, safe city, member-since year, 22 active crops, 23 completed orders
  and 21 visible reviews; rating average excludes a hidden review.
- Crop and review pagination beyond the first 20 rows; draft/sold-out crops and
  hidden reviews excluded.
- Crop drilldown and return refresh; existing farmer replies.
- App-widget restart with saved tokens, locale and RTL preservation.
- Suspended target's real 404 without child requests; empty profile and private
  full-address suppression; localized missing-location and empty states.
- Actual local logout/revocation and local credential clearing.

The runner compares every crop, inquiry, order and review row before/after the
read-only flow. It stops the server and removes its temporary database and
credential files on completion/failure.

## Results

- Isolated Django system check: no issues.
- Migration consistency (`makemigrations --check --dry-run`): no changes.
- Django public-profile, marketplace and review regression suites: **57 passed**.
- Flutter widget-to-real-Django flow: **2 passed** (English and Urdu).
- Without an explicit isolated fixture: **2 skipped**, with no server required.
- Full crop/inquiry/order/review row snapshots: unchanged after both flows.
- Existing relevant Flutter regression suites: **125 passed**, covering public
  profiles, marketplace, favourites, reviews, order/inquiry synchronization,
  buyer history, sessions, crop editing/deletion/integrity, inquiry acceptance,
  authentication errors and secure storage.
- Targeted analysis of feature files and both profile test files: no issues.
- Full `flutter analyze --no-pub`: **0 errors, 5 existing warnings, 141 infos**
  (exit 1; the repository-wide analyzer is not fully clean).
- `git diff --check`: passed.
- Disposable server, PostgreSQL cluster and credential files: cleaned up.

Initial live-test attempts exposed test-harness async timing, Google Fonts,
localized back-control selection and HTTP idle-timer cleanup issues. These were
resolved in the test harness; the final run above passed without application or
backend source changes.

## Scope and limits

This is a Flutter widget-to-live-local-Django test, not a physical-device test.
Secure-storage/preferences platform channels are emulated, and the SDK widget
font substitutes for runtime Google Fonts. Consequently it verifies API/UI
behavior and localized text/direction, not native keychain persistence, exact
font rendering, photo delivery, APK/iOS packaging or production performance.
API failures/retry, duplicate pagination and disposal handling also remain
covered by the existing focused Flutter regression suite.

This read-only feature adds no migration. Deployment needs the new backend
source/routes plus the existing crop/order/review schema, including the review
table. Render logs confirm the review migration succeeded and no migrations
were pending for the deployed code at the latest queried startup. Production
schema/migration-history rows were not queried or changed; isolated migration
success and service logs do not substitute for a direct schema audit.

Files changed in this verification task:

- Added `tool/verify_farmer_public_profile.py`.
- Added `test/e2e/farmer_public_profile_live_test.dart`.
- Added `docs/FARMER_PUBLIC_PROFILE_E2E.md`.
- Updated `docs/FARMER_PUBLIC_PROFILE_UI.md` to link the subsequent results.

Existing feature/UI/backend code was preserved. Neither the full Django suite
nor the full Flutter test suite was rerun in this verification task; only the
relevant suites listed above were executed.

**Status: local end-to-end verification passed; production deployment pending.**
