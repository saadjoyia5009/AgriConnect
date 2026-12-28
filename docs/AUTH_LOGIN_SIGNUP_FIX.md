# Login and signup investigation — 28 December 2026

Status: local fixes verified; Render connected and inspected; production endpoints reached after wake-up. New code deployment and full live authentication verification remain pending.

## Confirmed findings

Credential-free `POST {}` probes to the configured production `/api/login/` and `/api/register/` both returned HTTP 429, plain-text `Too Many Requests`, and `x-render-routing: hibernate-rate-limited`, without `Retry-After`. Login was observed at 08:31:11 UTC (Render request ID `f64f4e89-0370-4f19`); registration at 08:33:39 UTC (`81dfdd3d-90e4-4d96`). These responses identify a Render routing rejection before Django; no account was created and no credentials were submitted.

Render was subsequently connected and the user confirmed the intended workspace. The service is on the Free plan, not suspended, with no suspenders or maintenance mode. Its latest deployment is live at commit `a24308094883eed54ef69249ea61151d6298194e` (03:11:06 UTC). Logs show a clean shutdown at 03:26:06 UTC, consistent with Free-plan idle spin-down, without crash/error events. A later GET woke the service and reached Django. The exact platform rule that produced the earlier hibernation 429 remains unconfirmed; neither exhausted quota nor billing suspension is established. Clearing Django counters would not resolve a Render routing response. [Render documents service/free-instance limitations](https://render.com/docs/free).

Local Django settings contained no `DEFAULT_THROTTLE_CLASSES`, `DEFAULT_THROTTLE_RATES`, or login-specific throttle. Its existing password-change and database-backed OTP limits were separate. Render confirms that the live commit matches the inspected local baseline; the new authentication changes remain uncommitted and undeployed. Direct environment-variable names are visible, but values and linked-group configuration were not read. No evidence connects the observed 429 to previous JWT changes: Flutter sends public login/signup requests through the raw HTTP client, bypassing the session refresh/retry client. Provider rebuilds do not submit requests; however, missing synchronous guards allowed a rapid second tap before rebuild.

The current signup payload matches the backend's actual field names: `username`, `email`, `password`, `password2`, `role`, `phone`, `address`. Phone/address are optional in the API; their existing UI requirements are preserved. Registration returns 201 with `requires_email_verification`, `verification_email_sent`, and `data`, without tokens. OTP activation remains mandatory before password login.

Additional confirmed defects: Flutter discarded all but the first validation error; signup silently trimmed passwords in both Flutter and DRF; DRF signup did not invoke the configured Django password validators. The user's earlier individual signup validation errors cannot be reconstructed from the currently blocked production endpoint.

## Changes

Flutter files:

- `lib/providers/auth_provider.dart`: reject duplicate password login, signup, and Google login operations synchronously.
- `lib/screens/auth/login_screen.dart`: guard repeated callbacks and replace queued error snackbars.
- `lib/screens/auth/signup_screen.dart`: preserve password whitespace, guard submission, display scrollable multiline errors using the existing snackbar style.
- `lib/services/api_service.dart`: retain all DRF field/list errors, label multiple fields, suppress raw HTML, and show retry guidance for both Django JSON and Render plaintext 429 responses. Numeric `Retry-After` is respected; missing/unsupported values get general retry guidance. No automatic authentication retries added.
- `lib/services/auth_service.dart`: preserve API messages for password/Google failures and use safe transport-error messages.
- `test/authentication_errors_test.dart`: new login, duplicate submission, error presentation, and Google contract regressions.
- `test/registration_error_test.dart`: expanded validation/429, exact-password, duplicate submission, and retry-to-OTP coverage.
- `docs/AUTH_LOGIN_SIGNUP_FIX.md`: this report.

Backend files (under `/Users/muhammadsaad/Desktop/AgriConnect-Backend`):

- `accounts/serializers.py`: preserve password whitespace and apply configured Django length/common/numeric/similarity validators against prospective user details; confirmation, email uniqueness, and public-role restrictions remain.
- `accounts/models.py`, `accounts/migrations/0008_login_rate_limit.py`: additive `LoginRateLimit` counter table; hashed identifiers, no raw credentials/email/IP stored.
- `accounts/throttling.py`: atomic PostgreSQL counters shared across workers. Password login: 10 requests per normalized account per 15 minutes; password and Google login share 100 requests per client IP per 15 minutes. Rejected attempts do not extend windows. Emits standard 429 and `Retry-After`. Account budget spans IP changes; Google tokens never become throttle identifiers.
- `accounts/views.py`: attach throttles only to password/Google login.
- `accounts/verification.py`: retain existing OTP budgets; use the same explicitly configured proxy identity and provide `Retry-After`.
- `core/settings.py`: login-only rates and `AUTH_TRUSTED_PROXY_HOPS` (default zero, ignoring untrusted forwarded headers).
- `accounts/test_authentication.py`: validation, OTP/password integrity, throttle expiry/isolation, proxy identity, Google throttling, and concurrent request tests.

JWT/session storage, primary-admin authorization, existing OTP security, and unrelated features are unchanged. Pre-existing uncommitted favourites work was preserved.

## Verification

- Django system check and `makemigrations --dry-run --check accounts`: passed; no missing model migrations.
- Django: **54 tests passed** across `accounts.test_authentication`, `accounts.test_registration`, `accounts.test_email_integrity`, `accounts.test_sessions`, `accounts.test_password_change`, and `accounts.tests`.
- Tests used a new temporary, socket-only PostgreSQL cluster with isolated database settings and mocked mail/Google providers. The cluster was stopped after testing. No production database or live email was used.
- Flutter: **97 tests passed** across authentication errors, registration errors, email verification, session lifecycle, token storage, password change, crop service/deletion/integrity, inquiry acceptance/history, order synchronization, favourites, admin support/reports.
- Targeted `flutter analyze --no-pub` on all seven changed Dart files: **no issues**.
- Full `flutter analyze --no-pub`: **146 existing unrelated diagnostics** (5 warnings, 141 info, no errors); exit 1. No unrelated cleanup performed.
- Both repositories: `git diff --check` passed.

## Deployment and remaining verification

1. Render inspection completed for [AgriConnect-Backend](https://dashboard.render.com/web/srv-d92oqhmh2hms73ckelmg). The service woke on a GET request; at 08:50:19 UTC, empty login and registration POSTs both returned expected Django HTTP 400 field validation, not 429. If the hibernation rejection recurs, escalate the recorded request IDs to Render support or evaluate an always-on compute plan (no paid change is authorized here). Service state does not indicate a user/billing suspension, so `resume_service` is not an applicable fix. No restart, deployment, paid-plan change, or production configuration mutation was performed.
2. Deploy the eight backend authentication files and apply `python manage.py migrate` including `accounts.0008_login_rate_limit` before routing requests to the new code. Render auto-deploys `main`; its existing build and start commands already run migrations (`./build.sh`; `python manage.py migrate && gunicorn core.wsgi:application`). This only adds a counter table; it does not alter user credentials or production records.
3. Verify the actual trusted proxy chain and set `AUTH_TRUSTED_PROXY_HOPS` accordingly. Never guess the count or blindly use the leftmost `X-Forwarded-For`. Ensure direct access cannot bypass the trusted proxy. Leaving zero behind a proxy groups requests under that proxy IP; this must be reviewed before deployment. Check two genuinely different client connections and spoofed-prefix resistance without logging credentials. [Render networking context](https://render.com/articles/how-render-handles-ddos-attacks); [DRF proxy and concurrency guidance](https://www.django-rest-framework.org/api-guide/throttling/).
4. Publish the Flutter update. No new Flutter package or API field/URL changes are required.
5. Verify password login and each role's navigation, Google login, registration, real Brevo email delivery, OTP activation, duplicate email, and retry messaging on the deployed app using explicitly designated test accounts. Do not load-test production auth. Device Google sign-in and live OTP delivery are not proven by mocked tests.

Expired database counter rows can be pruned by normal scheduled maintenance once older than their 15-minute window; no counter cleanup or production data changes were run here. Throttles reduce abuse but do not replace platform protection. Existing accounts registered with trimmed passwords retain their original hashes; this fix does not rewrite credentials.


## Connected Render follow-up

The confirmed service URL exactly matches Flutter's configuration. `BREVO_API_KEY`, `PRIMARY_ADMIN_EMAIL`, `DATABASE_URL`, and `SECRET_KEY` are present as direct environment-variable names; this does not establish correct values or delivery. `GOOGLE_CLIENT_ID` is not a direct variable, but the current backend default matches Flutter's existing Google client ID. `AUTH_TRUSTED_PROXY_HOPS` is not a direct variable and the new setting is not deployed. No secrets were displayed or copied.

Request/error-log queries found no corresponding application-side 429 or crash entries; metrics returned no samples. Startup logs confirm Gunicorn bound to `0.0.0.0:10000`, then exited cleanly at the idle interval. Do not interpret the deployment's `live` state as proof that a sleeping Free service is currently serving authentication requests.

Follow-up probes from this machine encountered hostname resolution failure while `render.com` resolved. Google Public DNS returned successful records for the configured backend hostname, so public DNS deletion is not established. Reachability from the user's affected device/network still requires confirmation. A TLS request using the hostname's freshly resolved public IP then woke the service: logs show startup at 08:49:25 UTC, no pending migrations, and Gunicorn ready at 08:49:54 UTC. GET `/api/login/` returned expected HTTP 405 at 08:50:02 UTC. Empty POSTs to `/api/login/` and `/api/register/` returned expected HTTP 400 validation at 08:50:19 UTC (Render request IDs `963b4929-2335-4e77` and `47d475e1-6967-4dfe`). This confirms current routing/validation recovery, not successful credential login, new account creation, OTP delivery, or a permanent cure for Free-plan hibernation. No DNS settings were changed and no fixed IP was added to the app.
