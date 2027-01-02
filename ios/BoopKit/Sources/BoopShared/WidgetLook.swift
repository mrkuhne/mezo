import Foundation

/// Until 2027-01 the widgets read the profile's sex from a shared Keychain item to pick the character's picture. The
/// character is Atlas for everyone now (mezo-r36n9.611), so nothing reads it any more; an item left by an older
/// version is removed.
public enum WidgetLookStore {
    static let account = "widget.look"
    public static func removeLeftover() { SharedKeychain.delete(account: account) }
}
