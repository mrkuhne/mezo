import Foundation

/// How the widgets draw themselves (rebuild row 31, `mezo-r36n9.421.77`): the app's „Új kinézet" switch and the
/// profile's sex field for the character. The app stores both in its own `UserDefaults`, which the widget extension
/// cannot read (the free Apple team has no App Group), so the app copies them here, into the shared Keychain, whenever
/// either changes. Nothing stored = the shipping look and no figure.
public struct WidgetLook: Codable, Equatable, Sendable {
    /// The „Új kinézet" switch: Atlas · Porcelán when true, today's widgets otherwise.
    public var porcelan: Bool
    /// The profile's sex field („M" / „F") that picks the character's picture; nil = the clay icon stands in.
    public var sex: String?

    public init(porcelan: Bool = false, sex: String? = nil) {
        self.porcelan = porcelan
        self.sex = sex
    }

    /// The shipping look: what a widget shows before the app ever wrote the item, and when it cannot be read.
    public static let shipping = WidgetLook()

    public static func encode(_ l: WidgetLook) throws -> Data { try JSONEncoder().encode(l) }
    /// Unreadable or missing data is the shipping look, never an error on the Home Screen.
    public static func decode(_ data: Data?) -> WidgetLook {
        guard let data, let l = try? JSONDecoder().decode(WidgetLook.self, from: data) else { return .shipping }
        return l
    }
}

/// The look item in the shared Keychain. It is the device's setting, so sign-out keeps the switch and only forgets
/// the figure (`WidgetLook.sex`).
public enum WidgetLookStore {
    static let account = "widget.look"

    /// True when the stored item changed (the caller then reloads the widgets).
    @discardableResult
    public static func save(_ l: WidgetLook) -> Bool {
        guard load() != l, let data = try? WidgetLook.encode(l) else { return false }
        return SharedKeychain.write(data, account: account)
    }

    public static func load() -> WidgetLook { WidgetLook.decode(SharedKeychain.read(account: account)) }
}
