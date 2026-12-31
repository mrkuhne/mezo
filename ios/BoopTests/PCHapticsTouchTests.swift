import SwiftUI
import Testing
import UIKit
@testable import BoopDesign

/// The felt buttons still work as buttons (mezo-r36n9.590): one action per press in every button look of the app, nothing from
/// a disabled one, and the ones the system draws keep their place and role in a confirmation. Pressed the way VoiceOver
/// presses them: that runs the action past the style, so only `PCSystemButton`, whose haptic sits in the action, plays here.
@MainActor @Suite(.serialized, AccessibilityAutomation()) struct PCHapticsTouchTests {
    @MainActor final class Log { var felt: [PCHaptic] = []; var done: [String] = [] }

    /// A page on a window of its own, with the haptics going to the log instead of the motor.
    private func onScreen(_ log: Log, _ page: some View, _ check: (UIViewController) async throws -> Void) async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let before = scene.keyWindow
        let window = UIWindow(windowScene: scene)
        let root = UIHostingController(rootView: page)
        window.rootViewController = root
        window.makeKeyAndVisible()
        PCHaptics.listener = { log.felt.append($0) }
        PCHaptics.resetForTests()
        defer { PCHaptics.listener = nil; window.isHidden = true; window.rootViewController = nil; before?.makeKey() }
        try await Task.sleep(for: .milliseconds(300))
        try await check(root)
    }

    private func press(_ label: String, in root: UIViewController) throws {
        PCHaptics.resetForTests()
        let element = try #require(Accessibility.elements(in: root.view).first { $0.accessibilityLabel == label }, "\(label) must be there")
        _ = element.accessibilityActivate()
    }

    @Test func everyButtonLookActsOncePerPress() async throws {
        let log = Log()
        let page = VStack {
            Button("sima") { log.done.append("sima") }.buttonStyle(PCPlain())
            Button("porcelán") { log.done.append("porcelán") }.buttonStyle(PCPress())
            Button("világos") { log.done.append("világos") }.buttonStyle(VKPressStyle())
            Button("régi") { log.done.append("régi") }.buttonStyle(PressStyle())
            PCPrimaryButton("fő") { log.done.append("fő") }
            PCSystemButton("törlés", role: .destructive) { log.done.append("törlés") }
        }
        try await onScreen(log, page) { root in
            for label in ["sima", "porcelán", "világos", "régi", "fő", "törlés"] { try press(label, in: root) }
        }
        #expect(log.done == ["sima", "porcelán", "világos", "régi", "fő", "törlés"])
        #expect(log.felt == [.primary])   // „törlés"
    }

    @Test func aDisabledButtonIsSilent() async throws {
        let log = Log()
        let page = VStack {
            Button("tiltott") { log.done.append("tiltott") }.buttonStyle(PCPress()).disabled(true)
            Button("tiltott sima") { log.done.append("tiltott sima") }.buttonStyle(PCPlain()).disabled(true)
        }
        try await onScreen(log, page) { root in
            for label in ["tiltott", "tiltott sima"] { try press(label, in: root) }
        }
        #expect(log.done.isEmpty)
        #expect(log.felt.isEmpty)
    }

    private struct Asking: View {
        let log: Log
        @State private var asking = true
        var body: some View {
            Color.clear.confirmationDialog("Törlöd?", isPresented: $asking, titleVisibility: .visible) {
                PCSystemButton("Törlöm", role: .destructive) { log.done.append("törlöm") }
                PCSystemButton("Csak ma") { log.done.append("ma") }
                PCSystemButton("Mégse", role: .cancel) {}
            }
        }
    }

    @Test func aConfirmationKeepsItsAnswersAndTheirRoles() async throws {
        let log = Log()
        try await onScreen(log, Asking(log: log)) { root in
            for _ in 0..<40 where !(root.presentedViewController is UIAlertController) { try await Task.sleep(for: .milliseconds(50)) }
            let sheet = try #require(root.presentedViewController as? UIAlertController)
            #expect(Dictionary(uniqueKeysWithValues: sheet.actions.map { ($0.title ?? "", $0.style) })
                    == ["Törlöm": .destructive, "Csak ma": .default, "Mégse": .cancel])
            sheet.dismiss(animated: false)
        }
    }
}
