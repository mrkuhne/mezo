import Foundation

/// The character on the widgets (rebuild row 31, `mezo-r36n9.421.77`): the profile's sex field picks the picture. The app
/// stores it in its own `UserDefaults`, which the widget extension cannot read (the free Apple team has no App Group),
/// so the app copies it here, into the shared Keychain. Nothing stored = no figure. (An item from before the Zárás also
/// holds the old look switch; it is ignored.)
public struct WidgetLook: Codable, Equatable, Sendable {
    /// The profile's sex field („M" / „F") that picks the character's picture; nil = the clay icon stands in.
    public var sex: String?

    public init(sex: String? = nil) { self.sex = sex }

    /// What a widget shows before the app ever wrote the item, and when it cannot be read.
    public static let shipping = WidgetLook()

    /// What the app stores now. `sex == nil` means „not known yet" (the profile has not loaded, or there is no net), so
    /// the stored figure stays: an offline launch must not take the character off the widget. Sign-out forgets it
    /// (`WidgetLookStore.forgetFigure`).
    public static func next(sex: String?, stored: WidgetLook) -> WidgetLook { WidgetLook(sex: sex ?? stored.sex) }

    public static func encode(_ l: WidgetLook) throws -> Data { try JSONEncoder().encode(l) }
    /// Unreadable or missing data is the shipping look, never an error on the Home Screen.
    public static func decode(_ data: Data?) -> WidgetLook {
        guard let data, let l = try? JSONDecoder().decode(WidgetLook.self, from: data) else { return .shipping }
        return l
    }
}

/// The look item in the shared Keychain. Sign-out forgets the figure (`WidgetLook.sex`).
public enum WidgetLookStore {
    static let account = "widget.look"

    /// True when the stored item changed (the caller then reloads the widgets).
    @discardableResult
    public static func save(_ l: WidgetLook) -> Bool {
        guard load() != l, let data = try? WidgetLook.encode(l) else { return false }
        return SharedKeychain.write(data, account: account)
    }

    public static func load() -> WidgetLook { WidgetLook.decode(SharedKeychain.read(account: account)) }

    /// Sign-out: the figure goes. True when the item changed.
    @discardableResult
    public static func forgetFigure() -> Bool {
        var l = load()
        guard l.sex != nil else { return false }
        l.sex = nil
        return save(l)
    }
}
