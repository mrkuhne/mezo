import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// **What a touch feels like** (mezo-r36n9.590, owner: „mindenre … és erősebbet mint ami most van"). Every haptic of the
/// app is one of these and is played by `PCHaptics`: no page makes its own. Ordered from the lightest to the strongest;
/// the order decides which one wins when a single touch asks for two.
public enum PCHaptic: Int, CaseIterable, Comparable, Sendable {
    /// One notch of a ruler, a dial or a stepper.
    case step
    /// Any button, row, card or menu item.
    case tap
    /// Something was picked: a day, a chip, a switch, the next page of a strip.
    case choice
    /// The main action of a page, and the confirming answer that cannot be undone.
    case primary
    case success, warning, error

    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    /// From the lightest: a crisp click, a heavy knock, and the two at once.
    enum Weight: Int, Comparable {
        case rigid, heavy, full
        static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    }
    enum Outcome: Equatable { case success, warning, error }
    enum Feel: Equatable { case impact(Weight), notification(Outcome) }

    /// The one strength table. Nothing is weaker than the check-in dial's full rigid click: the owner did not feel the
    /// softer ones on his phone (mezo-r36n9.356). A tap is one grade above it: on his phone the click was still a little too
    /// weak for changing a page or opening something (2026-12-30).
    var feel: Feel {
        switch self {
        case .step: .impact(.rigid)
        case .tap, .choice: .impact(.heavy)
        case .primary: .impact(.full)
        case .success: .notification(.success)
        case .warning: .notification(.warning)
        case .error: .notification(.error)
        }
    }
}

/// One touch = one haptic. A tap that also picks something, or moves a number, asks twice within a moment: only the first
/// is played, unless the second is stronger (a tap, then „saved"). A drag's notches are all felt, up to what the motor can do.
struct PCHapticGate {
    static let sameTouch: TimeInterval = 0.1
    static let sameNotch: TimeInterval = 0.02
    private var last: (haptic: PCHaptic, at: TimeInterval)?

    mutating func admits(_ haptic: PCHaptic, at now: TimeInterval) -> Bool {
        if let last {
            let window = haptic == .step && last.haptic == .step ? Self.sameNotch : Self.sameTouch
            let stronger = haptic > last.haptic && haptic >= .primary   // a notch, a tap and a choice are one touch
            if now - last.at < window, !stronger { return false }
        }
        last = (haptic, now)
        return true
    }
}

/// The player: prepared UIKit generators at full strength (SwiftUI's `.sensoryFeedback` was too faint, mezo-r36n9.356).
@MainActor public enum PCHaptics {
    private static var gate = PCHapticGate()
    /// Tests listen here instead of the motor.
    static var listener: ((PCHaptic) -> Void)?

    public static func play(_ haptic: PCHaptic) {
        guard gate.admits(haptic, at: ProcessInfo.processInfo.systemUptime) else { return }
        if let listener { listener(haptic); return }
        #if DEBUG
        // Simulator review (it has no motor): `-pcHapticLog YES` writes each one to the console.
        if UserDefaults.standard.bool(forKey: "pcHapticLog") { NSLog("haptic: \(haptic)") }
        #endif
        #if canImport(UIKit) && !os(watchOS)
        Motor.play(haptic.feel)
        #endif
    }

    /// Wakes the motor as a drag begins, so its first notch comes without a delay.
    public static func prepare() {
        #if canImport(UIKit) && !os(watchOS)
        Motor.rigid.prepare()
        #endif
    }

    static func resetForTests() { gate = PCHapticGate() }

    #if canImport(UIKit) && !os(watchOS)
    @MainActor private enum Motor {
        static let rigid = UIImpactFeedbackGenerator(style: .rigid)
        static let heavy = UIImpactFeedbackGenerator(style: .heavy)
        static let outcome = UINotificationFeedbackGenerator()

        static func play(_ feel: PCHaptic.Feel) {
            switch feel {
            case .impact(let weight):
                for generator in weight == .full ? [heavy, rigid] : weight == .heavy ? [heavy] : [rigid] {
                    generator.impactOccurred(intensity: 1)
                    generator.prepare()   // the next notch or tap comes without a delay
                }
            case .notification(let kind):
                switch kind {
                case .success: outcome.notificationOccurred(.success)
                case .warning: outcome.notificationOccurred(.warning)
                case .error: outcome.notificationOccurred(.error)
                }
            }
        }
    }
    #endif
}

// MARK: - Where it is attached

