# AMCC member app (iPhone)

A native SwiftUI version of the Al-Madinah Community Center member app,
ported from the web app in `Downloads/amcc-member-app` (live at
amcc-next-preview.netlify.app). Members sign in with the email and password
the front desk set up, and get their card, their household, the week's
timetable and the centre's notices.

It reads the same Supabase project as the web app, with the public anon key
and the member's own session only. Row Level Security on the server decides
what each member can see. The app writes nothing except `issue_my_card()`,
which gives a member a digital card number when they have none, and
`request_account_deletion()`, which files a "delete my account" request.

Kept outside `Downloads/amcc` on purpose: that repo auto-deploys to
production on every push.

**App Store / TestFlight:** see [AppStore/README.md](AppStore/README.md) for
what is done and the owner's steps, and [AppStore/listing.md](AppStore/listing.md)
for the listing draft.

## What is in it

| Screen | What it does |
|---|---|
| Sign in | Email + password (Supabase Auth). Help, Privacy and Terms links underneath. "Signed in but not linked" has its own screen (with "Delete this login"). |
| Could not load | Signed in, but the membership did not load and no card is saved: "Try again" or "Sign out" (never the sign-in form again). |
| Home | Today: open or closed, what is on now and next, the day's sessions, membership status. |
| Schedule | One day at a time, up to 8 weeks ahead. One-off events show in the current week only. |
| Card | Name, plan, QR code and Code 128 of `members.fob_id`. Works with no signal from a copy saved on the phone. Keeps the screen awake. "Get my card number" when there is none. Then household, membership, payment, About, Sign out, **Delete my account**. |
| Family | "Everyone on this card", from `my_household_roster()`. Read-only. |
| Notices | The centre's `announcements` (status sent), picked for this member as the portal does: staff-only never, "active" and "expiring" by the member's standing, the last 90 days. Saved for no signal. |
| About | Contact (Maps, call, email), posted opening hours, the pool rule, Help / Contact / Privacy Policy / Terms / privacy choices in an in-app browser, app version (and the server, on a test build). |
| Delete my account | Says what happens (the centre deletes the login and record within 30 days; some records are kept as the Privacy Policy says; it does not cancel payments), confirms, files the request, then signs the phone out. Falls back to email/call when the server has no request function. |

Plan, household and payment changes say "made at the front desk", as the
web app does in live mode.

## Layout

    project.yml              XcodeGen spec (the .xcodeproj is generated, not committed)
    Config/                  Debug.xcconfig (staging), Release.xcconfig (production), Info.plist
    Sources/App              app entry, AppModel (state), Theme (colours, fonts)
    Sources/Models           Supabase rows and the membership the screens print
    Sources/Core             pure logic: timetable, notices, dates, card number, Code 128, config, links
    Sources/Services         SupabaseService, saved card and notices, connectivity, notice read state
    Sources/Views            SwiftUI screens
    Sources/Demo             demo mode: sample data, Debug builds only (see below)
    Resources/               asset catalog (icon in every size, logo, mark, colours), PrivacyInfo.xcprivacy
    Tests/                   unit tests: pure logic, AppModel flows, staging payloads
    UITests/                 the screen tour: every screen in demo mode, photographed
    server/                  SQL the app needs on the server (account deletion requests)
    AppStore/                owner's checklist and the listing draft
    .github/workflows/ios.yml         CI: build, bundle check, tests, screenshots, Appetize
    .github/workflows/testflight.yml  Release build, checks, TestFlight upload (when switched on)
    .github/check-bundle.sh           the App Store checks both workflows run

## Server settings

| Build | Server | Where |
|---|---|---|
| Debug: simulator, unit tests, screen tour, Appetize | **staging** `prmqhjnjflqfixdtfdak` | `Config/Debug.xcconfig` |
| Release: TestFlight, App Store | **production** `mnfphphvplzlhgcoincb` | `Config/Release.xcconfig` |

Each file holds that project's URL and its PUBLIC anon key (it ships inside
every copy of the app; RLS is the protection). Never a `service_role` or
`sb_secret_` key: the app refuses to start with one. A test build says
"Staging server" next to the version on About; CI fails a Debug build that
points anywhere but staging, and a Release build that points anywhere but
production.

A Mac can override both with the gitignored `Config/Config.local.xcconfig`
(see `Config.example.xcconfig`). CI always writes it empty, except that the
optional repo secrets `SUPABASE_URL` + `SUPABASE_ANON_KEY` override the
Debug build's server for a photo run.

## Building on GitHub Actions

Push the folder as its own repository (this folder is the repository root).
`.github/workflows/ios.yml` runs on every push to `main`/`master` and every
pull request (Markdown-only changes excepted). On a macOS runner it pins Xcode
16.4 (warns and uses the image default if that version is gone), installs
XcodeGen, generates the project, builds, checks the app bundle
(`.github/check-bundle.sh`: version, icon, launch screen, privacy manifest,
encryption flag, no unused permission strings, staging server) and runs the
unit tests on the newest available iPhone simulator: about 8-10 minutes. No
signing and no Apple account are involved. Screenshots and Appetize are a
separate, on-demand run (below), because macOS minutes count 10x on a
private repo.

