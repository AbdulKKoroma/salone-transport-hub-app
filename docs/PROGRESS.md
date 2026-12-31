# Release handoff

Current mobility progress and measured checks are in MOBILITY_VERIFICATION.md. Older phase counts below are historical.

Completed: baseline source audit, 118 decisions, 26 scoped selections, migrations 10 and 11, Flutter client revisions and regression fixtures. All three local SQL regression scripts passed. Database burst results are recorded in UPGRADE_SUMMARY.md.
Pending release verification: hosted Auth account closure, the manual shared-history review path, two-phone location delivery, Android APK build, on-device accessibility and hosted capacity. The source delivery can be tested without changing the team's original checkout.

## Verified checks
| Build snapshot | Flutter tests | Analyzer |
|---|---:|---|
| Phase 1 | 12 passed | Informational findings |
| Phase 2 | 14 passed | Informational findings |
| Integrated release | 18 passed | No issues found |

Flutter 3.44.4 and Dart 3.12.2 were used on Linux. The Android export test checks the Flutter platform-channel contract. The native file picker, APK installation, Android back gestures and wallet handoff still need handset checks. The payment flow provides instructions to use a wallet separately. No automatic wallet launch is claimed.

Benchmark plan inspection on the seeded local database returned one passenger board in 57.289 ms and one inbox in 1.946 ms after database restart. A recent-notification lookup used notifications_recent_idx with three shared buffer hits and 0.036 ms execution. These are single queries. Burst timings in the summary include pool wait.
