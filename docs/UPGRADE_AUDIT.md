# Exhibition baseline audit

Extension audit for 119–175: see MOBILITY_AUDIT.md. The table below describes the previous baseline.


Baseline: fixed phone-update source, schema 01–09. Status describes the starting implementation, not a hosted configuration check. Evidence includes lib/screens, lib/widgets, lib/services, lib/core, platform manifests, pubspec, database and test/sql.

| ID | Idea | Baseline | Decision and evidence |
|---|---|---|---|
| 1 | Saved places | not done | Defer until per-account storage and eviction are defined. |
| 2 | History filters | partly done | Existing closed-trip chip; select status, method and request-code filtering. |
| 3 | ETA and distance | partly done | Straight-line distance exists; defer ETA without routing data. |
| 4 | Fare breakdown | already done | Request form shows seats and total; simplify currency selection. |
| 5 | Scheduling | partly done | Future pickup exists; no device reminder. |
| 6 | Repeat trip | not done | Defer until changed route prices can be reconfirmed. |
| 7 | Family link | not done | Skip public location links to keep current audience restricted. |
| 8 | Split fare | not done | Requires multi-payer ledger and reconciliation. |
| 9 | Krio | not done | Needs local translation review. |
| 10 | Large text and contrast | partly done | Remove global text clamp; test upgraded screens. |
| 11 | Driver earnings | not done | Select confirmed totals by method and period from own trips. |
| 12 | Availability toggle | not done | Needs matching and notification changes together. |
| 13 | Radius filter | not done | Incoming request coordinates are not always available. |
| 14 | Passenger ratings | not done | Requires moderation and appeal. |
| 15 | Identity document upload | not done | Excess sensitive data for exhibition scope. |
| 16 | Trip summary | partly done | Build on existing closed ride details; promote actions. |
| 17 | Driver goals | not done | Weak fit for a shared student exhibition. |
| 18 | Message templates | partly done | Phone/SMS launching exists; no templates needed now. |
| 19 | Payment dispute | not done | Defer formal settlement workflow; publish reporting guidance. |
| 20 | Payment reminders | partly done | Report/confirm inbox events exist; avoid repeat alerts. |
| 21 | Tips | not done | Would expand the recorded fare contract. |
| 22 | Promo codes | not done | No sponsor or funding model. |
| 23 | Receipt export | partly done | PDF already exists; image sharing increases disclosure. |
| 24 | Reconciliation | partly done | Admin can inspect payments; formal accounting deferred. |
| 25 | Emergency SOS | not done | Cannot promise monitored emergency response. |
| 26 | Emergency contact | not done | Avoid collecting another person's details without defined purpose. |
| 27 | Driver identity | partly done | Profile contains vehicle and plate; link already appears after assignment. |
| 28 | Report driver | partly done | Reporting data model exists; avoid adding an unattended incident channel. |
| 29 | Automatic flagging | not done | Needs review capacity and false-positive controls. |
| 30 | Trip PIN | not done | Adds a new access credential; defer. |
| 31 | Route deviation | not done | Needs validated routes and GPS reliability. |
| 32 | Analytics | partly done | Admin overview exists; avoid presenting reported payments as revenue. |
| 33 | Transaction search and CSV | partly done | Admin list exists; defer bulk personal-data export. |
| 34 | Verification queue | partly done | Approval/suspension exist; skip ID document processing. |
| 35 | Scheduled fares | not done | Pricing updates and historic quotes exist; no scheduled publication. |
| 36 | Announcements | not done | Avoid broadcast spam without moderation. |
| 37 | Complaints | partly done | Fare report inbox exists; payment dispute triage is separate work. |
| 38 | Support role | not done | Needs separate permission model. |
| 39 | FCM push | not done | Needs provider credentials and consent; retain inbox. |
| 40 | Realtime | partly done | Private GPS subscription exists with polling; test deployed delivery separately. |
| 41 | Offline recovery | partly done | Preserves boards on fetch failure; avoid silently replaying payment writes. |
| 42 | Auth lifecycle | partly done | Email/password and session restoration exist; provider email recovery needs configured redirects. |
| 43 | Social buttons | already done | Connected login already hides simulated OAuth; preserve. |
| 44 | Ride creation throttling | not done | Select database enforcement on authenticated inserts. |
| 45 | SQL CI and cleanup | partly done | Regression SQL exists; retain old rows and enum compatibility. |
| 46 | Demo mode | partly done | Seeded demo exists without Supabase configuration; visibly label it. |
| 47 | Walkthrough | not done | Skip startup friction; favour contextual help. |
| 48 | Shared map | partly done | Both markers exist; peer delivery still needs two-device evidence. |
| 49 | Progress and receipt | partly done | Select accessible trip progress; preserve PDF. |
| 50 | Public landing page | not done | Needs approved public hosting and content owner. |
| 51 | Admin MFA | not done | Needs provider enrollment and coordinated enforcement across all staff endpoints. |
| 52 | Biometric lock | not done | Device capability and recovery paths needed. |
| 53 | Session management | partly done | Local sign out exists; verified device revocation needs separate work. |
| 54 | Auth attempt limits | partly done | Hosted service configuration unavailable in source. |
| 55 | Token storage and keys | partly done | Publishable key via build defines; rotation requires project owner. |
| 56 | RLS tests | partly done | 09 covers selected cases; extend tests for new boundaries. |
| 57 | RPC validation | partly done | Existing assignment and amount checks; select ride insert guard and privacy RPC scope. |
| 58 | Deletion/export/location notice | not done | Select truthful account controls and informed sharing. |
| 59 | Restrict phone numbers | already done | 09 limits board phone to active assigned riders; preserve. |
| 60 | Audit integrity | partly done | Restricted audit writes exist; no tamper-evidence guarantee. |
| 61 | Theme | partly done | Manual light/dark exists; system-following deferred. |
| 62 | Design system | partly done | Shared palette/widgets exist; document exhibition conventions. |
| 63 | Responsive layout | partly done | ResponsiveBody already exists; reuse for legal and privacy screens. |
| 64 | Skeletons | not done | Skip decorative placeholders; keep progress semantics. |
| 65 | Empty states | partly done | Select role-specific next steps. |
| 66 | Micro-animations | partly done | Select reduced-motion progress transitions. |
| 67 | Status icons | partly done | Select consistent textual progress semantics. |
| 68 | Role homes | partly done | Prefer improvements on actual trip screen over a dashboard rewrite. |
| 69 | Receipt verification | partly done | Confirmed IDs and PDF exist; skip public QR exposing trips. |
| 70 | Accessibility | partly done | Select large text, semantic status and adaptive controls. |
| 71 | Privacy notice | not done | Select linked data-use screen. |
| 72 | Terms | not done | Select exhibition participation terms. |
| 73 | Payment policy | not done | Select payment and disagreement guidance. |
| 74 | Consent | partly done | Per-trip sharing action exists; add explicit purpose dialog; defer server consent ledger. |
| 75 | Permission minimisation | partly done | Foreground GPS permissions exist; review native declarations. |
| 76 | Transparent costs | partly done | Select NLe-only new bookings and preserve old receipts. |
| 77 | Honest mode wording | partly done | Correct connected/demo wording and receipts. |
| 78 | Deletion explanation | not done | Select explicit dependency and history handling. |
| 79 | About | partly done | Replace outdated version and add licences/team. |
| 80 | Driver age gate | not done | Needs operator eligibility decision and verification. |
| 81 | Notification preferences | not done | Keep essential transaction notices; optional notifications deferred. |
| 82 | Attribution | partly done | Map attribution exists; expose bundled package licences. |
| 83 | Definer/RLS review | partly done | Selected targeted role/grant review and normal authorization tests. |
| 84 | Secret PIN quality | not applicable | No trip PIN or new code credential selected. |
| 85 | Login/code throttling | partly done | Provider controls outside repo; avoid client-IP assumptions. |
| 86 | Realtime isolation | partly done | Policy exists and SQL reads are testable; hosted WebSocket test outstanding. |
| 87 | Identity normalization | partly done | Username check and normalisation exist; federation deferred. |
| 88 | Session review | partly done | User UUID guards existing sync; review sign-out handling. |
| 89 | Secret/dependency scan | partly done | Inventory manifests and source; Git history excluded by instruction. |
| 90 | Load measurement | not done | Select isolated PostgreSQL workload; report scope and failures. |
| 91 | Pagination | partly done | Some RPCs have fixed limits; defer cursor changes across clients. |
| 92 | Fare cache | partly done | In-memory catalogue exists; avoid disk persistence of rider data. |
| 93 | Quota/pooling | not done | Deployment-specific limits require staging access. |
| 94 | Adaptive refresh | partly done | Select slower idle reads and active-trip polling fallback. |
| 95 | Operational recovery | not done | Hosted backup verification needs staging project and restore privileges. |
| 96 | Photo storage migration | not done | Legacy base64 exists; migration requires bucket policy and backfill. |
| 97 | Hold confirmation | partly done | Existing confirmation dialogs support keyboard and touch; retain them. |
| 98 | Payment success checkmark | not done | No optimistic success animation for financial records. |
| 99 | Fare odometer | not done | Changing digits can obscure fare verification. |
| 100 | Sliding navigation | not done | No workflow benefit over existing tabs. |
| 101 | Crossfade skeletons | not done | Avoid extra paint during weak-network recovery. |
| 102 | Expanding dialog | not done | Use standard accessible dialogs. |
| 103 | Expanding search and switches | partly done | Existing place picker and theme controls suffice. |
| 104 | Theme wipe | not done | Full-screen repaint undesirable. |
| 105 | Stacked toasts | not done | Avoid covering trip controls. |
| 106 | Animated stars and avatars | partly done | Rating controls exist; decorative motion deferred. |
| 107 | Motion budget | partly done | Select short transitions and reduced-motion override; hardware timing pending. |
| 108 | Primary action placement | partly done | Select top-of-card actions when applicable. |
| 109 | Input labels | partly done | Use visible labels on new search/confirmation fields. |
| 110 | Actionable errors | partly done | Select retry guidance for account actions. |
| 111 | State retention | partly done | Select persistent history filters and scroll key across live refresh. |
| 112 | Step indicator | partly done | Select progress throughout the active ride. |
| 113 | Selected states | partly done | Retain checked methods and explicit filters. |
| 114 | Destructive action separation | partly done | Select dedicated deletion confirmation. |
| 115 | Instructional empty states | partly done | Select matched role, history and filter messages. |
| 116 | Disabled actions | partly done | Explain pending payment and temporary waits in flow. |
| 117 | Tablet line length | partly done | Reuse bounded content width. |
| 118 | Settings grouping | partly done | Select privacy, account and support sections. |