`.github/workflows/testflight.yml` (on demand, and on `v*` tags) builds the
Release archive and runs the same checks in release mode (production
server, no demo data in the binary, required-reason APIs declared). With
the four App Store Connect secrets it also signs and uploads to TestFlight;
without them it stops after the checks. Its header lists the secrets.

## Screenshots and demo mode

The photo run happens only when asked for: GitHub → Actions → iOS → Run
workflow, or `gh workflow run ios.yml` (add `-f small_phone=true`,
`-f store_screens=true`, `-f video=true` or `-f appetize=false`). It builds,
tests, photographs every screen on a current iPhone (plus a short set on an
iPhone SE, and the App Store set on the largest iPhone, if asked) and
uploads them as the **screenshots** artifact (with
`accessibility-audit.txt`, Xcode's accessibility audit of every tab), the
**store-screenshots** artifact and a **walkthrough-video** if asked, then
publishes the build to Appetize. Download the pictures from the run's page,
or `gh run download <run-id> -n screenshots`.

The tour also photographs the main screens at the largest accessibility
text size (`30-large-*`), the delete-account flow (`21`-`24`), the
could-not-load screen (`25`) and the Privacy Policy in the in-app browser
(`26`).

The app is light-only on purpose (`UIUserInterfaceStyle` is Light in
Info.plist), so there is no dark set.

The pictures come from demo mode: the real screens on SAMPLE data ("Sample
Member", "Sample Partner", "Sample Child", card 1234 5678, sample notices),
with a red "Sample data" tag at the top right and the clock fixed at
Tuesday 5:30pm. It talks to no server. It exists only in Debug builds (the
demo code and its sample data are not compiled into Release builds at all;
the TestFlight check fails if any sample text is in the binary), and only
starts from launch arguments, which an installed app never receives:

    -AMCCDemo YES                               signed in, on Home
    -AMCCDemo YES -AMCCDemoScreen signIn        the sign-in form (any email signs in)
    -AMCCDemo YES -AMCCDemoScreen notLinked     signed in, not linked to a membership
    -AMCCDemo YES -AMCCDemoScreen offline       no signal: the saved card
    -AMCCDemo YES -AMCCDemoScreen noCard        no card number yet
    -AMCCDemo YES -AMCCDemoScreen loadFailed    the membership did not load ("Try again" works)
    add -AMCCDemoTag NO                         no "Sample data" tag (App Store screenshots only)

## Trying it in a browser (Appetize)

- Add the repository secret `APPETIZE_API_TOKEN` (appetize.io → Organization → API Token); without it the upload step is skipped.
- Each photo run uploads the simulator build; the first created the Appetize app, later ones update it, so the link stays the same.
- The links, demo mode first, are in the run's summary on GitHub (Actions → the run → Summary).
- The app's key can be pinned with the repository variable `APPETIZE_PUBLIC_KEY`; without it CI finds the app by its bundle id.
- The normal (non-demo) launch talks to **staging**: sign in with a staging test login. A preview never touches production.
- Appetize's free plan has a monthly limit on streaming minutes; a session counts while the phone is on screen.

## Building on a Mac

    brew install xcodegen
    xcodegen generate
    open AMCC.xcodeproj

Run the `AMCC` scheme on an iPhone simulator, or press Cmd-U for the tests.
Running on a real iPhone needs a team set under Signing & Capabilities.

Requirements: Xcode 16 or later, iOS 17 or later. One dependency,
[supabase-swift](https://github.com/supabase/supabase-swift) 2.x, through Swift
Package Manager.

## Checked against staging (2026-11-26)

- The app's exact PostgREST queries with the staging anon key and no
  session: members / households / plans / announcements answer 200 (members
  and households empty, as RLS should); `my_household_roster`,
  `issue_my_card` and `request_account_deletion` refuse anon (401, 42501);
  an unknown function answers 404 `PGRST202`, which the app reads as "not
  on this server" and falls back to email.
- The same reads as the staging test member, under RLS: one member row
  (their own), plan, announcements; `issue_my_card()` returns the existing
  number unchanged. Those bodies are the fixtures in
  `Tests/StagingPayloadTests.swift`.
- `request_account_deletion()` on staging, in rolled-back transactions: first
  call files the request, a second returns the same one (`already: true`), a
  member sees only their own request and cannot insert one directly, anon is
  refused, one notification per active Admin, one audit row; a login with no
  member works too. Nothing was left behind.
- The production anon key in `Config/Release.xcconfig` answers a read-only
  plan query (200). Nothing was written to production.

## Notes

- **Code 128 is encoded in Swift, not by Core Image.** The encoder is the web
  app's, ported line for line: subset C for the 8-digit card number (79
  modules), subset B for anything else. Core Image does not say which subset
  its generator picks, and the front-desk scanner is set up for what the web
  app prints. The QR code does use Core Image (`CIQRCodeGenerator`, level M).
- **Times are Toledo time.** "Today", "on now" and the opening hours use
  America/New_York whatever the phone's time zone.
- **The timetable is built in**, as in the web app; it should move to the
  server's class tables when the centre wants to post its own. Notices come
  from the server (`announcements`). A notice looks new (gold edge, red dot,
  tab count) only in its first 14 days, until opened.
- Not yet ported: the web app's class sign-up ("Register" / "Going"), which
  is kept only on the phone in the web app as well, and swipe between tabs.
