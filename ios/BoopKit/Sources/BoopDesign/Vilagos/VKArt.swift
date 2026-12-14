import SwiftUI

// Atrium round 3/c (owner, 2026-12-14: „cseréljük már le ezeket”): every painted 3D picture of the app (plates,
// suns, batteries, cherries, macro drops…) is drawn on the Atrium skin as the reference's raised icon tile — sage with a
// white line glyph or ivory with a sage glyph. Off the Atrium skin, or for a picture with no mapping, the picture.

/// The reference's 3D app-icon tile.
public struct VKArtTile: View {
    let symbol: String
    var sage: Bool
    var size: CGFloat
    public init(symbol: String, sage: Bool = true, size: CGFloat = 52) { self.symbol = symbol; self.sage = sage; self.size = size }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
        ZStack {
            shape.fill(sage ? Color(hex: 0x56694F) : Color(hex: 0xCFC6B6)).offset(y: max(1.5, size * 0.055))
            shape.fill(LinearGradient(colors: sage ? [Color(hex: 0x97AB8F), Color(hex: 0x6E8667)]
                                                   : [Color(hex: 0xFFFDF8), Color(hex: 0xECE5D9)],
                                      startPoint: .top, endPoint: .bottom))
            shape.inset(by: size * 0.03)
                .fill(LinearGradient(colors: [.white.opacity(sage ? 0.38 : 0.85), .white.opacity(0)], startPoint: .top, endPoint: .center))
            shape.strokeBorder(LinearGradient(colors: [.white.opacity(sage ? 0.75 : 1), .white.opacity(sage ? 0.12 : 0.4)],
                                              startPoint: .top, endPoint: .bottom), lineWidth: max(0.8, size * 0.02))
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: sage ? .light : .regular))
                .foregroundStyle(sage ? Color.white : Color(hex: 0x5C6C55))
        }
        .frame(width: size, height: size)
        .compositingGroup()
        .shadow(color: Color(hex: 0x4A3E28).opacity(0.24), radius: size * 0.09, y: size * 0.07)
        .accessibilityHidden(true)
    }
}

/// Drop-in for `Image(name).resizable().scaledToFit()`.
public struct VKPicture: View {
    let name: String
    public init(_ name: String) { self.name = name }

    public var body: some View {
        if VKSkin.atrium, let m = Self.tile(for: name) {
            GeometryReader { g in
                VKArtTile(symbol: m.0, sage: m.1, size: min(g.size.width, g.size.height, 92) * 0.86)
                    .frame(width: g.size.width, height: g.size.height)
            }
        } else {
            Image(name).resizable().scaledToFit()
        }
    }

    /// Accepts the asset name with or without its "kaja-" prefix.
    public static func tile(for name: String) -> (String, Bool)? {
        map[name.hasPrefix("kaja-") ? String(name.dropFirst(5)) : name]
    }

    /// picture (without "kaja-") → (glyph, sage tile?)
    static let map: [String: (String, Bool)] = [
        "ikon-target": ("scope", true), "ikon-question": ("questionmark", false),
        "ikon-trend": ("chart.line.uptrend.xyaxis", true), "ikon-checkin": ("face.smiling", true),
        "ikon-sleep": ("moon.zzz", true), "ikon-deep-sleep": ("moon.zzz.fill", true),
        "ikon-sleep-time": ("bed.double", false), "ikon-bed": ("bed.double", false),
        "ikon-load": ("flame", true), "ikon-recovery": ("leaf", true), "ikon-steps": ("figure.walk", false),
        "ikon-ball": ("figure.run", true), "ikon-journal": ("book.closed", true),
        "ikon-morning": ("sun.horizon", false), "ikon-evening": ("moon.stars", false),
        "ikon-gear": ("gearshape", false), "ikon-mic": ("mic", true), "ikon-photo": ("camera", true),
        "ikon-gallery": ("photo", false), "ikon-chat": ("bubble.left", true), "ikon-search": ("magnifyingglass", false),
        "ikon-heart-rate": ("heart", true), "ikon-hrv": ("waveform.path.ecg", false), "ikon-ecg": ("waveform.path.ecg", false),
        "ikon-supplements": ("pills", false), "ikon-caffeine": ("cup.and.saucer", false), "ikon-weight": ("scalemass", false),
        "ikon-body-fat": ("percent", false), "ikon-bell": ("bell", false), "ikon-barcode": ("barcode.viewfinder", false),
        "ikon-text": ("text.alignleft", false), "ikon-file": ("doc", false), "ikon-facts": ("list.bullet", false),
        "ikon-memory": ("brain", true), "ikon-experts": ("person.3", false), "ikon-swim": ("figure.pool.swim", true),
        "ikon-cycling": ("figure.outdoor.cycle", true), "ikon-hike": ("figure.hiking", true),
        "ikon-yoga": ("figure.mind.and.body", true), "ikon-react-good": ("hand.thumbsup", true),
        "ikon-react-bad": ("hand.thumbsdown", false), "ikon-react-neutral": ("minus", false),
        // food
        "meal-main": ("fork.knife", true), "meal-breakfast": ("cup.and.saucer", false), "meal-drink": ("mug", false),
        "meal-snack": ("carrot", false), "water": ("drop", false), "plants": ("leaf", true),
        "macro-kcal": ("flame", false), "macro-protein": ("fish", false), "macro-carbs": ("takeoutbag.and.cup.and.straw", false),
        "macro-fat": ("drop.halffull", false), "macro-balance": ("chart.pie", true), "protein": ("fish", false),
        "search-recipe": ("book.closed", true), "search-usual": ("arrow.counterclockwise", false),
        "search-pantry": ("cabinet", false), "veg-fruit": ("carrot", true), "fiber": ("leaf", false),
        "sugar": ("cube", false), "salt": ("circle.grid.3x3", false), "glucose-spike": ("chart.line.uptrend.xyaxis", false),
        // training
        "edzes-dumbbell": ("dumbbell", true), "edzes-barbell": ("dumbbell", true), "edzes-calendar": ("calendar", false),
        "edzes-blocks": ("square.stack.3d.up", false), "edzes-bolt": ("bolt", true), "edzes-check": ("checkmark", true),
        "edzes-flame": ("flame", false), "edzes-medal": ("medal", true), "edzes-note": ("note.text", false),
        "edzes-play": ("play.fill", true), "edzes-run": ("figure.run", true), "edzes-skip": ("forward", false),
        "edzes-spark": ("sparkles", false), "edzes-star": ("star", false), "edzes-swap": ("arrow.triangle.2.circlepath", false),
        "edzes-timer": ("timer", false), "edzes-trophy": ("trophy", true),
    ]
}
