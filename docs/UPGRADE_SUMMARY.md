# Salone Transport Hub · exhibition upgrade

Current release 1.1.0: see MOBILITY_START.md for implementation, database order, device setup and acceptance. ORANGE_MONEY_SETUP.md lists merchant credentials and deployment requirements.


## What a visitor can do
Open **Settings → Privacy, terms and account controls** to read the location, payment and account notices, save personal records as JSON on Android or copy the export, or request deletion. The privacy notice is also linked from About. New ride requests use leones. The existing payment page records an external cash or mobile-money payment for driver confirmation, and the existing receipt remains associated with the trip.

In trip history, search by request code, route or payment method, then narrow by trip status. Drivers can open Earnings to see confirmed payments for today or the last seven calendar days, grouped by method and currency. Trip actions appear higher in the ride view. The connected trip view polls more slowly when idle and reuses recent fare results. The step indicator uses a short transition, honours reduced motion and switches to readable step text at larger font sizes. Default back navigation remains available on pushed pages.

## Installation order
1. Extract the full source into a new folder. Compare it with the team's current working copy before copying over local work.
2. Use a disposable Supabase staging project first. For an existing phone-update database with migrations 01–09, run **database/10_account_privacy.sql**, then **database/11_booking_limits.sql** once, in order. For an empty staging database install the numbered baseline first. Keep your existing production data backed up.
3. In the extracted Flutter folder run the following PowerShell commands. Set the two environment values to your staging project's URL and publishable key before running the build. Supply the plain URL.
```powershell
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --release --no-pub --dart-define="SUPABASE_URL=$env:SUPABASE_URL" --dart-define="SUPABASE_PUBLISHABLE_KEY=$env:SUPABASE_PUBLISHABLE_KEY"
```
The release APK belongs in build/app/outputs/flutter-apk/app-release.apk. This delivery contains source. No Android release build or handset test was performed in this environment.

## Operator actions before visitors register
- Provide an actual privacy/support contact in the notices and ensure the exhibition desk can receive requests. Review the wording and retention rules with the university.
- Review pending rows in public.account_closure_requests with a privileged operator account. Verify the owner through an authenticated support workflow. For shared records, establish and test anonymisation and receipt retention before fulfilling a request. A queued request needs follow-up.
- Check the project's Auth settings, session duration and allowed redirect URLs. Test export, recent sign-in and deletion on disposable hosted accounts. Social providers require their own configuration. No new bucket, Firebase setup, payment API key or email template is required by migrations 10–11.
- On two phones verify an assigned ride, opt-in location sharing, stop sharing, payment reporting, driver confirmation and receipt retrieval. On a third account confirm isolation. Try a small display, 200% text, reduced motion and a slow network. Test admin suspension against an active trip.
- A new Flutter build must use the matching database. Older clients attempting to book in foreign currencies will receive the booking validation error after migration 11.

## Measured database capacity
PostgreSQL 16.2 on loopback, 24 pooled connections, 10,000 synthetic accounts and 5,000 assigned rides. Each simulated user read its trip board and inbox. Every tenth user also submitted a location fix. Times include waiting for the pool. Each user acted once per burst.

| Concurrent tasks | Completed | Total duration | Median | p95 | p99 |
|---:|---:|---:|---:|---:|---:|
| 200 | 200 | 0.277 s | 0.176 s | 0.271 s | 0.277 s |
| 1,000 | 1,000 | 0.982 s | 0.509 s | 0.936 s | 0.978 s |
| 10,000 | 10,000 | 9.751 s | 4.938 s | 9.262 s | 9.662 s |

A two-second p95 target was met at 1,000 and missed at 10,000 for this workload. The test excluded mobile networking, Auth, PostgREST, Realtime sockets, booking fan-out, sustained traffic and reconnect storms. Hosted capacity remains unverified. Before announcing an attendance limit, repeat a staged rehearsal on the intended service plan and devices.

## Scope and regressions
The audit lists the baseline and decision for all 118 ideas. The plan selects 26, with compound items scoped to the work described. Merchant processing would change the app's payment contract. Public family links would broaden location exposure. SOS dispatch needs a staffed response service. Full offline writes, background tracking, automated dispute resolution and biometric or administrator MFA require separate implementation and verification. Earlier receipts continue to use their recorded units.

New database tests are test/sql/10_account_privacy.sql and test/sql/11_booking_limits.sql. Both passed alongside the existing 09 journey regression on local PostgreSQL with test Auth identities. The reproducible workload is test/load/local_burst.py. New Flutter tests cover privacy notices and export UI, history and earnings calculations, progress and reduced-motion behaviour. See PROGRESS.md for actual execution results and release gates.

**Final local result:** 18 Flutter tests passed and the analyzer reported no issues. The Android export channel was exercised with a mock document picker. Phase results and query-plan measurements are in PROGRESS.md. No live-money transfers were made.
