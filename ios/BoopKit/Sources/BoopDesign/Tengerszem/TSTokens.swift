import SwiftUI

// ATLAS · Tengerszem — design experiment (mezo-r36n9.432). One kit for the whole look: tokens here, shapes,
// surfaces, the mist plate, charts, the header and the bottom bar in the sibling files.
//
// The idea in one line: the day is a landscape seen across a still mountain lake. Mist carries the mood (the
// plate at the top of every page), frosted glass is reserved for what floats (header, bar, sheets), and the
// facts sit on calm solid ground in strong slate ink. Sage is the one action colour on every page; each page
// adds its own weather tint.

/// The look switch. `tengerszem` turns the new shell, header, bar and page faces on; `eredeti` is the shipped look.
public enum TSLook: String, Sendable, CaseIterable {
    case eredeti, tengerszem
    public static let storageKey = "boop.look"
    /// Read once at launch (`-look tengerszem`), then by every kit part. The root is rebuilt when it changes.
    nonisolated(unsafe) public static var current: TSLook = .eredeti
    public static var on: Bool { current == .tengerszem }
}

extension EnvironmentValues {
    @Entry public var tsLook: TSLook = .eredeti
}

/// Colours, spacing, radii. Every colour answers in light (dawn mist) and dark (night lake).
public enum TS {
    private static func c(_ hex: UInt32, _ a: Double = 1) -> Color {
        Color(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
              blue: Double(hex & 0xFF) / 255, opacity: a)
    }
    private static func dyn(light: UInt32, dark: UInt32, la: Double = 1, da: Double = 1) -> Color {
        Color.vk(c(dark, da), light: c(light, la))
    }

    // Ground and surfaces
    /// The page ground: fog white / deep lake.
    public static let ground = dyn(light: 0xF1F5F4, dark: 0x10181C)
    /// Round 2: a thin fog veil over the photograph, for sub-pages that used to paint a solid ground.
    public static let groundVeil = dyn(light: 0xF1F5F4, dark: 0x10181C, la: 0.34, da: 0.45)
    /// Round 2: the shore is glass too — a translucent white (light) / slate (dark) wash; the backdrop shows
    /// through it. Use `tsGlass` for real frosted panes; this colour is for plain fills inside them.
    public static let shore = dyn(light: 0xFFFFFF, dark: 0x22303A, la: 0.55, da: 0.50)
    /// Nested glass: fields, rows and inactive chips inside a pane.
    public static let well = dyn(light: 0xFFFFFF, dark: 0xFFFFFF, la: 0.46, da: 0.08)
    public static let hairline = dyn(light: 0x22313A, dark: 0xE9F0EE, la: 0.10, da: 0.10)
    public static let track = dyn(light: 0x22313A, dark: 0xE9F0EE, la: 0.08, da: 0.10)

    // Ink
    public static let ink = dyn(light: 0x2F3E46, dark: 0xEEF3F2)
    public static let ink2 = dyn(light: 0x4A5B63, dark: 0xBFCCCD)
    public static let ink3 = dyn(light: 0x5C6C74, dark: 0x8A9DA1)

    // The action colour (sage) and its companions
    /// Fills: primary buttons, the selected pebble, filled gauge rings.
    public static let sage = dyn(light: 0x5E8B7E, dark: 0x86B8A9)
    /// Text and line icons in sage on the ground (AA).
    public static let sageText = dyn(light: 0x3F6A5E, dark: 0x9CCDBE)
    /// A soft sage wash behind selected or calm-positive things.
    public static let sageSoft = dyn(light: 0x5E8B7E, dark: 0x86B8A9, la: 0.18, da: 0.22)
    /// Text on a sage fill.
    public static let onSage = dyn(light: 0xFFFFFF, dark: 0x0D1B18)

    // The weather tints: decorative fills and their AA text partners
    public static let sky = dyn(light: 0xA7C7E7, dark: 0xA7C7E7)
    public static let skyText = dyn(light: 0x3A6791, dark: 0xA9CCEE)
    public static let blush = dyn(light: 0xE8AEB7, dark: 0xE8AEB7)
    public static let blushText = dyn(light: 0xA24A5A, dark: 0xF0BDC6)
    public static let sand = dyn(light: 0xE4CBA8, dark: 0xE4CBA8)
    public static let sandText = dyn(light: 0x7A6636, dark: 0xE3D3B2)
    public static let slate = dyn(light: 0x2F3E46, dark: 0xC9D6D8)

    // Data hues — one hue per domain, the same as the page weathers, tuned to read as fills on the ground and on the shore (≥ 3 : 1, WCAG non-text contrast) in both looks
    /// Load and training: lake stone.
    public static let stone = dyn(light: 0x6B8290, dark: 0xB4C5CC)
    public static let stoneLight = dyn(light: 0xA9B9C2, dark: 0xCFDCE0)
    public static let stoneText = dyn(light: 0x3E5562, dark: 0xC3D2D7)
    /// Recovery: moss — the sage of the action colour, a step lighter so dark ink still reads on it.
    public static let moss = dyn(light: 0x5E8B7E, dark: 0x86B8A9)
    public static let mossLight = dyn(light: 0x9FC2B7, dark: 0xB0D6CA)
    /// Sleep and mind: the dusk sky.
    public static let dusk = dyn(light: 0x6E95C2, dark: 0xA7C7E7)
    public static let duskLight = dyn(light: 0xA7C7E7, dark: 0xC4DAF0)
    public static let duskText = dyn(light: 0x34608A, dark: 0xA9CCEE)
    /// Food: ochre, the deeper sand.
    public static let ochre = dyn(light: 0xB98057, dark: 0xE6B795)
    public static let ochreLight = dyn(light: 0xE8C4A8, dark: 0xF0D2BC)
    public static let ochreText = dyn(light: 0x80502F, dark: 0xF0C8AA)
    /// Protein, and the fill behind "look at this": a deeper blush.
    public static let rose = dyn(light: 0xC47C89, dark: 0xE8AEB7)

