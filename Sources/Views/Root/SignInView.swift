import SwiftUI

/// Sign in from a guest's Home or Account: the same sign-in page as the
/// first screen (SignInScreen), as a sheet with Cancel. It closes by itself
/// once the member is in.
struct SignInView: View {
    var body: some View {
        SignInScreen(presentation: .sheet)
            .preferredColorScheme(.light)
    }
}
