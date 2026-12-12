import SwiftUI

// How each concept sets type and shapes. The shared sheets (the "+" sheet, the conversation, check-in, calendar…)
// draw themselves with this, so they wear the concept's voice without per-concept code.
// One family carries B, C and D (Avenir Next), so the directions read as one product; A (SF Pro) and E (New York)
// are the comparison baselines.

struct TypeStyle {
    let concept: Concept

    /// Page and sheet headings.
    func display(_ size: CGFloat) -> Font {
        switch concept {
        case .a: .sf(size, .semibold, relativeTo: .title)
        case .b: .serif(size, .regular, relativeTo: .title)
        case .c: .condensed(size * 1.12, .heavy, relativeTo: .title)
        case .d: .avenir(size, .medium, relativeTo: .title)
        case .e: .serif(size, .bold, relativeTo: .title)
        }
    }
    /// Large figures.
    func number(_ size: CGFloat) -> Font {
        switch concept {
        case .a: .sf(size, .medium, relativeTo: .largeTitle)
        case .b: .avenir(size, size >= 40 ? .ultraLight : .regular, relativeTo: .largeTitle)
        case .c: .condensed(size * 1.1, .heavy, relativeTo: .largeTitle)
        case .d: .avenir(size, .regular, relativeTo: .largeTitle)
        case .e: .serif(size, .semibold, relativeTo: .largeTitle)
        }
    }
    /// Row and card titles.
    func title(_ size: CGFloat = 17) -> Font {
        switch concept {
        case .a: .sf(size, .semibold, relativeTo: .headline)
        case .b, .d: .avenir(size, .demi, relativeTo: .headline)
        case .c: .avenir(size, .bold, relativeTo: .headline)
        case .e: .serif(size, .semibold, relativeTo: .headline)
        }
    }
    func body(_ size: CGFloat = 16) -> Font {
        switch concept {
        case .a: .sf(size, .regular, relativeTo: .body)
        case .b, .c, .d: .avenir(size, .regular, relativeTo: .body)
        case .e: .serif(size, .regular, relativeTo: .body)
        }
    }
    /// Boop's own sentences.
    func voice(_ size: CGFloat = 18) -> Font {
        switch concept {
        case .a: .sf(size, .regular, relativeTo: .body)
        case .b, .e: .serif(size, .regular, relativeTo: .body)
        case .c: .avenir(size, .medium, relativeTo: .body)
        case .d: .avenir(size, .regular, relativeTo: .body)
        }
    }
    /// Small labels ("eyebrows"). Use with `.textCase(labelCase)` and `.tracking(labelTracking)`.
    func label(_ size: CGFloat = 11) -> Font {
        switch concept {
        case .a: .sf(size, .medium, relativeTo: .caption)
        case .b: .avenir(size, .demi, relativeTo: .caption)
        case .c: .condensed(size + 2, .bold, relativeTo: .caption)
        case .d: .mono(size, .medium, relativeTo: .caption)
        case .e: .sf(size, .bold, relativeTo: .caption)
        }
    }
    var labelCase: Text.Case? { concept == .a ? nil : .uppercase }
    var labelTracking: CGFloat {
        switch concept {
        case .a: 0.2
        case .b: 1.4
        case .c: 1.0
        case .d: 0.6
        case .e: 1.2
        }
    }
    /// Corner radius of buttons and plates: the shape language of the concept.
    var corner: CGFloat {
        switch concept {
        case .a: 4
        case .b: 2
        case .c: 0
        case .d: 12
        case .e: 0
        }
    }
}

extension Concept {
    var type: TypeStyle { TypeStyle(concept: self) }
}

extension View {
    /// A concept-styled small label.
    func labLabel(_ concept: Concept, size: CGFloat = 11) -> some View {
        self.font(concept.type.label(size)).textCase(concept.type.labelCase).tracking(concept.type.labelTracking)
    }
    /// Minimum 44-point touch target without changing the look.
    func tapTarget() -> some View {
        self.frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
    }
}

/// The primary action of a concept (black "Indítás"-type button), shared so sheets match the screens.
struct LabPrimaryButton: View {
    let title: String
    var sense: Sense = .neutral
    var action: () -> Void
    @Environment(\.pal) private var pal
    @Environment(\.concept) private var concept

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(concept == .c ? .condensed(22, .heavy, relativeTo: .headline) : concept.type.title(17))
                .textCase(concept == .c ? .uppercase : nil)
                .tracking(concept == .c ? 1 : 0)
                .foregroundStyle(pal.onInverse)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(ground, in: RoundedRectangle(cornerRadius: concept.type.corner))
        }
        .buttonStyle(.plain)
    }
    private var ground: Color {
        switch sense {
        case .load: pal.load
        case .recovery: pal.recovery
        case .neutral: pal.inverse
        }
    }
}

/// A quiet outlined action.
struct LabQuietButton: View {
    let title: String
    var action: () -> Void
    @Environment(\.pal) private var pal
    @Environment(\.concept) private var concept

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(concept.type.title(15))
                .foregroundStyle(pal.ink)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .overlay(RoundedRectangle(cornerRadius: concept.type.corner).strokeBorder(pal.ink.opacity(0.5), lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