    /// Attention without alarm (a thing to look at): blush. Real problems use `blushText` + an icon, never red.
    public static let notice = blushText

    // Spacing (4-pt grid) and radii
    public static let margin: CGFloat = 20
    public static let gap: CGFloat = 16
    public static let gapL: CGFloat = 28
    /// Round 6 (spatial order): the one inner inset of every card, and the one vertical rhythm inside a card.
    public static let pad: CGFloat = 16
    public static let stack: CGFloat = 12
    /// The door picture and the small gauge: one size everywhere so stacked doors read as a list.
    public static let picture: CGFloat = 56
    public static let rChip: CGFloat = 12
    public static let rInner: CGFloat = 14
    public static let rCard: CGFloat = 22
    public static let rSheet: CGFloat = 34
    /// The smallest touch target.
    public static let touch: CGFloat = 44
}

/// The five main pages: each has its own weather over the same lake.
public enum TSWeather: String, Sendable, CaseIterable {
    case ma, etel, naplo, edzes, test

    /// The page's tint for charts and the plate's glow.
    public var tint: Color {
        switch self {
        case .ma: TS.sage
        case .etel: TS.sand
        case .naplo: TS.sky
        case .edzes: TS.slate
        case .test: TS.blush
        }
    }
    /// The tint's AA text partner.
    public var tintText: Color {
        switch self {
        case .ma: TS.sageText
        case .etel: TS.sandText
        case .naplo: TS.skyText
        case .edzes: TS.ink
        case .test: TS.blushText
        }
    }
    /// Bundled plate image (light; the dark one has the `-d` suffix). Missing → the drawn plate.
    public var plateAsset: String { "ts-plate-\(rawValue)" }
    /// Round 2: the tall full-bleed photograph behind the whole page (light and dark in one image set).
    public var backdropAsset: String { "ts-bg-\(rawValue)" }
}

/// Motion tokens. Calm, water-damped springs; nothing bounces twice.
public enum TSMotion {
    /// 100–180 ms: presses, toggles, chip selection.
    public static let micro: Animation = .easeOut(duration: 0.14)
    /// 180–300 ms: a component changes state (expand, select a day, a gauge settles).
    public static let component: Animation = .spring(response: 0.30, dampingFraction: 0.86)
    /// 250–400 ms: navigation-level moves (tab change, the bar folding, a page opening).
    public static let nav: Animation = .spring(response: 0.40, dampingFraction: 0.88)
    /// The fog: slow cross-dissolves of plates and skeleton → content.
    public static let fog: Animation = .easeInOut(duration: 0.45)
    /// A ridge line drawing itself in.
    public static let draw: Animation = .easeOut(duration: 0.80)
    /// Staggered entrance step between siblings.
    public static let stagger: Double = 0.045
    /// A gauge's water following a finger (scrub, drag): almost no lag, no overshoot.
    public static let follow: Animation = .spring(response: 0.15, dampingFraction: 0.95)
    /// A gauge filling to its value: slower than a component, so the level reads as water settling.
    public static let fill: Animation = .spring(response: 0.70, dampingFraction: 0.82)
    /// One ring of a tap ripple spreading out on the water.
    public static let ripple: Animation = .easeOut(duration: 0.90)
}

/// Type roles. System faces only (full Dynamic Type, Hungarian accents): New York for names and for Atlas's own
/// voice, SF for facts. The split is the point: *interpretation reads as serif, evidence as sans*.
public enum TSType {
    /// "ATLAS" — small tracked caps.
    public static let wordmark: Font = .system(.caption, design: .default).weight(.semibold)
    /// The page name: large italic serif.
    public static let pageTitle: Font = .system(.largeTitle, design: .serif).weight(.regular).italic()
    /// The compact header's page name.
    public static let pageTitleSmall: Font = .system(.title3, design: .serif).weight(.regular).italic()
    /// Atlas's headline sentence on a page.
    public static let voiceL: Font = .system(.title2, design: .serif).weight(.regular)
    /// Atlas's running voice: observations, explanations.
    public static let voice: Font = .system(.body, design: .serif)
    /// Section names on the open ground.
    /// Round 2: section names in the reference's sturdy sans (Atlas's voice keeps the serif).
    public static let section: Font = .system(.title3, design: .default).weight(.semibold)
    /// The reference's panel title (used upper-cased and tracked, `tsPanelTitle`).
    public static let panel: Font = .system(.footnote, design: .default).weight(.semibold)
    /// The one big number of a page.
    public static let hero: Font = .system(size: 56, weight: .light, design: .default).monospacedDigit()
    /// Big numbers inside tiles.
    public static let number: Font = .system(.title, design: .default).weight(.regular).monospacedDigit()
    public static let numberS: Font = .system(.title3, design: .default).weight(.medium).monospacedDigit()
    /// Tracked caps labels above values.
    public static let eyebrow: Font = .system(.caption2, design: .default).weight(.semibold)
    public static let body: Font = .body
    public static let bodyStrong: Font = .body.weight(.semibold)
    public static let label: Font = .subheadline
    public static let labelStrong: Font = .subheadline.weight(.semibold)
    public static let small: Font = .footnote
    public static let button: Font = .body.weight(.semibold)
}

extension View {
    /// Tracked caps eyebrow in the third ink.
    public func tsEyebrow(_ color: Color = TS.ink3) -> some View {
        font(TSType.eyebrow).tracking(1.4).textCase(.uppercase).foregroundStyle(color)
    }
}
