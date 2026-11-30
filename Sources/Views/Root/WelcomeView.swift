import SwiftUI

/// The first screen when nobody is signed in: the sign-in page (the portal's
/// sign-in, see SignInScreen), with Become a member and Look around first.
/// Guests see the schedule, the news and the centre's details without an
/// account (App Store guideline 5.1.1).
struct WelcomeView: View {
    var body: some View {
        SignInScreen(presentation: .page)
    }
}
