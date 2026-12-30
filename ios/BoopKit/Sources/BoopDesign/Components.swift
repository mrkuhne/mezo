import SwiftUI

/// Pressed buttons sink a little (used by the Napkelte pills); the tap is felt (`PCHaptic`).
public struct PressStyle: PrimitiveButtonStyle {
    let haptic: PCHaptic
    public init(_ haptic: PCHaptic = .tap) { self.haptic = haptic }
    public func makeBody(configuration: Configuration) -> some View {
        PCFeltButton(configuration: configuration, haptic: haptic, look: PressLook())
    }
}

struct PressLook: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

