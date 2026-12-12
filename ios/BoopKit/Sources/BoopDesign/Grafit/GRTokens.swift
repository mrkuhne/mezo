import SwiftUI

// Atlas — Graphite & Living Forms (mezo-r36n9.419; the owner's final art direction, 2026-12-12, brief in
// docs/superpowers/research/boop-arculat/16-atlas-graphite-megbizas.md).
//
// The look of the four main pages: a mineral paper ground, graphite ink, fine-line engraved illustrations with a
// restrained deep green and ocean blue, open sections divided by hairlines, precision instruments. The tokens below
// are the main pages' own set: every pair carries its light and its dark answer (the dark mode is built from
// graphite, deep petrol, deep green and chalk — it is not the light mode inverted), and `GRTokensTests` measures the
// text pairs against WCAG 4.5 : 1. The deeper pages keep the Living Atlas palette (`AT`), which is a shade away.

/// One colour of the Graphite palette with its light and its dark answer.
public struct GRPair: Sendable, Equatable {
    public let light: UInt32
    public let dark: UInt32
    public init(_ light: UInt32, _ dark: UInt32) { self.light = light; self.dark = dark }
    public var color: Color { Color.vk(AT.rgb(dark), light: AT.rgb(light)) }

    /// Relative luminance (WCAG) of one of the two answers.
    public func luminance(dark isDark: Bool) -> Double {
        let hex = isDark ? dark : light
        func lin(_ v: UInt32) -> Double {
            let c = Double(v) / 255
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * lin((hex >> 16) & 0xFF) + 0.7152 * lin((hex >> 8) & 0xFF) + 0.0722 * lin(hex & 0xFF)
    }
    /// WCAG contrast of this colour as text on `ground`, in one mode.
    public func contrast(on ground: GRPair, dark isDark: Bool) -> Double {
        let a = luminance(dark: isDark), b = ground.luminance(dark: isDark)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}

public enum GR {
    /// The palette as pairs (the tests read these; views read the colours below).
    public enum P {
        // grounds
        public static let canvas = GRPair(0xF4F4EF, 0x121817)       // mineral white · graphite night
        public static let porcelain = GRPair(0xFAFAF7, 0x1A2221)    // a functional card, where one is justified
        public static let raised = GRPair(0xFFFFFF, 0x232D2C)       // a control on a card
        // inks
        public static let ink = GRPair(0x202725, 0xECEFEA)          // graphite · chalk
        public static let ink2 = GRPair(0x46514E, 0xBAC2BD)
        public static let ink3 = GRPair(0x5C6764, 0x98A29D)         // meta, captions
        // accents
        public static let forest = GRPair(0x145A42, 0x74CDA3)       // recovery, done, confirm
        public static let petrol = GRPair(0x12474C, 0x6FC0C4)       // primary, sleep
        public static let ocean = GRPair(0x216A83, 0x74BAD9)        // load, activity
        public static let sage = GRPair(0x789E91, 0x8DB3A5)         // a quiet second green (fills, never text)
        public static let alert = GRPair(0x9C3D24, 0xF0A088)        // missed, out of range (always with a mark or a word)
        // soft fields
        public static let washGreen = GRPair(0xE3EDE6, 0x1A2B26)
        public static let washBlue = GRPair(0xDCE9EB, 0x18282D)
        public static let washStone = GRPair(0xEBEEE9, 0x1D2524)
        public static let track = GRPair(0xD6DCD8, 0x2B3534)        // the groove of an instrument, an empty segment
        // actions
        public static let action = GRPair(0x12474C, 0x9BD1C3)       // talk, open, begin
        public static let onAction = GRPair(0xFFFFFF, 0x0C2A2B)
        public static let go = GRPair(0x145A42, 0x7FD0A8)           // start, record, confirm
        public static let onGo = GRPair(0xFFFFFF, 0x0B2A1E)
    }

    public static let canvas = P.canvas.color
    public static let porcelain = P.porcelain.color
    public static let raised = P.raised.color
    public static let ink = P.ink.color
    public static let ink2 = P.ink2.color
    public static let ink3 = P.ink3.color
    public static let forest = P.forest.color
    public static let petrol = P.petrol.color
    public static let ocean = P.ocean.color
    public static let sage = P.sage.color
    public static let alert = P.alert.color
    public static let washGreen = P.washGreen.color
    public static let washBlue = P.washBlue.color
    public static let washStone = P.washStone.color
    public static let track = P.track.color
    public static let action = P.action.color
    public static let onAction = P.onAction.color
    public static let go = P.go.color
    public static let onGo = P.onGo.color
    /// A horizontal divider and the outline of a functional card.
    public static let rule = Color.vk(AT.rgb(0xECEFEA).opacity(0.16), light: AT.rgb(0x202725).opacity(0.14))
    /// Decorative fine lines (contours, hatching). Never the colour of a data mark.
    public static let etch = Color.vk(AT.rgb(0xECEFEA).opacity(0.13), light: AT.rgb(0x202725).opacity(0.11))

    /// The page margin and the rhythm between sections.
    public static let margin: CGFloat = 22
    public static let sectionGap: CGFloat = 26
}

/// The three instrument hues, each with the lighter end of its arc.
public enum GRTone: Sendable, CaseIterable {
    case ocean, forest, petrol
    public var color: Color {
        switch self { case .ocean: GR.ocean; case .forest: GR.forest; case .petrol: GR.petrol }
    }
    /// The pale end of the instrument's arc (the arc runs from pale to full).
    public var pale: Color {
        switch self {
        case .ocean: Color.vk(AT.rgb(0x3A6C80), light: AT.rgb(0x9CC4D2))
        case .forest: Color.vk(AT.rgb(0x3A7560), light: AT.rgb(0x9DC2B0))
        case .petrol: Color.vk(AT.rgb(0x35757A), light: AT.rgb(0x7FB0BA))
        }
    }
    public var wash: Color {
        switch self { case .ocean: GR.washBlue; case .forest: GR.washGreen; case .petrol: GR.washStone }
    }
}

extension Font {
    /// A Graphite headline: Avenir Next Bold, scaling with `style`.
    public static func grTitle(_ size: CGFloat, relativeTo style: Font.TextStyle = .title2) -> Font {
        ATType.display(size, .bold, relativeTo: style)
    }
    /// A Graphite figure that scales with the text size.
    public static func grFigure(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        ATType.display(size, .demi, relativeTo: style)
    }
    /// A letter-spaced small label (the brand line, an eyebrow).
    public static var grEyebrow: Font { ATType.display(11.5, .demi, relativeTo: .caption) }
}
