# Orange Money merchant checkout in Sierra Leone

For real money to move from a customer's wallet into the operator's merchant account, Orange Sierra Leone must approve that merchant. A personal wallet can serve as the paying customer. Driver payout and commission settlement are separate business operations. Never collect a customer wallet PIN or OTP in the Flutter app.

1. Apply through Orange Developer and complete local merchant onboarding. Request the merchant integration pack, test credentials, allowed currency and amount units, hosted checkout origin, approved redirect URLs and callback payload. Start here: https://developer.orange.com/products/payment/apply-orange-money/ . Eligibility: https://developer.orange.com/apis/om-webpay/faq .
2. Apply migrations 12–18 to staging and deploy both Supabase Edge Functions from the supplied supabase/functions directory. Set the project reference to the staging identifier before running:
```powershell
$projectRef = (Read-Host "Staging project reference").Trim()
supabase functions deploy orange-checkout --project-ref $projectRef --no-verify-jwt
supabase functions deploy orange-notification --project-ref $projectRef --no-verify-jwt
```
The checkout handler independently verifies the customer's bearer token with Supabase Auth. Orange uses the public notification endpoint. The handler looks up the provider notification token and independently queries transaction status before updating the ledger. External callback and return pages cannot mark an order paid.
3. Configure server secrets in the Supabase Edge Functions dashboard. Use the operator-approved values below. Do not put any merchant credential in Flutter, source files or chat.

| Secret | Purpose |
|---|---|
| ORANGE_ENABLED | Set true only after reviewing the contract and testing the credentials and callbacks |
| ORANGE_BASIC | Orange-issued Basic credential payload for OAuth, without the Basic prefix |
| ORANGE_MERCHANT_KEY | Merchant payment key |
| ORANGE_API_BASE | Approved HTTPS country Web Payment v1 base at api.orange.com |
| ORANGE_CURRENCY | Adapter supports SLE in whole current leones. Confirm Orange accepts that exact unit for this merchant |
| ORANGE_MAX_NLE | Positive whole-number maximum per demonstration payment |
| ORANGE_CHECKOUT_ORIGIN | Exact HTTPS origin of Orange's hosted payment page |
| ORANGE_RETURN_URL / ORANGE_CANCEL_URL | Your approved HTTPS pages for returning the customer to the app |
| ORANGE_NOTIFY_URL | The deployed public orange-notification endpoint |

The Edge runtime supplies SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY server-side. If the operator issues a different country path, test currency, SLL amount convention, OAuth method or callback contract, keep checkout disabled and adapt and retest with Orange. Never relabel old and new leones or guess a conversion.

4. Add `--dart-define=ORANGE_CHECKOUT_ENABLED=true` to the Flutter staging launch or build command. Complete a distinct ordinary trip with an unpaid, positive whole-leone fare under the cap. The passenger opens Trip payment → Open or resume Orange checkout. Orange handles customer authorisation. Check merchant payment status after returning. Confirm the same reference and amount in the merchant portal before announcing success.
5. Test cancellation, timeout, repeat tap, callback duplication, browser closure and delayed confirmation. Direct fare reports are blocked while a merchant collection is outstanding. Pending orders reuse their reference. An ambiguous creation failure remains reserved for manual reconciliation. A terminal failed order permits direct reporting. Do not charge again until the merchant portal and order record agree.
6. A merchant success appears on a receipt as “received by merchant”. It does not increase the driver's confirmed direct-payment earnings. Sandbox responses and automated tests do not move money.

No merchant credentials, hosted callback deployment or live debit were available when this release was prepared. Approve the first real small-value test only after operator acceptance, staging reconciliation, documented refund procedures and explicit payer authorisation.
