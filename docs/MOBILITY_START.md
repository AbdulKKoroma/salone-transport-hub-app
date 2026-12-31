# Salone Transport Hub 1.1.0 · staging installation

This package builds on the exhibition release with database scripts 01–11. Extract into a separate folder. No new mobile dependency or registration-card image is bundled.

## 1. Install the database update
Back up staging. From the extracted project folder in PowerShell run:
```powershell
Get-Content -Raw -LiteralPath ".\setup\APPLY_12_TO_18.sql" | Set-Clipboard
```
Open a new SQL Editor query in the staging project that already has 01–11. Paste and run once. The combined script commits all seven migrations together. Alternatively, migration runners can apply the numbered files individually in order. Use one installation method.

| Migration | Changes |
|---|---|
| 12_regular_rides | Private same-driver weekday arrangements, individual legs, pickup codes, timestamped events |
| 13_payment_cases | Driver disputes, admin decisions, notifications, audit and later reports of payment |
| 14_orange_checkout | Server-only merchant order reservation, reconciliation and duplicate-payment guard |
| 15_school_pilot | Guardian, school collector and driver permissions, vetting, two-stage handovers and suspension |
| 16_mobility_account_data | Account export and closure review extended to new records |
| 17_school_location | Opt-in driver-phone position, restricted read window and cleanup on closure |
| 18_agreed_fares | Price discussion, counter-offers and storage of an accepted fare before departure |

## 2. Launch
```powershell
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
$env:SUPABASE_URL = (Read-Host "Staging Supabase URL").Trim()
$env:SUPABASE_PUBLISHABLE_KEY = (Read-Host "Staging publishable key").Trim()
flutter run -d chrome --no-pub --dart-define="SUPABASE_URL=$env:SUPABASE_URL" --dart-define="SUPABASE_PUBLISHABLE_KEY=$env:SUPABASE_PUBLISHABLE_KEY"
```
For Android, substitute the last command with:
```powershell
flutter build apk --release --no-pub --dart-define="SUPABASE_URL=$env:SUPABASE_URL" --dart-define="SUPABASE_PUBLISHABLE_KEY=$env:SUPABASE_PUBLISHABLE_KEY"
```
The output is build/app/outputs/flutter-apk/app-release.apk. Local APK signing follows the existing project configuration. A public Play release needs your own signing key and internal-track registration.

## 3. Try a real multi-account workflow with test identities
- **Driver home → Earnings.** Confirmed direct payments are grouped by method. Pending reports appear separately. Merchant receipts do not imply driver payout.
- **Confirmed ride → Agree a fare.** Before starting, a passenger or driver can propose an amount. The other can counter or accept. Declining or withdrawing leaves the existing fare intact.
- **Driver → My trips → Payment not received.** Report a missing direct payment. Open **Admin dashboard → Payment cases**, inspect the reason and record an independent decision. Both participants receive an in-app update.
- **Passenger → History & payments → completed ride → Book this driver again.** Set weekday dates and two departure times. The same driver accepts from **Regular rides**. The app creates outward and return legs for one to four weeks.
- **School pilot.** Use adult test accounts for guardian, verified driver, school collector and admin. First complete an ordinary ride with this driver. In **Admin → Drivers → Review school-run eligibility**, inspect the stated evidence and record the checked vehicle. From the completed ride the guardian selects **Book this driver again → School-run pilot**, identifies the collector by username, selects the child count and gives consent. The driver accepts in Regular rides and the collector accepts in **Regular rides → School handovers**. Each adult uses a separate session.
- On a scheduled weekday, inside the service window (30 minutes before departure through three hours after), the driver records arrival. The guardian gives the driver a morning pickup code in person. At school, the school collector gives the drop-off code. The roles reverse on the return. Watch both timestamps and call the assigned adult if a connection fails. For an immediate walkthrough, use **Regular rides → School-run walkthrough** with the two fictional children.
- **Vehicle location** shares only the driver's phone while that screen is open and the leg is eligible. **Settings → Low-data mode** suppresses trip map tiles. Test location permissions with two phones.
- **Orange Money:** Follow ORANGE_MONEY_SETUP.md before enabling merchant checkout. Direct payment reporting works without merchant credentials.

## Release limits
Use adult volunteers and fictional child details for the pilot. Admin approval records an operator's inspection; it makes no claim to government or school certification. Define safeguarding, verified adult identities, direct contact, vehicle substitution, retention and incident procedures with the participating school before transporting children. No substitute driver can take over an existing plan. Offline codes, background GPS, SMS, emergency dispatch and school-term billing are outside this release. Each school leg has its own ID and events. The ordinary ride ledger handles payments; recurring legs do not yet generate invoices. A weak connection delays events. Only the server-confirmed timeline counts.

The admin queue and personal dashboards have bounded list sizes. Use the original role workflows for ordinary trips. Plan visibility currently includes the original ride and its landmarks, which participants already know. GPS record access expires within 45 seconds of the last fix and is denied outside the service window. Completion/cancellation deletes the position. For abandoned legs schedule a periodic maintenance deletion of expired fixes, e.g. DELETE FROM public.school_vehicle_fixes WHERE observed_at < now() - interval '3 minutes', using a privileged maintenance account. Incident response and a staffed escalation queue remain release gates.

The previous 1,000/10,000-user results apply to the earlier database workload. These new workflows have separate local regression coverage; their hosted capacity has not been established.
