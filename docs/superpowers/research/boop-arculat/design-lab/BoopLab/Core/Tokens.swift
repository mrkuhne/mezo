import SwiftUI

// The five directions of the exploration. Everything a concept needs to look like itself lives in its
// `Palette` and in the type helpers below; layout lives in Concepts/<letter>/.

enum Concept: String, CaseIterable, Identifiable {
    case a = "A", b = "B", c = "C", d = "D", e = "E"
    var id: String { rawValue }

    var name: String {
        switch self {
        case .a: "Carbon Ledger"
        case .b: "Graphite Atelier"
        case .c: "Kinetic Line"
        case .d: "Bioform Atlas"
        case .e: "Daily Print"
        }
    }
    var magyar: String {
        switch self {
        case .a: "Szén-főkönyv"
        case .b: "Grafitműhely"
        case .c: "Mozgásvonal"
        case .d: "Élő térkép"
        case .e: "Napi lenyomat"
        }
    }
    var egySzo: String {
        switch self {
        case .a: "Mérőlap"
        case .b: "Galéria"
        case .c: "Plakát"
        case .d: "Atlasz"
        case .e: "Újság"
        }
    }
}

enum LabTab: String, CaseIterable, Identifiable {
    case ma, naplo, edzes, test
    var id: String { rawValue }
    var title: String {
        switch self {
        case .ma: "Ma"
        case .naplo: "Napló"
        case .edzes: "Edzés"
        case .test: "Test"
        }
    }
}

/// What a screen shows instead of its content. Mirrors the states the shipped app has.
enum LabDataState: String, CaseIterable, Identifiable {
    case normal, loading, empty, offline, error
    var id: String { rawValue }
    var title: String {
        switch self {
        case .normal: "Adattal"
        case .loading: "Betöltés"
        case .empty: "Üres"
        case .offline: "Hálózat nélkül"
        case .error: "Hiba"
        }
    }
}

struct Palette {
    var paper: Color      // page ground
    var plate: Color      // raised sheet / artwork plate / sheet ground
    var ink: Color        // primary text and marks
    var graphite: Color   // secondary text
    var faint: Color      // tertiary text, inactive marks
    var hair: Color       // hairlines
    var load: Color       // blue = load, effort, "live"
    var recovery: Color   // green = recovery, rest
    var loadTint: Color
    var recoveryTint: Color
    var inverse: Color    // ground of an inverted block (C's black bands, primary buttons)
    var onInverse: Color  // text on an inverted block
    var isDark: Bool
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: alpha)
    }
}

