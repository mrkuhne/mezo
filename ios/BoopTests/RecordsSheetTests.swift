import SwiftUI
import Testing
import UIKit
import BoopCore
import BoopDesign
@testable import Boop

/// The Rekordok sheet's states at the hardest size: the smallest iPhone's width, the largest text (spec §5.8).
@MainActor
@Suite(.serialized)
struct RecordsSheetTests {
    /// SwiftUI builds its accessibility tree only for an assistive technology or UI automation, so the test switches
    /// automation on while it reads the labels. Test code only. Returns the earlier value, or nil if it can't.
    private func setAutomation(_ on: Int32) -> Int32? {
        guard let library = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW),
              let get = dlsym(library, "_AXSAutomationEnabled"),
              let set = dlsym(library, "_AXSSetAutomationEnabled") else { return nil }
        let before = unsafeBitCast(get, to: (@convention(c) () -> Int32).self)()
        unsafeBitCast(set, to: (@convention(c) (Int32) -> Void).self)(on)
        return before
    }

    /// Every accessibility label under `root`, each with its frame on the screen.
    private func elements(in root: NSObject) -> [(label: String, frame: CGRect)] {
        var found: [(String, CGRect)] = []
        if root.isAccessibilityElement, let label = root.accessibilityLabel { found.append((label, root.accessibilityFrame)) }
        for child in root.accessibilityElements ?? [] {
            if let child = child as? NSObject { found += elements(in: child) }
        }
        if let view = root as? UIView { for sub in view.subviews { found += elements(in: sub) } }
        return found
    }

    @Test(arguments: [
        ("nap", ["Hétfői rekord, 82,5 kg, 8 ismétlés, nov. 23.", "Összesített csúcs, 87,5 kg, 6 ismétlés, szept. 14.",
                 "Hétfő, ez a nap, 82,5 kg, 8 ismétlés", "Csütörtök, 75 kg, 9 ismétlés", "Szombat, még nincs",
                 "105 kg", "24 alkalom"]),
        ("elso", ["Ezen a napon ez az első alkalmad. A mai edzésed lesz az alap.", "Hétfő, ez a nap, még nincs",
                  "Összesített csúcs, 87,5 kg"]),
        ("kozos", ["Összesített csúcs, 87,5 kg, 6 ismétlés, szept. 14.", "24 alkalom"]),
        ("tolt", ["Hétfői rekord, 82,5 kg", "Eddig összesen, betöltés"]),
        ("hiba", ["Hétfői rekord, 82,5 kg", "Ezek most nem töltődtek be."]),
        ("regi", ["A legnehezebb szett", "2026-09-14", "24 alkalom"]),
        ("ures", ["Ezzel még nincs előzményed"]),
    ])
    func everyStateFitsTheSmallestScreen(state: String, texts: [String]) async throws {
        let model = try #require(RecordsDemo.model(state))
        let automation = try #require(setAutomation(1), "the labels can't be read without the automation switch")
        defer { _ = setAutomation(automation) }
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        // Tall enough to lay out the whole sheet: the test is about its width.
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 375, height: 4000)
        let root = UIHostingController(rootView:
            RecordsSheet(name: "Evezés", hue: .mozgas, model: model, onAppearLoad: {})
                .dynamicTypeSize(.accessibility5))
        window.rootViewController = root
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        root.view.layoutIfNeeded()

        var shown: [(label: String, frame: CGRect)] = []
        for _ in 0..<100 {
            shown = elements(in: root.view)
            if texts.allSatisfy({ t in shown.contains { $0.label.contains(t) } }) { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        for text in texts {
            #expect(shown.contains { $0.label.contains(text) }, "\(state): „\(text)” is missing from \(shown.map(\.label))")
        }
        for element in shown {
            #expect(element.frame.minX >= -0.5 && element.frame.maxX <= 375.5, "\(state): \(element)")
        }
    }
}
