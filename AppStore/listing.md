# App Store listing — draft

Everything App Store Connect asks for, ready to paste. Nothing here is
submitted anywhere yet. Lines marked **(choose)** are the owner's call.

## App information

| Field | Draft |
|---|---|
| Name (30 max) | **Al-Madinah Community Center** (27) **(choose)** — must be unique on the App Store. Fallback: *AMCC Toledo*. The name under the icon on the phone stays **AMCC** (`CFBundleDisplayName`). |
| Subtitle (30 max) | **Your card, calendar and news** (28) |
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

> Scan in at the front desk with your phone, even with no signal. See
> what's on today, the centre's calendar and its news. New? Join online.

## Description (4000 max)

> The Al-Madinah Community Center app is for members of the centre at
> 5424 Airport Hwy, Toledo, Ohio, and for anyone thinking of joining.
>
> YOUR CARD
> • Your membership card with the QR code and barcode the front-desk
>   scanner reads. One tap from every screen.
> • Works with no signal: the card from your last visit stays on your phone.
> • The screen brightens and stays awake while your card is open, so it
>   scans first time.
> • No card number yet? Get a digital one in one tap.
>
> TODAY AT THE CENTER
> • Open or closed right now, and who it is open to.
> • What's on now and next, and the latest news.
>
> THE CALENDAR
> • Swim times, classes and events, a day at a time, up to eight weeks
>   ahead, each marked Sisters only, Brothers only, or Open to everyone.
> • Show only sisters' or brothers' sessions, or only the pool, classes or
>   events.
> • Add anything to your phone's calendar.
>
> NEWS
> • Announcements from the centre, with the new ones marked.
>
> YOUR ACCOUNT
> • Your membership, everyone on your card, and your recent visits.
> • Your contact details and how the centre may contact you.
> • Change your password, or ask for your account to be deleted.
>
> NOT A MEMBER YET?
> • Join online in about five minutes: you and your family, a plan, and
>   the centre's forms, signed on your phone. Then bring photo ID to the
>   front desk; you pay at the desk on your first visit.
> • Or look around first: the calendar and news are open to everyone.
>
> Members' logins are set up at the front desk. Changes to your plan,
> household or payments are made at the desk.

The app's own screens say "centre"; the listing can use either spelling **(choose)**.

## Keywords (100 max, commas, no spaces needed)

    AMCC,Toledo,membership card,member,gym,pool,swim,fitness,classes,calendar,schedule,join,events

94 characters. Words already in the name are left out (Apple indexes the name).

## What's New (version 1.0.0)

> First release.

## Screenshots

App Store Connect needs the **6.9-inch iPhone** set (1320 × 2868 or
1290 × 2796); it scales those down for smaller iPhones. CI makes them:
Actions → iOS → Run workflow → tick **App Store screenshots** → the
**store-screenshots** artifact (`store-1-home` … `store-6-welcome`, on the
largest iPhone, sample data, no "Sample data" tag). Upload 3–10 of them
in this order: Home, Card, Schedule, News, Account, Welcome.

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
- Each of these: **App Functionality**. Linked to the user: **Yes**. Used
  for tracking: **No**.
  - **Contact Info → Name** (the join form: each person, the emergency
    contact, the typed signatures)
  - **Contact Info → Email Address** (sign in, the join form, contact details)
  - **Contact Info → Phone Number** (the join form, contact details)
  - **Contact Info → Physical Address** (the join form, contact details)
  - **Identifiers → User ID** (the login, with every request)
  - **Other Data → Other Data Types** (date of birth and gender on the join
    form; message preferences)
- Everything else: **not collected** by the app. (Card number, household,
  plan and visits are read from the centre's records to show them. No
  location, no contacts, no photos, no health data, no analytics, no
  crash-reporting SDK, no advertising.)
- Tracking: **No**. No third-party SDKs that track.

The only service the app talks to is the centre's own Supabase project
(sign-in and database). The in-app browser opens the centre's web pages.

## Export compliance

`ITSAppUsesNonExemptEncryption = NO` is in Info.plist (the app uses only
HTTPS through Apple's own networking), so App Store Connect does not ask.

## App Review information

- Sign-in required: **Yes** for the card and the Account tab (the calendar
  and news are open without signing in).
- Demo account: `apptest@amcc.test` (on production, linked to the sample
  member record). **The owner types its password into App Store Connect;
  it is never written down in this repository.**
- Contact: the owner's name, phone and email **(choose)**.
- Notes for the reviewer (paste):

> AMCC is the member app of Al-Madinah Community Center, Toledo, Ohio.
> Please sign in with the demo account above: it is a sample member, not a
> real person. "Look around first" on the first screen shows the calendar
> and news without signing in.
>
> "Become a member" is the centre's membership application: the person
> fills in their household, picks a plan and signs the centre's forms, and
> the centre's staff receive the request; the person then finishes joining
> at the front desk. It does not create an app login. If you try it,
> please put "App Review" as the first name so the staff can discard it.
>
> Account deletion: Account tab → scroll to the bottom → "Delete my
> account". The app explains what happens, asks for confirmation, and
> sends the request to the centre, which completes it within 30 days as
> its Privacy Policy says (some records, such as signed waivers and billing
> history, are kept for the periods the policy lists). The phone signs out
> straight away. You may try it with the demo account.
>
> Policies are linked from the first screen and from Account: Privacy
> Policy, Terms, Help, Contact and privacy choices.
>
> The app does not use the camera, photos, location or tracking.

## Version and build

- Version **1.0.0** (`MARKETING_VERSION` in `project.yml`).
- Build number = the TestFlight workflow's run number (set at archive time),
  so every upload has a new one.