extension Concept {
    func palette(dark: Bool) -> Palette {
        switch (self, dark) {
        case (.a, false):
            Palette(paper: Color(hex: 0xF7F7F4), plate: .white, ink: Color(hex: 0x111111), graphite: Color(hex: 0x565A5E),
                    faint: Color(hex: 0x9A9DA1), hair: Color(hex: 0x111111, alpha: 0.14), load: Color(hex: 0x1F45D6),
                    recovery: Color(hex: 0x0B7A5C), loadTint: Color(hex: 0x1F45D6, alpha: 0.10),
                    recoveryTint: Color(hex: 0x0B7A5C, alpha: 0.10), inverse: Color(hex: 0x111111), onInverse: Color(hex: 0xF7F7F4), isDark: false)
        case (.a, true):
            Palette(paper: Color(hex: 0x0E0F11), plate: Color(hex: 0x17191C), ink: Color(hex: 0xEDEDE8), graphite: Color(hex: 0xA3A7AC),
                    faint: Color(hex: 0x6B6F74), hair: Color(hex: 0xEDEDE8, alpha: 0.16), load: Color(hex: 0x7D96FF),
                    recovery: Color(hex: 0x4CC9A0), loadTint: Color(hex: 0x7D96FF, alpha: 0.16),
                    recoveryTint: Color(hex: 0x4CC9A0, alpha: 0.16), inverse: Color(hex: 0xEDEDE8), onInverse: Color(hex: 0x0E0F11), isDark: true)
        case (.b, false):
            Palette(paper: Color(hex: 0xF2F0EA), plate: Color(hex: 0xF8F7F3), ink: Color(hex: 0x1A1A18), graphite: Color(hex: 0x5A5B58),
                    faint: Color(hex: 0x9C9B95), hair: Color(hex: 0x1A1A18, alpha: 0.13), load: Color(hex: 0x2438B8),
                    recovery: Color(hex: 0x2F6B58), loadTint: Color(hex: 0x2438B8, alpha: 0.09),
                    recoveryTint: Color(hex: 0x2F6B58, alpha: 0.10), inverse: Color(hex: 0x1A1A18), onInverse: Color(hex: 0xF2F0EA), isDark: false)
        case (.b, true):
            Palette(paper: Color(hex: 0x111210), plate: Color(hex: 0x171816), ink: Color(hex: 0xEBE8DF), graphite: Color(hex: 0xA5A49D),
                    faint: Color(hex: 0x6E6D68), hair: Color(hex: 0xEBE8DF, alpha: 0.15), load: Color(hex: 0x8E9BFF),
                    recovery: Color(hex: 0x74BFA3), loadTint: Color(hex: 0x8E9BFF, alpha: 0.15),
                    recoveryTint: Color(hex: 0x74BFA3, alpha: 0.15), inverse: Color(hex: 0xEBE8DF), onInverse: Color(hex: 0x111210), isDark: true)
        case (.c, false):
            Palette(paper: Color(hex: 0xF7F7F4), plate: .white, ink: Color(hex: 0x111111), graphite: Color(hex: 0x55585C),
                    faint: Color(hex: 0x9A9DA1), hair: Color(hex: 0x111111, alpha: 0.16), load: Color(hex: 0x285BE7),
                    recovery: Color(hex: 0x0B7A5C), loadTint: Color(hex: 0x285BE7, alpha: 0.12),
                    recoveryTint: Color(hex: 0x0B7A5C, alpha: 0.12), inverse: Color(hex: 0x111111), onInverse: Color(hex: 0xF7F7F4), isDark: false)
        case (.c, true):
            Palette(paper: Color(hex: 0x0C0C0D), plate: Color(hex: 0x161618), ink: Color(hex: 0xF2F2EE), graphite: Color(hex: 0xA6A9AD),
                    faint: Color(hex: 0x6A6D71), hair: Color(hex: 0xF2F2EE, alpha: 0.18), load: Color(hex: 0x6C8CFF),
                    recovery: Color(hex: 0x3FBF95), loadTint: Color(hex: 0x6C8CFF, alpha: 0.18),
                    recoveryTint: Color(hex: 0x3FBF95, alpha: 0.18), inverse: Color(hex: 0xF2F2EE), onInverse: Color(hex: 0x0C0C0D), isDark: true)
        case (.d, false):
            Palette(paper: Color(hex: 0xF5F6F4), plate: Color(hex: 0xFBFCFA), ink: Color(hex: 0x14171A), graphite: Color(hex: 0x555B60),
                    faint: Color(hex: 0x979DA1), hair: Color(hex: 0x14171A, alpha: 0.14), load: Color(hex: 0x1B3A6B),
                    recovery: Color(hex: 0x0B7A5C), loadTint: Color(hex: 0xDDE3EC), recoveryTint: Color(hex: 0xDCEAE4),
                    inverse: Color(hex: 0x14171A), onInverse: Color(hex: 0xF5F6F4), isDark: false)
        case (.d, true):
            Palette(paper: Color(hex: 0x0F1214), plate: Color(hex: 0x161A1D), ink: Color(hex: 0xE6EAE8), graphite: Color(hex: 0xA0A8AC),
                    faint: Color(hex: 0x687075), hair: Color(hex: 0xE6EAE8, alpha: 0.16), load: Color(hex: 0x8FA9D6),
                    recovery: Color(hex: 0x5CC7A2), loadTint: Color(hex: 0x8FA9D6, alpha: 0.16),
                    recoveryTint: Color(hex: 0x5CC7A2, alpha: 0.16), inverse: Color(hex: 0xE6EAE8), onInverse: Color(hex: 0x0F1214), isDark: true)
        case (.e, false):
            Palette(paper: Color(hex: 0xEFEBE2), plate: Color(hex: 0xF6F3EC), ink: Color(hex: 0x15140F), graphite: Color(hex: 0x5E5A52),
                    faint: Color(hex: 0x9D988D), hair: Color(hex: 0x15140F, alpha: 0.18), load: Color(hex: 0x0D4FBF),
                    recovery: Color(hex: 0x0B6E52), loadTint: Color(hex: 0x0D4FBF, alpha: 0.12),
                    recoveryTint: Color(hex: 0x0B6E52, alpha: 0.12), inverse: Color(hex: 0x15140F), onInverse: Color(hex: 0xEFEBE2), isDark: false)
        case (.e, true):
            Palette(paper: Color(hex: 0x14130F), plate: Color(hex: 0x1B1A15), ink: Color(hex: 0xEDE7D9), graphite: Color(hex: 0xA8A294),
                    faint: Color(hex: 0x716C61), hair: Color(hex: 0xEDE7D9, alpha: 0.18), load: Color(hex: 0x7FA2F2),
                    recovery: Color(hex: 0x5DBF9B), loadTint: Color(hex: 0x7FA2F2, alpha: 0.16),
                    recoveryTint: Color(hex: 0x5DBF9B, alpha: 0.16), inverse: Color(hex: 0xEDE7D9), onInverse: Color(hex: 0x14130F), isDark: true)
        }
    }
}

