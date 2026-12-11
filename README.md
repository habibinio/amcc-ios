# AMCC member app (iPhone)

The Al-Madinah Community Center member app for iPhone, in SwiftUI. Rebuilt
from zero in November 2026 around four tabs (Home, Schedule, News,
Account), a card that is one tap from every screen, and a "Become a member"
form. Members sign in with the email and password the front desk set up;
anyone can look around as a guest or apply to join.

It reads the same Supabase project as the portal, with the public anon key
and the member's own session only. Row Level Security on the server decides
what each person can see. What the app writes:

| Call | When |
|---|---|
| `issue_my_card()` | a member with no card number taps "Get my card number" |
| `members` (own row: phone, address, emergency contact) | Account → Contact details |
| `member_contact_prefs` (own row) | Account → Messages from the centre |
| Supabase Auth password change | Account → Change password |
| `request_account_deletion()` | Account → Delete my account |
| `submit_signup_request(p)` | Become a member → Send (the portal's own sign-up request, source `ios`) |
| Supabase Auth sign-up + `claim_my_membership()` | "Make your app login": built, but hidden until the centre switches it on |

Kept outside `Downloads/amcc` on purpose: that repo auto-deploys to
production on every push.

**App Store / TestFlight:** see [AppStore/README.md](AppStore/README.md) for
what is done and the owner's steps, and [AppStore/listing.md](AppStore/listing.md)
for the listing draft.

## What is in it

| Screen | What it does |
|---|---|
| Sign in (first screen) | The staff portal's and the desk assistant's sign-in, for the phone (`SignInScreen.swift`, their colours in `Portal`): the logo navy panel, then one card with email and password (Show password), **Forgot password?**, Sign in, **Become a member**, Look around first and the centre's phone; Terms, Privacy, Help, Contact and the version underneath. "Make your app login" shows only when the centre has switched it on (`app_features()`). |
| Forgot password | The portal's own reset email (`PasswordReset.swift`: `/auth/v1/recover` without PKCE, so the link works in any browser). The link opens the portal, where the new password is chosen; the member then signs in here. |
| Sign in (sheet) | The same page as a sheet from a guest's Home or Account, with Cancel. "Signed in but not linked" has its own screen (with "Delete this login"). |
| Could not load | Signed in, but the membership did not load and no card is saved: "Try again" or "Sign out". |
| Home | Greeting and date, open or closed now and who for, the card panel ("Show it at the desk"), On now and next, the latest news, today's hours. A guest sees "Not a member yet?" instead of the card. |
| Card | Full screen, brightness up, screen kept awake: name, plan, QR code and Code 128 of `members.fob_id`, standing. Works with no signal from the copy saved on the phone. "Get my card number" when there is none. Opened from Home and the card button on every other tab. |
| Schedule | The portal's calendar (`classes`, `class_sessions`, `events`): a day strip up to 8 weeks ahead, filters for who (everyone / sisters / brothers) and what (Pool / Classes / Events), each item opens to its details and "Add to calendar". Saved for no signal. |
| News | The centre's `announcements` (status sent), picked as the portal does: staff-only never, "active" and "expiring" by the member's standing, the last 90 days; a guest sees only notices for everyone. New ones marked. Saved for no signal. |
| Account | Show my card; Membership, Household (`my_household_roster()`), Your visits (`checkins`); Contact details, Messages from the centre, Change password; Hours, address and phone; the five policy pages; Sign out; **Delete my account**. |
| Become a member | Five steps: you, your family, plan, the centre's forms (read and signed on the phone; a parent signs for a child), review, then a request code. The rules mirror the portal's `signup-rules.js` and the server checks them again. |
| Delete my account | Says what happens (the centre deletes the login and record within 30 days; some records are kept as the Privacy Policy says; it does not cancel payments), confirms, files the request, then signs the phone out. Falls back to email/call when the server has no request function. |

Plan, household and payment changes say "made at the front desk".

## Layout

    project.yml              XcodeGen spec (the .xcodeproj is generated, not committed)
    Config/                  Debug.xcconfig (staging), Release.xcconfig (production), Info.plist
    Sources/App              app entry, AppModel (state), Theme (colours, fonts)
    Sources/Models           Supabase rows and the membership the screens print
    Sources/Core             pure logic: opening hours, the calendar, join rules, notices, dates, card number, Code 128, config, links
    Sources/Services         SupabaseService, saved card / calendar / notices, connectivity, notice read state
    Sources/Views            SwiftUI screens: Root (welcome, sign in, tabs), Home, Card, Schedule, News, Account, Join, Shared
    Sources/Demo             demo mode: sample data, Debug builds only (see below)
    Resources/               asset catalog (icon in every size, logo, mark, colours), PrivacyInfo.xcprivacy
    Tests/                   unit tests: pure logic, AppModel flows, staging payloads
    UITests/                 the screen tour: every screen in demo mode, photographed
    server/                  SQL the app needs on the server (account deletion requests; members' own login, off by default)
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

**To try a change quickly** (about 14 minutes instead of 30–40): push it to
the `preview` branch (`git push -f origin HEAD:preview`), or run the
workflow with "Quick" ticked (`gh workflow run ios.yml --ref <branch> -f
quick=true`). It builds, runs the unit tests and updates the Appetize app,
and takes no screenshots. The push needs no GitHub sign-in beyond git
itself. Keep the full photo run for before TestFlight or a release.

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

The tour's pictures: the sign-in page, its error message, the typed form
and "Forgot password?" (`01`-`03b`), the guest and the guest's sign-in
sheet (`04`-`07`), the member tour (`10`-`18`), the card with no signal and with
no number (`26`, `27`), the delete-account flow (`28`, `29`), could not
load (`30`), not linked (`31`), the whole join form (`40`-`45`) and the
main screens at the largest accessibility text size (`50`-`54`).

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
    -AMCCDemo YES -AMCCDemoScreen signIn        signed out: the Welcome screen (any email signs in)
    -AMCCDemo YES -AMCCDemoScreen guest         looking around as a guest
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

Again for the rebuild (2026-11-28, staging, rolled back):

- The join form's exact payload passes staging's own sign-up validator for
  a single adult and for a family with a child signed for by a parent; the
  wrong family plan is refused with the message the app shows.
- `claim_my_membership()` links a login only when the card number, date of
  birth and email all match, and stops after 5 tries an hour.

## Notes

- **Code 128 is encoded in Swift, not by Core Image.** The encoder is the web
  app's, ported line for line: subset C for the 8-digit card number (79
  modules), subset B for anything else. Core Image does not say which subset
  its generator picks, and the front-desk scanner is set up for what the web
  app prints. The QR code does use Core Image (`CIQRCodeGenerator`, level M).
- **Times are Toledo time.** "Today", "on now" and the opening hours use
  America/New_York whatever the phone's time zone.
- **The look is the staff portal's** ("CLEAN LOOK", 2026-11-24): `Theme.swift`
  holds its colours value for value (logo navy `#1F3F58` for the card and
  brand panels, `#22578A` for every action, white cards with a `#DFE5EC`
  border on `#F3F5F8`, rose/blue/grey for sisters/brothers/everyone). The
  old gold is retired as on the portal; its names now hold blues and amber.
  The sign-in page is the portal's sign-in (`SignInScreen.swift`).
- **The type is the portal's too** (2026-12-09): Instrument Sans for every
  word (`.font(.ui(.body, .semibold))`, Apple's sizes, grows with the
  reader's text size) and Merriweather Bold for the brand moments the portal
  gives it (the member's name on the card, the sign-in headline). The files
  and their SIL Open Font License texts are in `Resources/Fonts`, listed under
  `UIAppFonts` in `Config/Info.plist`; `FontTests` fails if one stops loading
  (iOS would otherwise fall back to Apple's font without a word).
- **The tab bar is a floating glass pill** (`GlassTabBar.swift`, modelled on
  the Influence Café demo's bar): frosted white, a navy pill that glides to
  the selected tab and follows a finger slid along the bar. Apple's tab bar
  is hidden; VoiceOver and the UI tests see four buttons `tab-home`,
  `tab-schedule`, `tab-news`, `tab-account`. It steps aside while the
  keyboard is up.
- **The calendar comes from the portal** (`classes`, `class_sessions`,
  `events`), so what staff post there shows in the app. The posted opening
  hours (who the building is open to, by day and hour) are built in, as on
  the portal (`Sources/Core/Hours.swift`). A notice looks new only in its
  first 14 days, until opened.
- **Check-in is the card at the desk scanner.** The app shows the code; the
  desk records the visit, and Account → Your visits lists them.
