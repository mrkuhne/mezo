import Foundation

/// The Szokások release switch (spec 2026-12-11 §8): the Ma card, the room and the wizard hide behind it until the
/// release flips `defaultOn`. `-szokasokEnabled YES|NO` overrides it on a test launch.
enum SzokasokFeature {
    static let defaultOn = false
    static var enabled: Bool {
        let d = UserDefaults.standard
        return d.object(forKey: "szokasokEnabled") == nil ? defaultOn : d.bool(forKey: "szokasokEnabled")
    }
    /// Until the reminders arrive (S2) the evening chain leads Ma from this time.
    static let eveningFrom = DateComponents(hour: 18, minute: 0)
}
