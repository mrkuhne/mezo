import SwiftUI
#if canImport(UIKit)
import UIKit

// The Graphite illustration family (creative-lab round 7): engraved fine-line drawings with a touch of deep green and
// ocean blue, cut out of their paper, stored ready to draw — `gr-<name>.heic` for the light ground and
// `gr-<name>-d.heic` for the dark one (the same drawing recoloured into chalk, not a photo negative). Nothing is
// generated or recoloured at run time; a decoded image is kept for the life of the process.

@MainActor
public enum GRArtStore {
    private static var cache: [String: UIImage] = [:]
    private static var missing: Set<String> = []

    public static func image(_ name: String, dark: Bool) -> UIImage? {
        let file = "gr-" + name + (dark ? "-d" : "")
        if let hit = cache[file] { return hit }
        if missing.contains(file) { return dark ? image(name, dark: false) : nil }
        let url = Bundle.module.url(forResource: file, withExtension: "heic")
            ?? Bundle.module.url(forResource: file, withExtension: "heic", subdirectory: "Grafit")
            ?? Bundle.module.url(forResource: file, withExtension: "png")
        guard let url, let raw = UIImage(contentsOfFile: url.path) else {
            missing.insert(file)
            return dark ? image(name, dark: false) : nil
        }
        // decoded once, off the scroll path of every later use
        let image = raw.preparingForDisplay() ?? raw
        cache[file] = image
        return image
    }
    public static func has(_ name: String) -> Bool { image(name, dark: false) != nil }
}

/// One illustration of the family, fitted into its frame. Decorative: hidden from VoiceOver.
public struct GRArt: View {
    private let name: String
    private let alignment: Alignment
    @Environment(\.colorScheme) private var scheme
    public init(_ name: String, alignment: Alignment = .center) { self.name = name; self.alignment = alignment }
    public var body: some View {
        if let image = GRArtStore.image(name, dark: scheme == .dark) {
            Color.clear
                .overlay(alignment: alignment) {
                    Image(uiImage: image).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
#endif

// MARK: - Anatomy: one resolver for every drawing of the human body

/// Which body a drawing shows. `neutral` shows no sexed figure at all.
public enum GRBodyVariant: String, Sendable, CaseIterable, Identifiable {
    case female, male, neutral
    public var id: String { rawValue }
}

/// Every drawing of the outer human body in the family. Each has a female and a male plate drawn to the same view,
/// scale, detail and place in the composition; the organ studies (heart, lungs, brain…) are common and are not here.
public enum GRAnatomy: String, Sendable, CaseIterable {
    case fullBodyFront = "full-front", fullBodyBack = "full-back"
    case upperBodyFront = "upper-front", upperBodyBack = "upper-back"
    case shoulderBack = "shoulder-back", chestTorso = "chest-torso"
    case arm, lowerBody = "lower", thighGlute = "thigh-glute"
    case composition, monitor

    /// The plate for a variant, or — for `neutral` — the common study that stands in for it (nil where the figure
    /// is the point of the picture: then the caller shows no figure, and every number and list stays).
    public func asset(_ variant: GRBodyVariant) -> String? {
        switch variant {
        case .female: "anat-\(rawValue)-f"
        case .male: "anat-\(rawValue)-m"
        case .neutral:
            switch self {
            case .fullBodyFront, .fullBodyBack, .upperBodyFront, .upperBodyBack, .lowerBody, .composition: nil
            case .shoulderBack, .chestTorso, .arm, .thighGlute: "muscle"
            case .monitor: "heart"
            }
        }
    }
}

/// The owner's rule (brief §5): the figure follows the profile where that is unambiguous, anyone can change it, an
/// unknown profile gets the neutral answer, and nothing is ever inferred from a name, a photo or behaviour. This is
/// display only — it never reaches a calculation, a reference range or the server.
public enum GRBodyChoice: String, Sendable, CaseIterable, Identifiable {
    case auto, female, male, neutral
    public var id: String { rawValue }
    public static let storageKey = "atlas.bodyFigure"
    public var label: String {
        switch self {
        case .auto: "A profilom szerint"
        case .female: "Női"
        case .male: "Férfi"
        case .neutral: "Semleges"
        }
    }

    /// The variant to draw for a stored choice and the profile's own sex field (the wire value, e.g. "FEMALE").
    public static func resolve(_ choice: GRBodyChoice, profileSex: String?) -> GRBodyVariant {
        switch choice {
        case .female: return .female
        case .male: return .male
        case .neutral: return .neutral
        case .auto:
            switch profileSex?.trimmingCharacters(in: .whitespaces).lowercased() {
            case "female", "f", "woman", "no", "nő": return .female
            case "male", "m", "man", "ferfi", "férfi": return .male
            default: return .neutral
            }
        }
    }
}

extension EnvironmentValues {
    /// The body variant the page draws (set once near the root of a main page from the choice and the profile).
    @Entry public var grBody: GRBodyVariant = .neutral
}
