# Exhibition decisions · December 2026

The mobility pilot stores a rider count and account-linked adult assignments. Child identity documents and the registration-card images are excluded. The driver and school collector must separately accept. Merchant checkout is optional and disabled by default.


The source baseline is Salone_Phone_Update_Fixed.zip. This archive was available for inspection. The team's current main branch and deployed database may have subsequent changes. Use a separate extraction directory and compare with the maintained project before integrating. Migration files 01 through 09 are the original files. The database audit covers those files and a disposable PostgreSQL instance with simulated Supabase identities. Dashboard settings, hosted data and operator credentials were outside this environment.

## Currency and money movement
A new ride quotes and records leones (NLe). Existing records retain their original unit. Currency conversion would require a source of exchange rates, a timestamped quote and reconciliation, so the exhibition build avoids it. A passenger pays the driver independently using cash, Orange Money or Afrimoney, then reports the amount. The assigned driver checks receipt before confirming. The app does not hold funds, initiate a debit, or independently verify a transfer. Demonstrate the reporting flow with designated test accounts. Never enter a wallet PIN into the app. A future merchant checkout would be a separate project requiring merchant onboarding, server-side integration and reconciliation. Orange's service overview is at https://developer.orange.com/apis/om-webpay/.

## Privacy and operations
Location sharing starts after a foreground explanation and affirmative action. Existing trip-participant checks still apply. The current consent is per sharing session. The app has no durable consent ledger. The JSON account export can be saved through the Android document picker or copied to a private destination. An export can contain contact information and trip details. The account operations derive identity from the authenticated session. Owners retain the right to export while suspended. Destructive deletion requires a recent sign-in and the exact confirmation word DELETE.

Deleting a profile with shared history can cascade into other people's records under the original schema. The upgrade queues those cases, suspended identities and administrators for review. A staffed exhibition desk is assumed. Before allowing registrations, designate a real contact, publish response times and a retention schedule, and test a complete reviewed closure. No automatic deadline or legal compliance certification is claimed.

## Exhibition measurements
The benchmark uses synthetic identities and a loopback database. A successful database burst does not establish the hosted plan's capacity, end-to-end latency, mobile battery performance or Android frame rate. Household internet, Supabase service settings, map providers and the number of simultaneously active drivers all affect the experience.
