# AMCC member app (iPhone)

A native SwiftUI version of the Al-Madinah Community Center member app,
ported from the web app in `Downloads/amcc-member-app` (live at
amcc-next-preview.netlify.app). Members sign in with the email and password
the front desk set up, and get their card, their household, the week's
timetable and the centre's notices.

It reads the same Supabase project as the web app, with the public anon key
and the member's own session only. Row Level Security on the server decides
what each member can see. The app writes nothing except `issue_my_card()`,
which gives a member a digital card number when they have none.

Kept outside `Downloads/amcc` on purpose: that repo auto-deploys to
production on every push.

## What is in it

| Screen | What it does |
|---|---|
| Sign in | Email + password (Supabase Auth). "Signed in but not linked" has its own screen. |
| Home | Today: open or closed, what is on now and next, the day's sessions, membership status. |
| Schedule | One day at a time, up to 8 weeks ahead. One-off events show in the current week only. |
| Card | Name, plan, QR code and Code 128 of `members.fob_id`. Works with no signal from a copy saved on the phone. Keeps the screen awake. "Get my card number" when there is none. |
| Family | "Everyone on this card", from `my_household_roster()`. Read-only. |
| Notices | The centre's announcements, with unread dots. |
| About | Posted opening hours, the pool rule, app version. |

Plan, household and payment changes say "made at the front desk", as the
web app does in live mode.

## Layout

    project.yml              XcodeGen spec (the .xcodeproj is generated, not committed)
    Config/                  App.xcconfig, Config.example.xcconfig, Info.plist
    Sources/App              app entry, AppModel (state), Theme (colours, fonts)
    Sources/Models           Supabase rows and the membership the screens print
    Sources/Core             pure logic: timetable, dates, card number, Code 128, config
    Sources/Services         SupabaseService, saved card, connectivity, notice read state
    Sources/Views            SwiftUI screens
    Sources/Demo             demo mode: sample data, Debug builds only (see below)
    Resources/               asset catalog (icon, logo, mark, colours)
    Tests/                   unit tests for the pure logic
    UITests/                 the screen tour: every screen in demo mode, photographed
    .github/workflows/ios.yml  CI: build, test, screenshots, Appetize

## Server settings

The Supabase URL and anon key are read from `Config/Config.local.xcconfig`,
which is gitignored:

    cp Config/Config.example.xcconfig Config/Config.local.xcconfig

then fill in both values. Write the URL without `https://`
(`your-ref.supabase.co`) or as `https:/$()/your-ref.supabase.co`, because
xcconfig treats `//` as a comment. Never put a `service_role` or `sb_secret_`
key there: the app refuses to start with one.

Without the file the app still builds and says on launch that it has no
server settings.

## Building on GitHub Actions

Push the folder as its own repository (this folder is the repository root).
`.github/workflows/ios.yml` runs on every push to `main`/`master` and every
pull request (Markdown-only changes excepted). On a macOS runner it pins Xcode
16.4 (warns and uses the image default if that version is gone), installs
XcodeGen, generates the project, builds, and runs the unit tests on the newest
available iPhone simulator: about 8-10 minutes. No signing and no Apple
account are involved. Screenshots and Appetize are a separate, on-demand run
(below), because macOS minutes count 10x on a private repo.

To have the CI-built app able to sign in, add two repository secrets,
`SUPABASE_URL` and `SUPABASE_ANON_KEY`. The tests do not need them.

## Screenshots and demo mode

The photo run happens only when asked for: GitHub → Actions → iOS → Run
workflow, or `gh workflow run ios.yml` (add `-f small_phone=true`,
`-f video=true` or `-f appetize=false`). It builds, tests, photographs every
screen on a current iPhone (plus a short set on an iPhone SE if asked) and
uploads them as the **screenshots** artifact, with a **walkthrough-video** if
asked, then publishes the build to Appetize. Download the pictures from the
run's page, or `gh run download <run-id> -n screenshots`.

The app is light-only on purpose (`UIUserInterfaceStyle` is Light in
Info.plist), so there is no dark set.

The pictures come from demo mode: the real screens on SAMPLE data ("Sample
Member", "Sample Partner", "Sample Child", card 1234 5678), with a red
"Sample data" tag at the top right and the clock fixed at Tuesday 5:30pm.
It talks to no server. It exists only in Debug builds, and only starts from
launch arguments, which an installed app never receives:

    -AMCCDemo YES                               signed in, on Home
    -AMCCDemo YES -AMCCDemoScreen signIn        the sign-in form (any email signs in)
    -AMCCDemo YES -AMCCDemoScreen notLinked     signed in, not linked to a membership
    -AMCCDemo YES -AMCCDemoScreen offline       no signal: the saved card
    -AMCCDemo YES -AMCCDemoScreen noCard        no card number yet

## Trying it in a browser (Appetize)

- Add the repository secret `APPETIZE_API_TOKEN` (appetize.io → Organization → API Token); without it the upload step is skipped.
- Each photo run uploads the simulator build; the first created the Appetize app, later ones update it, so the link stays the same.
- The links, demo mode first, are in the run's summary on GitHub (Actions → the run → Summary).
- The app's key can be pinned with the repository variable `APPETIZE_PUBLIC_KEY`; without it CI finds the app by its bundle id.
- Appetize's free plan has a monthly limit on streaming minutes; a session counts while the phone is on screen.

## Building on a Mac

    brew install xcodegen
    cp Config/Config.example.xcconfig Config/Config.local.xcconfig   # then fill it in
    xcodegen generate
    open AMCC.xcodeproj

Run the `AMCC` scheme on an iPhone simulator, or press Cmd-U for the tests.
Running on a real iPhone needs a team set under Signing & Capabilities.

Requirements: Xcode 15 or later, iOS 17 or later. One dependency,
[supabase-swift](https://github.com/supabase/supabase-swift) 2.x, through Swift
Package Manager.

## Notes

- **Code 128 is encoded in Swift, not by Core Image.** The encoder is the web
  app's, ported line for line: subset C for the 8-digit card number (79
  modules), subset B for anything else. Core Image does not say which subset
  its generator picks, and the front-desk scanner is set up for what the web
  app prints. The QR code does use Core Image (`CIQRCodeGenerator`, level M).
- **Times are Toledo time.** "Today", "on now" and the opening hours use
  America/New_York whatever the phone's time zone.
- **The timetable and notices are built in**, as in the web app. Notices are
  sample copy there too; both should move to a table when the centre wants to
  post its own. Unlike the web app, a notice about a one-off event is hidden
  once its day has passed, and a notice looks new (gold edge, red dot, tab
  count) only in its first 14 days, until opened.
- Not yet ported: the web app's class sign-up ("Register" / "Going"), which
  is kept only on the phone in the web app as well, and swipe between tabs.
