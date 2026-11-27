# App Store listing — draft

Everything App Store Connect asks for, ready to paste. Nothing here is
submitted anywhere yet. Lines marked **(choose)** are the owner's call.

## App information

| Field | Draft |
|---|---|
| Name (30 max) | **Al-Madinah Community Center** (27) **(choose)** — must be unique on the App Store. Fallback: *AMCC Toledo*. The name under the icon on the phone stays **AMCC** (`CFBundleDisplayName`). |
| Subtitle (30 max) | **Membership card and timetable** (29) |
| Primary language | English (U.S.) |
| Bundle ID | `org.amcc.member` today, a placeholder **(choose)**. Suggestion: `com.al-madinahcc.member`, matching the centre's email domain. Register it first (developer.apple.com → Certificates, Identifiers & Profiles → Identifiers), then pick it in App Store Connect. Then set it in `Config/Debug.xcconfig` + `Config/Release.xcconfig` (`AMCC_BUNDLE_ID`) or as the repository variable `IOS_BUNDLE_ID`. |
| SKU | `amcc-member-ios` |
| Category | Primary **Health & Fitness**, secondary **Lifestyle** **(choose)** |
| Content rights | No third-party content: everything shown is the centre's own. |
| Price | Free. Availability: United States **(choose)** |
| Copyright | 2026 Al-Madinah Community Center |

## URLs

| Field | URL (all live, checked 2026-11-26: HTTP 200) |
|---|---|
| Privacy Policy URL (required) | https://amcc-portal.netlify.app/legal/privacy/ |
| Support URL (required) | https://amcc-portal.netlify.app/help/ |
| Marketing URL (optional) | leave empty, or the centre's public site |
| Terms (in the app, About) | https://amcc-portal.netlify.app/legal/terms/ |
| Contact (in the app, About) | https://amcc-portal.netlify.app/contact/ |
| Privacy choices (in the app, About) | https://amcc-portal.netlify.app/privacy-choices/ |

## Promotional text (170 max, can change any time)

> Show your membership card at the front desk, even with no signal. See
> what's on today, the week's timetable and the centre's notices.

## Description (4000 max)

> The Al-Madinah Community Center app is for members of the centre at
> 5424 Airport Hwy, Toledo, Ohio.
>
> YOUR CARD
> • Your membership card with the QR code and barcode the front desk scans.
> • Works with no signal: the card from your last visit stays on your phone.
> • The screen stays awake while your card is open, so it scans first time.
> • No card number yet? Get a digital one in one tap.
>
> TODAY AT THE CENTER
> • Open or closed right now, what's on, and what's next.
> • The day's sessions, morning to evening, each marked Sisters only,
>   Brothers only, or Open to everyone.
>
> THE WEEK
> • The timetable one day at a time, up to eight weeks ahead.
>
> YOUR HOUSEHOLD
> • Everyone on your card, and how many places your plan has.
>
> NOTICES
> • Announcements from the centre, with the new ones marked.
>
> ABOUT
> • Opening hours, the pool rule, how to reach the centre, help, and the
>   centre's policies.
>
> Your login comes from the front desk: there is no sign-up in the app.
> Changes to your plan, household or payments are made at the desk.
> You can ask for your account to be deleted from inside the app
> (Card → Delete my account).

The app's own screens say "centre"; the listing can use either spelling **(choose)**.

## Keywords (100 max, commas, no spaces needed)

    AMCC,Toledo,membership card,member,gym,pool,swim,fitness,classes,timetable,schedule,front desk

94 characters. Words already in the name are left out (Apple indexes the name).

## What's New (version 1.0.0)

> First release.

## Screenshots

App Store Connect needs the **6.9-inch iPhone** set (1320 × 2868 or
1290 × 2796); it scales those down for smaller iPhones. CI makes them:
Actions → iOS → Run workflow → tick **App Store screenshots** → the
**store-screenshots** artifact (`store-1-home` … `store-6-signin`, on an
iPhone 16 Pro Max, sample data, no "Sample data" tag). Upload 3–10 of them
in this order: Home, Card, Schedule, Family, Notices, Sign-in.

They show the sample household ("Sample Member", card 1234 5678), never a
real member.

## Age rating (questionnaire answers)

Every content question: **None** / **No** — no violence, no sexual content,
no profanity, no drugs/alcohol/tobacco, no horror, no gambling or contests,
no medical or treatment information, no user-generated content, no
messaging or chat, no advertising, no unrestricted web access (the in-app
browser opens only the centre's own pages), no loot boxes, no parental
controls or age assurance needed. Expected result: **4+**.

## App Privacy ("nutrition label")

Matches `Resources/PrivacyInfo.xcprivacy`.

- Do you or your third-party partners collect data from this app? **Yes**
- **Contact Info → Email Address**: App Functionality. Linked to the user: Yes. Used for tracking: No.
- **Identifiers → User ID**: App Functionality. Linked to the user: Yes. Used for tracking: No.
- Everything else: **not collected** by the app. (Name, card number,
  household and plan are read from the centre's records to show them; the
  app does not collect them. No location, no contacts, no photos, no
  health data, no analytics, no crash-reporting SDK, no advertising.)
- Tracking: **No**. No third-party SDKs that track.

The only service the app talks to is the centre's own Supabase project
(sign-in and database). The in-app browser opens the centre's web pages.

## Export compliance

`ITSAppUsesNonExemptEncryption = NO` is in Info.plist (the app uses only
HTTPS through Apple's own networking), so App Store Connect does not ask.

## App Review information

- Sign-in required: **Yes**.
- Demo account: `apptest@amcc.test` (on production, linked to the sample
  member record). **The owner types its password into App Store Connect;
  it is never written down in this repository.**
- Contact: the owner's name, phone and email **(choose)**.
- Notes for the reviewer (paste):

> AMCC is the member app of Al-Madinah Community Center, Toledo, Ohio.
> Accounts are created by the centre's front desk; the app has no sign-up.
> Please sign in with the demo account above: it is a sample member, not a
> real person.
>
> Account deletion: Card tab → scroll down → "Delete my account". The app
> explains what happens, asks for confirmation, and sends the request to
> the centre, which completes it within 30 days as its Privacy Policy says
> (some records, such as signed waivers and billing history, are kept for
> the periods the policy lists). The phone signs out straight away. You may
> try it with the demo account.
>
> Policies are linked from the sign-in screen and from Card → About the
> centre: Privacy Policy, Terms, Help, Contact and privacy choices.
>
> The app does not use the camera, photos, location or tracking.

## Version and build

- Version **1.0.0** (`MARKETING_VERSION` in `project.yml`).
- Build number = the TestFlight workflow's run number (set at archive time),
  so every upload has a new one.
