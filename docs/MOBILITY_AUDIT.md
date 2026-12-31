# Mobility release selection
Baseline examined: exhibition archive, migrations 01–11, Flutter role dashboards, trip, payment and authentication flows, tests and platform icon resources. Status describes the starting point. Each row gives the disposition for this release.

|ID|Idea|Baseline|Decision|
|---|---|---|---|
|119|Bargaining|Partly done|Ship bounded, versioned offers, counters, acceptance and withdrawal before an ordinary confirmed ride starts. Published quotes cap the negotiated price.|
|120|Shared capacity|Partly done|Seats per request exist. Cross-family seat inventory needs reservation expiry.|
|121|Landmarks|Partly done|Custom pickup anchored to listed places exists. Defer public submissions and moderation.|
|122|Low data|Partly done|Ship persistent low-data settings for trip maps, photo downloads and board refresh.|
|123|SMS|Not done|Requires an operator contract, consent, delivery receipts and budget.|
|124|Fuel adjustment|Partly done|Existing admin fare changes have audit history. Defer bulk repricing.|
|125|Lost property|Not done|Defer until a staffed case queue can handle retrieval.|
|126|Favourite/block driver|Not done|Use the previously assigned driver for repeat arrangements. Blocking needs matching-layer changes.|
|127|Review tags|Partly done|Stars exist. Defer tags.|
|128|Vehicle and plate photo|Partly done|Inspect make, model, colour, physical plate, utilisation type and seats using the original card. Store minimal vehicle descriptors. Defer photo retention.|
|129|Offline emergency numbers|Not done|Defer until agencies verify the numbers and servicing area.|
|130|Guest browsing|Partly done|Welcome and fare catalogue already exist. No anonymous ride submission.|
|131|Voice search|Not done|Needs on-device recognition and local place-name testing.|
|132|Referral rewards|Not done|No funded rewards programme.|
|133|Group bookings|Partly done|Existing seat count for one booking. Defer multiple households.|
|134|Crash reports|Not done|Defer until a redacted telemetry pipeline is owned.|
|135|Usage analytics|Not done|Avoid collecting visitor behavioural data.|
|136|Minimum version|Not done|Defer until a verified distribution channel exists.|
|137|Remote flags|Not done|No production operator or rollout service configured.|
|138|Two environments|Partly done|Separate project defines supported. Keep deployment explicit per environment.|
|139|Product feedback|Not done|Defer duplicate inbox.|
|140|Booth metrics|Partly done|Admin overview available. Avoid a public aggregate feed for small groups.|
|141|Guided replay|Partly done|Ship a fictional two-child rewindable local walkthrough alongside a separate authenticated pilot.|
|142|Signed public release|Partly done|Local APK builds work. Play registration, signing and distribution remain owner operations.|
|143|Press kit|Partly done|Earlier screenshots and report exist. Add a short presenter walkthrough.|
|144|Book driver again|Not done|Select a regular arrangement from a completed ride.|
|145|Preferred offer|Not done|Private offer to the same driver. No automatic substitution.|
|146|Driver commitment|Not done|Select explicit accept or decline for specified times.|
|147|Replacement approval|Not done|Exclude substitute drivers from this version.|
|148|Recurring plans|Not done|Select bounded weekday plans tied to a previous route.|
|149|Two legs|Not done|Generate outward and return legs together.|
|150|Term calendar|Not done|Bound by dates. Defer maintaining local school calendars.|
|151|Skip a leg|Not done|Select skip before departure with notification.|
|152|Late pickup|Not done|Defer rescheduling and conflicts between overlapping journeys.|
|153|Multi-family stops|Not done|Separate families' identifying details. Defer shared manifests.|
|154|Period billing|Not done|Regular schedules have no subscription or automatic fare charge.|
|155|Child profiles|Not done|Use a rider count, explicit guardian consent and account-linked adults. No child names, class, photo or child accounts. No separate dependant profile.|
|156|Co-guardians|Not done|One booking guardian and one nominated school collector. Defer custody changes and multiple guardians.|
|157|Authorised collectors|Not done|Require a nominated signed-in collector to accept; only the assigned adult can issue each handover code. Driver can call guardian during the leg.|
|158|Two handover checks|Not done|Ship expiring single-use pickup and drop-off codes with an attempt limit and assigned-adult checks.|
|159|School receipt|Not done|Driver records arrival; an authorised school collector must release a code for receipt at school.|
|160|Guardian timeline|Not done|Ship timestamped school events for both legs plus a separate offline fictional walkthrough.|
|161|Automatic safety alerts|Not done|No automated late/deviation push alerts. Show recent location and recorded milestones.|
|162|Missed pickup|Not done|Driver may record a missed pickup after ten minutes from recorded arrival. Show call guidance and send a generic in-app alert.|
|163|Family links|Not done|Skip public or forwarded access to children's itineraries.|
|164|SOS|Not done|Provide a time-limited call guardian/driver action. Defer emergency dispatch.|
|165|Trip-only tracking|Partly done|Driver can opt in on the foreground vehicle screen. Only assigned adults can read fresh fixes inside the leg window.|
|166|School vetting|Not done|Separate admin school approval, physical card/plate, licence, vehicle and references checklist. Suspension stops plans and alerts assigned adults.|
|167|School incidents|Not done|Requires assigned safeguarding staff and response times.|
|168|Child privacy|Not done|Enforce scoped reads and RPC checks. Store child counts only, generic school alerts, scoped vehicle location. The previous ordinary ride remains visible under existing rules.|
|169|Daily commute|Not done|Select same-driver weekday arrangements for adult passengers.|
|170|Dependent adult|Not done|Requires separate consent and authority.|
|171|Clinic round trip|Partly done|Ordinary scheduled rides exist. No medical or patient records.|
|172|Trader route|Partly done|Adult regular arrangement usable. Cargo declarations deferred.|
|173|Pooled student fares|Not done|Requires per-seat settlement and separate household access.|
|174|Event transport|Partly done|Existing party booking. Defer multi-stop coordination.|
|175|Route passes|Not done|Needs service agreements, validity, refunds and balances.|

Earlier recommendations: surface driver earnings on Home, implement payment disagreements and provide a private pickup check for adult regular rides. Use the existing Salone artwork as the launcher identity. Real Orange Money merchant collection requires onboarding with Orange Sierra Leone.
