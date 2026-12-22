import SwiftUI
import Testing
import UIKit
import BoopCore
import BoopDesign
@testable import Boop

/// The Porcelán faces of the training sub-sheets (átépítés 17). Each face is hosted directly, so no test flips the
/// app-wide look under another one.
@MainActor
@Suite(.serialized)
struct EdzesAloldalakTests {
    /// SwiftUI builds its accessibility tree only for an assistive technology or UI automation (`RecordsSheetTests`).
    private func setAutomation(_ on: Int32) -> Int32? {
        guard let library = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW),
              let get = dlsym(library, "_AXSAutomationEnabled"),
              let set = dlsym(library, "_AXSSetAutomationEnabled") else { return nil }
        let before = unsafeBitCast(get, to: (@convention(c) () -> Int32).self)()
        unsafeBitCast(set, to: (@convention(c) (Int32) -> Void).self)(on)
        return before
    }

    private func elements(in root: NSObject) -> [(label: String, frame: CGRect)] {
        var found: [(String, CGRect)] = []
        if root.isAccessibilityElement, let label = root.accessibilityLabel { found.append((label, root.accessibilityFrame)) }
        for child in root.accessibilityElements ?? [] {
            if let child = child as? NSObject { found += elements(in: child) }
        }
        if let view = root as? UIView { for sub in view.subviews { found += elements(in: sub) } }
        return found
    }

    private func host(_ view: some View, height: CGFloat) throws -> (UIWindow, UIView) {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 375, height: height)
        let root = UIHostingController(rootView: view.environment(\.pcSkin, .edzes))
        window.rootViewController = root
        window.makeKeyAndVisible()
        root.view.layoutIfNeeded()
        return (window, root.view)
    }

    /// The labels once every one of `texts` is there, or whatever stands after two seconds.
    private func labels(_ view: UIView, until texts: [String]) async throws -> [(label: String, frame: CGRect)] {
        var shown: [(label: String, frame: CGRect)] = []
        for _ in 0..<100 {
            shown = elements(in: view)
            if texts.allSatisfy({ t in shown.contains { $0.label.contains(t) } }) { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        return shown
    }

    // MARK: Records

    /// The dates that left the face (owner OK, 2026-12-22) stay in the spoken labels; every state fits the smallest
    /// iPhone at the largest text.
    @Test(arguments: [
        ("nap", ["Hétfői rekord, 82,5 kg, 8 ismétlés, nov. 23.", "Összesített csúcs, 87,5 kg, 6 ismétlés, szept. 14.",
                 "Hétfő, ez a nap, 82,5 kg, 8 ismétlés", "Csütörtök, 75 kg, 9 ismétlés", "Szombat, még nincs",
                 "105 kg", "24 alkalom"]),
        ("elso", ["Ezen a napon ez az első alkalmad. A mai edzésed lesz az alap.", "Hétfő, ez a nap, még nincs",
                  "Összesített csúcs, 87,5 kg"]),
        ("tolt", ["Hétfői rekord, 82,5 kg", "Eddig összesen, betöltés"]),
        ("hiba", ["Hétfői rekord, 82,5 kg", "Ezek most nem töltődtek be."]),
        ("ures", ["Ezzel még nincs előzményed"]),
    ])
    func everyRecordsStateFitsTheSmallestScreen(state: String, texts: [String]) async throws {
        let model = try #require(RecordsDemo.model(state))
        let automation = try #require(setAutomation(1), "the labels can't be read without the automation switch")
        defer { _ = setAutomation(automation) }
        let (window, view) = try host(PRecordsFace(name: "Evezés", model: model).dynamicTypeSize(.accessibility5), height: 4000)
        defer { window.isHidden = true }
        let shown = try await labels(view, until: texts)
        for text in texts {
            #expect(shown.contains { $0.label.contains(text) }, "\(state): „\(text)” is missing from \(shown.map(\.label))")
        }
        for element in shown {
            #expect(element.frame.minX >= -0.5 && element.frame.maxX <= 375.5, "\(state): \(element)")
        }
    }

    // MARK: Finder

    /// Lets the test write the owner's own state from outside, as typing in the field does.
    final class FilterBox { var write: ((FinderFilters) -> Void)? }

    /// The swap and the day editor own the filters as plain `@State` and never read them in their body.
    private struct Outer: View {
        let box: FilterBox
        var atAppear: FinderFilters?
        @State private var filters = FinderFilters()
        var body: some View {
            Middle(filters: $filters).onAppear {
                box.write = { filters = $0 }
                if let atAppear { filters = atAppear }
            }
        }
    }

    /// The real finder with the Porcelán face, as its callers put it on screen.
    private struct Middle: View {
        @Binding var filters: FinderFilters
        var body: some View {
            var finder = ExerciseFinder(config: FinderConfig(mode: .add, eyebrow: "", title: "Mit teszünk bele?"),
                                        items: FinderFixtures.items, history: FinderFixtures.history, suggestions: [],
                                        suggestionsFailed: false, filters: $filters, onPick: { _ in })
            finder.porcelain = true
            return finder
        }
    }

    /// The list follows the filters. (The first cut's stale list, seen in the simulator, does not come back when hosted
    /// here even with the old code: this guards the behaviour, not that exact miss.)
    @Test func aChangedFilterRedrawsTheList() async throws {
        let automation = try #require(setAutomation(1), "the labels can't be read without the automation switch")
        defer { _ = setAutomation(automation) }
        let box = FilterBox()
        let (window, view) = try host(Outer(box: box), height: 1200)
        defer { window.isHidden = true }
        let before = try await labels(view, until: ["Legutóbb csináltad"])
        #expect(before.contains { $0.label.contains("Legutóbb csináltad") })
        let write = try #require(box.write)
        write(FinderFilters(query: "hatlab sarok", groups: ["chest"]))
        let after = try await labels(view, until: ["Nincs találat"])
        #expect(after.contains { $0.label.contains("Nincs találat") }, "still shows \(after.map(\.label))")
        #expect(!after.contains { $0.label.contains("Legutóbb csináltad") })
    }

    /// The swap opens with its muscle filter set as it appears: the first list must already follow it.
    @Test func aFilterSetAsItAppearsIsFollowed() async throws {
        let automation = try #require(setAutomation(1), "the labels can't be read without the automation switch")
        defer { _ = setAutomation(automation) }
        let start = FinderFilters(query: "hatlab sarok", groups: ["chest"])
        let (window, view) = try host(Outer(box: FilterBox(), atAppear: start), height: 1200)
        defer { window.isHidden = true }
        let shown = try await labels(view, until: ["Nincs találat"])
        #expect(shown.contains { $0.label.contains("Nincs találat") }, "still shows \(shown.map(\.label))")
    }

    /// Every shelf shows its rows, not only the first: the lazy stack drops a tray whose identity another shelf has.
    @Test func everyShelfShowsItsRows() async throws {
        let automation = try #require(setAutomation(1), "the labels can't be read without the automation switch")
        defer { _ = setAutomation(automation) }
        let filters = FinderFilters(groups: ["back"])
        let sections = finderSections(items: FinderFixtures.items, history: FinderFixtures.history, filters: filters,
                                      excludedIds: [], excludedNames: [], suggestions: [], lacks: { _ in false }).sections
        #expect(sections.count >= 2)
        let firsts = sections.compactMap { $0.items.first?.name }
        let (window, view) = try host(Outer(box: FilterBox(), atAppear: filters), height: 3000)
        defer { window.isHidden = true }
        let shown = try await labels(view, until: firsts)
        for name in firsts { #expect(shown.contains { $0.label.contains(name) }, "\(name) is missing") }
    }
}