public extension View {
    /// Plays when `trigger` changes. For what is **not** a button of its own: a page swiped, a result that arrived. A
    /// button already ticks through its style, so a value that only a button changes needs nothing.
    func pcHaptic<T: Equatable>(_ haptic: PCHaptic, trigger: T) -> some View {
        onChange(of: trigger) { PCHaptics.play(haptic) }
    }

    /// The same, only when `when(old, new)` holds.
    func pcHaptic<T: Equatable>(_ haptic: PCHaptic, trigger: T, when: @escaping (T, T) -> Bool) -> some View {
        onChange(of: trigger) { old, new in if when(old, new) { PCHaptics.play(haptic) } }
    }

    /// `onTapGesture` that is felt: a surface that takes taps without being a `Button`.
    func pcTap(_ haptic: PCHaptic = .tap, perform action: @escaping () -> Void) -> some View {
        onTapGesture { PCHaptics.play(haptic); action() }
    }
}

public extension Binding where Value: Equatable & Sendable {
    /// For a system control (switch, stepper, slider, picker): felt when his finger changes the value, silent when the page
    /// or the server does.
    @MainActor func haptic(_ haptic: PCHaptic = .choice) -> Binding<Value> { self.haptic(haptic) { PCHaptics.play($0) } }

    @MainActor internal func haptic(_ haptic: PCHaptic, play: @escaping @MainActor (PCHaptic) -> Void) -> Binding<Value> {
        Binding(get: { wrappedValue }, set: { new in
            if new != wrappedValue { play(haptic) }
            wrappedValue = new
        })
    }
}

public extension Binding {
    /// For a strip's `scrollPosition(id:)`: each page that comes to rest is felt, settling on the first one is not.
    /// `.step` for a strip that runs past many small items (days), `.choice` for one that turns pages.
    @MainActor func hapticPage<ID: Equatable>(_ haptic: PCHaptic = .choice) -> Binding<Value> where Value == ID? {
        hapticPage(haptic) { PCHaptics.play($0) }
    }

    @MainActor internal func hapticPage<ID: Equatable>(_ haptic: PCHaptic, play: @escaping @MainActor (PCHaptic) -> Void) -> Binding<Value> where Value == ID? {
        Binding(get: { @MainActor in wrappedValue }, set: { @MainActor new in
            if let old = wrappedValue, let new, old != new { play(haptic) }
            wrappedValue = new
        })
    }
}

// MARK: - Buttons

extension PCHaptic {
    static func forRole(_ role: ButtonRole?) -> PCHaptic { role == .destructive ? .primary : .tap }
}

/// Runs the button's action with its haptic. It fires on the finished tap, not on touch-down: a finger that lands on a card
/// to scroll the page feels nothing. A destructive button is felt as strongly as a main one. VoiceOver runs the action itself,
/// past the style, and plays its own haptic.
@MainActor private extension PrimitiveButtonStyleConfiguration {
    func felt(_ haptic: PCHaptic) -> Button<Label> {
        Button(role: role) { PCHaptics.play(max(haptic, PCHaptic.forRole(role))); trigger() } label: { label }
    }
}

struct PCFeltButton<Look: ButtonStyle>: View {
    let configuration: PrimitiveButtonStyleConfiguration
    let haptic: PCHaptic
    let look: Look
    var body: some View {
        configuration.felt(haptic).buttonStyle(look)
    }
}

/// The system's plain look with the app's haptic: use it wherever `.buttonStyle(.plain)` would stand.
public struct PCPlain: PrimitiveButtonStyle {
    let haptic: PCHaptic
    public init(_ haptic: PCHaptic = .tap) { self.haptic = haptic }
    public func makeBody(configuration: Configuration) -> some View {
        configuration.felt(haptic).buttonStyle(.plain)
    }
}

/// A button the **system** draws (a menu item, an answer of an alert or a confirmation, the keyboard's bar): no style reaches
/// those, so the haptic sits in the action. A destructive answer is felt as strongly as a main action.
public struct PCSystemButton<Label: View>: View {
    let role: ButtonRole?
    let action: () -> Void
    let label: Label
    public init(role: ButtonRole? = nil, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.role = role; self.action = action; self.label = label()
    }
    public var body: some View {
        Button(role: role) { PCHaptics.play(.forRole(role)); action() } label: { label }
    }
}

public extension PCSystemButton where Label == Text {
    init(_ title: String, role: ButtonRole? = nil, action: @escaping () -> Void) {
        self.init(role: role, action: action) { Text(title) }
    }
}

public extension PCSystemButton where Label == SwiftUI.Label<Text, Image> {
    init(_ title: String, systemImage: String, role: ButtonRole? = nil, action: @escaping () -> Void) {
        self.init(role: role, action: action) { SwiftUI.Label(title, systemImage: systemImage) }
    }
}
