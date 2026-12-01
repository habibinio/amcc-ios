# Getting the AMCC app into TestFlight and the App Store

## What only the owner can do (in this order)

1. **Enrol in the Apple Developer Program as an organisation**
   (developer.apple.com/programs/enroll). It needs the centre's legal name,
   its website, and a **D-U-N-S number** (free from Dun & Bradstreet; it can
   take a few working days to arrive). Signing up as the centre, not as a
   person, puts "Al-Madinah Community Center" on the App Store page as the
   seller. The fee is $99 a year. **Nonprofits can ask Apple for a fee
   waiver**: after enrolling as an organisation, use Apple's fee waiver
   request for nonprofit organisations (a 501(c)(3) is needed).
2. **Pick the bundle id and register it**: Certificates, Identifiers &
   Profiles → Identifiers → + → App IDs → App. Suggestion:
   `com.al-madinahcc.member`. Nothing else needs ticking (no extra capabilities).
3. **Create the app in App Store Connect**: Apps → + → New App. iOS, the
   name (see `listing.md`; it must be free on the App Store), English (U.S.),
   the bundle id from step 2, SKU `amcc-member-ios`.
4. **Make an App Store Connect API key**: Users and Access → Integrations →
   App Store Connect API → Team Keys → +, role **Admin** (Xcode's automatic
   signing needs it to make the certificate). Download the `.p8` file
   (Apple lets you download it only once). Then add these as GitHub
   repository secrets (repo → Settings → Secrets and variables → Actions):

   | Secret | Where it comes from |
   |---|---|
   | `APP_STORE_CONNECT_KEY_ID` | the key's Key ID |
   | `APP_STORE_CONNECT_ISSUER_ID` | the Issuer ID above the key list |
   | `APP_STORE_CONNECT_KEY_P8` | the whole `.p8` file, pasted as text |
   | `APPLE_TEAM_ID` | developer.apple.com → Membership details → Team ID |

   and the repository **variable** `IOS_BUNDLE_ID` = the bundle id from step 2.
5. **Run the TestFlight workflow**: Actions → TestFlight → Run workflow.
   After Apple's processing (5–30 minutes) the build is in App Store Connect
   → TestFlight; add yourself and staff as testers.
6. **Fill in the listing** from `listing.md`: text, URLs, age rating, App
   Privacy answers, the screenshots, and **type the demo account's password
   yourself** (`apptest@amcc.test`). Then Submit for Review.

## Decided by the owner, not by the build

- **Production database: the "Delete my account" request.** The request
  table and function are in `server/account_deletion_requests.sql`, applied
  and tested on staging only. Until they are on production, the app's
  "Delete my account" button can't file the request itself and offers
  "Email the centre" (name and member number filled in) and "Call the
  centre" instead. Apple accepts that, but the in-app request is better.
  Applying it to production is a normal migration for the AMCC platform
  (it belongs in `Downloads\amcc\supabase\migrations` with the next number).
- **Production database: members making their own login.** The switch and
  the "link my membership" function are in `server/app_self_login.sql`,
  applied and tested on staging only. The switch starts **off**: the app
  then hides "Make your app login", and members get their login at the
  front desk as today. Turn it on (`settings.app_self_login_open`) only
  once the centre's email can send the confirmation emails.
- The join form ("Become a member") needs nothing new on the server: it
  uses the portal's own sign-up request, which already accepts `ios` as
  the source.

## What is already done (no Apple account needed)

| App Store requirement | Where |
|---|---|
| Privacy manifest (no tracking; name, email, phone, address, user ID and other data (date of birth, gender) for app functionality only; UserDefaults reason CA92.1) | `Resources/PrivacyInfo.xcprivacy` |
| Info.plist: version, build, `ITSAppUsesNonExemptEncryption = NO`, launch screen, portrait, light. No camera/photo strings, because the app uses neither. | `Config/Info.plist`, `project.yml` |
| Version 1.0.0; build number set per TestFlight upload | `project.yml`, `testflight.yml` |
| App icon in every iPhone size (no transparency) plus the 1024 App Store icon | `Resources/Assets.xcassets/AppIcon.appiconset` |
| Launch screen (the navy of the sign-in screen) | `UILaunchScreen` in Info.plist |
| Policy links in the app: Privacy, Terms, Help (first screen), and all five (Help, Contact, Privacy Policy, Terms, privacy choices) on Account and About | `Sources/Core/Links.swift`, `AccountView`, `AboutView`, `SafariView.swift` |
| Account deletion, guideline 5.1.1(v): Account → Delete my account (and "Delete this login" on the not-linked screen) | `DeleteAccountView.swift`, `server/account_deletion_requests.sql` |
| Dynamic Type and VoiceOver labels; screenshots at the largest text size; Xcode's accessibility audit in every photo run | `UITests/ScreenTour.swift` |
| Offline and error screens: saved card with no signal, "Could not load — Try again", calendar and news saved for no signal | `AppModel.swift`, `LoadFailedView`, `CardCache.swift` |
| No demo data outside demo mode: demo code and sample data are compiled into Debug builds only; the release check fails if any sample text is in the binary | `Sources/Demo`, `.github/check-bundle.sh` |
| Real flows checked against staging | see "Checked against staging" in the repo README |
| TestFlight lane, ready to switch on | `.github/workflows/testflight.yml` |
| Listing draft, privacy answers, age rating, review notes, screenshots | `listing.md`, the photo run's **store-screenshots** |

Not tested end to end: the signed upload itself, which can't run until
the Apple account and the API key exist. The unsigned Release archive and
all its checks do run today.
