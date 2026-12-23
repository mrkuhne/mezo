import SwiftUI
import BoopCore
import BoopDesign

struct BackfillStep: View {
    let link: HealthLink
    let onDone: () -> Void
    @Environment(Session.self) private var session

    var body: some View {
        VKFlowFrame(tone: .alvas, crumb: "Első lépések · Behúzás", eyebrow: "Egészség és naptár", title: "Behúzom az elmúlt 60 napot",
                    sub: "Pár perc, közben használhatod a telefont.", onBack: nil, scene: "kave") {
            switch link.sync.phase {
            case .idle, .running:
                running
            case .done(let summary):
                if let line = summaryLine(summary) {
                    VKCard {
                        HStack(alignment: .top, spacing: 12) {
                            VKBoopDot(size: 26)
                            (Text(line.0) + Text(line.1).bold() + Text(line.2))
                                .font(.body).foregroundStyle(VK.ink.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    failure("Nem látok adatot az Egészségből.", "Nézd meg: Egészség app › Megosztás › Appok › Atlas, és kapcsold be.")
                }
                if link.sync.calendarFailed { note("A naptáradat most nem tudtam elküldeni — a következő megnyitáskor újra próbálom.") }
                if link.calendarAccess == .denied { note("A naptárhoz nincs engedélyem — itt kapcsolhatod be: Beállítások › Atlas › Naptárak.") }
                VKButton("Tovább", action: onDone).padding(.top, 6)
            case .failed(let error):
                failure("Megakadtam.", syncErrorText(error))
                Button("Most kihagyom", action: onDone)
                    .font(.body.weight(.semibold)).foregroundStyle(VK.ink2).frame(maxWidth: .infinity).frame(height: 44)
            }
        }
        .onChange(of: link.sync.phase) { _, p in if p == .failed(.unauthorized) { session.signOut() } }
    }

    private func note(_ t: String) -> some View {
        Text(t).font(.footnote.weight(.medium)).foregroundStyle(VK.worse)
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
    }

    private func failure(_ title: String, _ text: String) -> some View {
        VKCard(padding: 20) {
            VStack(alignment: .leading, spacing: 10) {
                Text(title).font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                Text(text).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                VKButton("Újra próbálom", primary: false) { Task { await link.syncNow() } }
            }
        }
    }

    private var progress: Double {
        if case .running(let p) = link.sync.phase { return p }
        return 0
    }

    private var running: some View {
        VKCard {
            VStack(spacing: 16) {
                ZStack {
                    VKRing(spec: VKRingSpec(value: max(0.02, progress), hue: .alvas), size: 160, stroke: 14, sweeps: false)
                    Text("\(Int((progress * 100).rounded())) %").font(.system(.largeTitle, design: .rounded).weight(.semibold))
                        .foregroundStyle(VK.ink).monospacedDigit()
                        .contentTransition(.numericText(value: progress))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Behúzás: \(Int((progress * 100).rounded())) százalék")
                Text(countsLine).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink2).monospacedDigit()
                    .contentTransition(.numericText())
            }
            .frame(maxWidth: .infinity).padding(.vertical, 8)
        }
        .animation(.easeInOut(duration: 0.4), value: progress)
    }

    private var countsLine: String {
        guard let p = link.sync.pending else { return "Éjszakák · napok · edzések" }
        return "\(p.nights) éjszaka · \(p.days) nap · \(p.workouts) edzés"
    }
}
