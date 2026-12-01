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

/// The staff portal's palette ("CLEAN LOOK", demo/amcc.html :root, 2026-11-24),
/// value for value, so the app, the portal and the desk assistant read as one:
/// white cards on a cool grey page, the logo navy for brand moments, one blue
/// for every action. The portal retired the old gold (it came from a made-up
/// monogram); as there, the gold names below now hold blues and the portal's
/// amber, so every screen that still says "gold" stays readable.
/// Every text/background pair here is 4.5:1 or better.
enum Theme {
    static let ink = Color(hex: 0x132536)
    /// Secondary text (the portal's --text-muted): 6.0:1 on white.
    static let inkSoft = Color(hex: 0x526578)
    /// Past items and faint labels: 5.0:1 on white.
    static let inkFaint = Color(hex: 0x5F7184)
    /// The page behind the cards (--bg).
    static let paper = Color(hex: 0xF3F5F8)
    static let card = Color.white
    static let surface2 = Color(hex: 0xEEF2F6)
    /// Card borders (--border) and hairlines (--border-light).
    static let rule = Color(hex: 0xDFE5EC)
    static let hair = Color(hex: 0xE9EDF2)
    /// The logo navy (--brand): the membership card, the brand panels.
    static let deep = Color(hex: 0x1F3F58)
    /// The action colour (--navy): buttons, links, the tint, selected chips.
    /// White on it is 7.5:1.
    static let action = Color(hex: 0x22578A)
    static let actionPressed = Color(hex: 0x1C4A76)

    /// --gold-dark, a mid brand blue.
    static let gold = Color(hex: 0x2F6A9C)
    /// --gold, the pale brand blue: small labels on the logo navy (8.3:1).
    static let goldLit = Color(hex: 0xD3E2EF)
    /// The portal's amber, for "needs attention" (5.1:1).
    static let goldWash = Color(hex: 0xFBF1DE)
    static let goldInk = Color(hex: 0x8F5C0B)
    static let band = Color(hex: 0xE7EFF7)

    /// The portal's schedule notes: sisters' sessions rose, brothers' blue,
    /// everyone else grey (.sched-note.women / .men / .other).
    static let sisters = Color(hex: 0xA2376F)
    static let brothers = Color(hex: 0x225D9C)
    static let open = Color(hex: 0x137A42)
    static let live = Color(hex: 0xC23B3B)
    static let sistersWash = Color(hex: 0xF7E8F0)
    static let brothersWash = Color(hex: 0xE3ECF7)
    static let openWash = Color(hex: 0xE6F4EC)
    static let privateWash = Color(hex: 0xEEF1F4)
    static let liveWash = Color(hex: 0xFCEBEB)

    /// Text on the logo navy.
    static let onNavy = Color.white
    static let onNavySoft = Color(hex: 0xC9D4DE)
    /// Behind the barcode: plain white scans best.
    static let cardCream = Color.white

    /// The white button on the navy panels, with navy words (10.9:1).
    static let splashButton = Color.white
    static let splashButtonText = Color(hex: 0x1F3F58)
    static let splashSoft = Color(hex: 0xC9D4DE)
    static let splashError = Color(hex: 0xF8C9C9)

    static func ink(for audience: Audience) -> Color {
        switch audience {
        case .sisters: return sisters
        case .brothers: return brothers
        case .everyone: return inkSoft
        }
    }

    static func wash(for audience: Audience) -> Color {
        switch audience {
        case .sisters: return sistersWash
        case .brothers: return brothersWash
        case .everyone: return privateWash
        }
    }

    /// The thin bar at the left of a calendar row.
    static func category(_ category: CalendarItem.Category) -> Color {
        switch category {
        case .pool: return Color(hex: 0x2C6AA3)
        case .classes: return open
        case .events: return goldInk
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