// MARK: - Environment

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = Concept.b.palette(dark: false)
}
private struct ConceptKey: EnvironmentKey { static let defaultValue = Concept.b }
private struct DataStateKey: EnvironmentKey { static let defaultValue = LabDataState.normal }

extension EnvironmentValues {
    var pal: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
    var concept: Concept {
        get { self[ConceptKey.self] }
        set { self[ConceptKey.self] = newValue }
    }
    var dataState: LabDataState {
        get { self[DataStateKey.self] }
        set { self[DataStateKey.self] = newValue }
    }
}

// MARK: - Type
// Only faces that ship with iOS, so nothing has to be licensed or embedded for the comparison.
// Every helper scales with Dynamic Type (relativeTo:).

enum Avenir: String {
    case ultraLight = "AvenirNext-UltraLight", regular = "AvenirNext-Regular", medium = "AvenirNext-Medium"
    case demi = "AvenirNext-DemiBold", bold = "AvenirNext-Bold", heavy = "AvenirNext-Heavy"
    case italic = "AvenirNext-Italic", demiItalic = "AvenirNext-DemiBoldItalic"
}

enum AvenirCondensed: String {
    case regular = "AvenirNextCondensed-Regular", medium = "AvenirNextCondensed-Medium"
    case demi = "AvenirNextCondensed-DemiBold", bold = "AvenirNextCondensed-Bold", heavy = "AvenirNextCondensed-Heavy"
    case demiItalic = "AvenirNextCondensed-DemiBoldItalic", heavyItalic = "AvenirNextCondensed-HeavyItalic"
}

extension Font {
    static func avenir(_ size: CGFloat, _ face: Avenir = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(face.rawValue, size: size, relativeTo: style)
    }
    static func condensed(_ size: CGFloat, _ face: AvenirCondensed = .bold, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(face.rawValue, size: size, relativeTo: style)
    }
    /// New York, the system serif.
    static func serif(_ size: CGFloat, _ weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        .system(size: UIFontMetrics(forTextStyle: style.ui).scaledValue(for: size), weight: weight, design: .serif)
    }
    /// SF Pro with tabular figures.
    static func sf(_ size: CGFloat, _ weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        .system(size: UIFontMetrics(forTextStyle: style.ui).scaledValue(for: size), weight: weight).monospacedDigit()
    }
    /// SF Mono, for measurement labels.
    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .caption) -> Font {
        .system(size: UIFontMetrics(forTextStyle: style.ui).scaledValue(for: size), weight: weight, design: .monospaced)
    }
}

extension Font.TextStyle {
    var ui: UIFont.TextStyle {
        switch self {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        default: .body
        }
    }
}

extension View {
    /// Small capital label with tracking, the common "eyebrow" of every concept.
    func eyebrow(_ font: Font, tracking: CGFloat = 1.2) -> some View {
        self.font(font).textCase(.uppercase).tracking(tracking)
    }
}

/// Deterministic random numbers, so procedural artwork is identical on every launch and in every screenshot.
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
    mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * unit() }
    /// Approximately normal, mean 0, deviation 1.
    mutating func gauss() -> Double { (unit() + unit() + unit() + unit() - 2) * 1.732 }
}
