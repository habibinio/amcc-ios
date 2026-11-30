import SwiftUI

extension Color {
    /// 0xRRGGBB in sRGB.
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}

/// The web member app's palette, value for value (its :root tokens), so the
/// two apps read as one. Contrast was measured there; keep the pairs as they are.
enum Theme {
    static let ink = Color(hex: 0x16232F)
    static let inkSoft = Color(hex: 0x4A5B6B)
    static let inkFaint = Color(hex: 0x5E6B79)
    static let paper = Color(hex: 0xF6F2E9)
    static let card = Color(hex: 0xFFFDF8)
    static let rule = Color(hex: 0xDCD4C4)
    static let hair = Color(hex: 0xE7E0D2)
    /// The logo navy, sampled from logo.jpg. Splash, card, tab bar.
    static let deep = Color(hex: 0x213F59)
    static let gold = Color(hex: 0xB08A1C)
    static let goldLit = Color(hex: 0xE8C25A)
    static let goldWash = Color(hex: 0xF7EBC9)
    static let goldInk = Color(hex: 0x8C6109)
    static let band = Color(hex: 0xFAF2DF)

    static let sisters = Color(hex: 0x7B3A96)
    static let brothers = Color(hex: 0x0E6A80)
    static let open = Color(hex: 0x12703F)
    static let live = Color(hex: 0xC6392A)
    static let sistersWash = Color(hex: 0xF1E9F4)
    static let brothersWash = Color(hex: 0xE3EFF1)
    static let openWash = Color(hex: 0xE5F1E9)
    static let privateWash = Color(hex: 0xECE7DB)
    static let liveWash = Color(hex: 0xFDF1ED)

    /// Text on the navy card and band.
    static let onNavy = Color(hex: 0xFBF7EE)
    static let onNavySoft = Color(hex: 0xAEC1D0)
    static let cardCream = Color(hex: 0xFBF7EE)

    /// The sign-in screen's button and error colours.
    static let splashButton = Color(hex: 0xD9B85E)
    static let splashButtonText = Color(hex: 0x0C2233)
    static let splashSoft = Color(hex: 0xB9CBDA)
    static let splashError = Color(hex: 0xFFD7CF)

    static func ink(for audience: Audience) -> Color {
        switch audience {
        case .sisters: return sisters
        case .brothers: return brothers
        case .everyone: return open
        }
    }

    static func wash(for audience: Audience) -> Color {
        switch audience {
        case .sisters: return sistersWash
        case .brothers: return brothersWash
        case .everyone: return openWash
        }
    }

    /// The thin bar at the left of a calendar row.
    static func category(_ category: CalendarItem.Category) -> Color {
        switch category {
        case .pool: return brothers
        case .classes: return gold
        case .events: return deep
        }
    }
}

/// The staff portal's and the desk assistant's colours ("CLEAN LOOK",
/// demo/amcc.html and desk-assistant/src/ui/index.html, 2026-11-24), value for
/// value, so the app's sign-in screen is the same screen as theirs.
enum Portal {
    /// The logo navy: the sign-in panel behind the logo.
    static let brand = Color(hex: 0x1F3F58)
    /// The action colour: buttons, links, the focused field.
    static let navy = Color(hex: 0x22578A)
    static let navyPressed = Color(hex: 0x1C4A76)
    static let bg = Color(hex: 0xF3F5F8)
    static let card = Color.white
    static let surface2 = Color(hex: 0xEEF2F6)
    static let ink = Color(hex: 0x132536)
    static let text = Color(hex: 0x1D3043)
    static let muted = Color(hex: 0x526578)
    static let light = Color(hex: 0x5F7184)
    static let border = Color(hex: 0xDFE5EC)
    static let borderLight = Color(hex: 0xE9EDF2)
    static let red = Color(hex: 0xC23B3B)
    static let redBg = Color(hex: 0xFCEBEB)
    static let green = Color(hex: 0x137A42)
    static let greenBg = Color(hex: 0xE6F4EC)
    /// Text on the logo navy under the headline (7.3:1 on `brand`).
    static let onBrandSoft = Color(hex: 0xC9D4DE)
}

enum Fonts {
    /// Georgia, as on the web app, scaling with the reader's text size.
    static func serif(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("Georgia", size: size, relativeTo: style)
    }

    /// Georgia Bold: the portal's sign-in headline (Merriweather there).
    static func serifBold(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("Georgia-Bold", size: size, relativeTo: style)
    }

    /// The member number is a number, not prose: even digit widths.
    static func mono(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold, design: .monospaced)
    }
}
