# Access and trust review

Mobility regressions cover outsider denial, wrong-adult codes, duplicate handovers, account suspension, closure of the GPS window, stale fare offers, disputed-payment state and duplicate merchant settlement. Classify provider settlement separately from driver earnings. Merchant callbacks require a provider token lookup followed by an independent status query.


| Concern | Evidence and remaining work |
|---|---|
| Reading another person's account export | The RPC accepts no target ID and resolves the signed-in profile. Regression 10 checks the returned account and anonymous execution grants. The export includes shared trip information visible to the owner. |
| Erasing another user's account or shared receipts | Closure uses the signed-in identity, a recent Auth authentication-method timestamp, explicit confirmation and a locked profile row. Shared-history cases go to review. Regression 10 covers missing authentication freshness, confirmation, queue visibility, repeated requests and isolated deletion. Hosted Auth integration still needs a disposable-account test. |
| Reading or editing someone else's closure request | RLS permits the owner or an active administrator to read. Direct writes have no client grant. Regression 10 compares administrator, owner and another passenger. |
| Starting a booking as another participant or bypassing client validation | Migration 11 places a trigger on the table so direct authorized inserts and RPC inserts go through the same guard. Checks include active passenger, assignment and initial state. Trusted database maintenance has a separate path. |
| Repeated submissions or stale foreign-currency quotes | Booking guard locks the passenger row, enforces a bounded rate and checks the new NLe amount against the submitted total. Regression 11 checks currency, inconsistent amounts, repeated keys and the per-minute ceiling. Agreement between two client fields alone cannot authenticate a tariff. |
| Location or payment access across trips | Existing journey SQL regression exercises assignment boundaries. Confirmation records the driver's acknowledgement. It cannot verify that an external wallet settled a transfer. |
| Privileged functions resolving unexpected relations | New functions set an empty search path, schema-qualify application tables and restrict execution grants. This review does not certify all legacy grants, views, Storage or Realtime settings in a deployed project. |
| Browser and mobile concerns | The Flutter client uses a publishable project key. Privileged credentials belong on the server. Web redirect allowlists, dependency advisories, installed app links, revoked sessions and device storage require release-specific review. Git history was outside scope. |
| Bulk use or denial of service | A local bounded burst measured normal authenticated RPC operations with synthetic data. Booking rate limiting is per account. Many accounts, notification fan-out and hosted connection limits remain operational concerns. |

These are defensive source checks and local regressions. No public endpoint was probed.
