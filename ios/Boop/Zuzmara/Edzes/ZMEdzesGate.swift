import SwiftUI
import BoopCore
import BoopDesign

/// The Edzés tab before the morning brief is in (Atlas · Zúzmara, mezo-r36n9.439). `NapView` keeps deciding which
/// state it is (`napScreen`: loading, a failed brief, not connected / syncing / offline …) and what its one action
/// does; this only draws it in the frost look — the same header as the page, then a skeleton, the error tile or the
/// empty tile — so the tab never falls back to the old look or names the old companion.
struct ZMEdzesGate: View {
    enum Kind { case loading, problem, empty }
    let kind: Kind
    let copy: NapCopy
    let offline: Bool
    let onAction: () -> Void

    @Environment(ZMDay.self) private var zday: ZMDay?
    @Environment(\.openAccount) private var openAccount

    private var shownDay: String { zday?.day(allowFuture: true) ?? ZMDay.today() }

    var body: some View {
        ZMPage() {
            ZMHeader(page: "Edzés", dateLine: ZMDay.dateLine(shownDay), isToday: shownDay == ZMDay.today(),
                     offline: offline, week: zday?.week(allowFuture: true, mark: { _ in .none }) ?? [],
                     onToday: { zday?.pick(nil) }, onPick: { zday?.pick($0) },
                     onWeek: { zday?.shift(weeks: $0, allowFuture: true) }) {
                ZMCoinButton(.settings, label: "Beállítások", hint: "Fiók és beállítások", action: openAccount)
            }
        } content: {
            VStack(spacing: ZM.gap) {
                switch kind {
                case .loading:
                    VStack(spacing: ZM.gap) {
                        ZMSkeletonTile(height: 236, style: .slate)
                        ZMSkeletonTile(height: 200)
                        ZMPair { ZMSkeletonTile(height: 150) } b: { ZMSkeletonTile(height: 150) }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Töltöm a napodat")
                case .problem:
                    ZMErrorTile("\(copy.title). \(copy.sentence)", offline: offline,
                                retry: copy.action == nil ? nil : onAction)
                case .empty:
                    ZMEmptyTile(glyph: .edzes, title: copy.title, text: emptyText,
                                action: copy.action.map { ($0, onAction) })
                }
            }
        }
    }

    /// The old page's ring said how far the backfill or the learning is („34 % betöltve", „5 éjszaka"): it leads the
    /// sentence here.
    private var emptyText: String {
        let orb = copy.orb.trimmingCharacters(in: .whitespaces)
        guard !orb.isEmpty, orb != "–", orb != "✓" else { return copy.sentence }
        return "\([orb, copy.orbCaption].compactMap { $0 }.joined(separator: " ")). \(copy.sentence)"
    }
}
