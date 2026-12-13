import SwiftUI
import BoopCore
import BoopDesign

/// Step 3, Health, in Atlas · Zúzmara: the classic `ConnectFlow` logic (the system sheet asks the real permission, then
/// the 60-day backfill runs and ends in its summary) inside the onboarding frame. The rows only show what the app reads;
/// they are not switches. The cabin's windows light up with the backfill: dark until the data comes, then as far as it got.
struct ZMConnectFlow: View {
    let link: HealthLink
    var showsBack = false
    let onDone: () -> Void
    @State private var step: Step = .permissions
    enum Step { case permissions, backfill }

    var body: some View {
        Group {
            switch step {
            case .permissions:
                ZMPermissionsStep(link: link, showsBack: showsBack, onSkip: onDone) {
                    step = .backfill
                    Task { await link.syncNow() }
                }
            case .backfill:
                ZMBackfillStep(link: link, onDone: onDone)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: step)
    }
}

/// One "what I read" row: a drawn mark, the source, its chips. Display only.
private struct ZMOnbReadRow: View {
    let glyph: ZMGlyph
    let title: String
    let chips: [(String, Bool)]   // (text, warn)

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZMGlyphView(glyph, size: 24).zmInk(.accent).frame(width: 40, height: 40)
                .background(Circle().fill(ZM.glacierSoft))
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.body.weight(.semibold)).zmInk(.primary)
                HStack(spacing: 6) {
                    ForEach(chips.indices, id: \.self) { i in ZMChip(chips[i].0, dot: chips[i].1 ? ZM.watch : nil) }
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

struct ZMPermissionsStep: View {
    let link: HealthLink
    let showsBack: Bool
    let onSkip: () -> Void
    let onAllowed: () -> Void
    @State private var busy = false

    var body: some View {
        ZMOnboardingFrame(stage: .health, eyebrow: "Első lépések · Egészség és naptár", title: "Kössük össze",
                          sub: "Ebből tudom, milyen napod lesz.", lights: 0.3, onBack: showsBack ? onSkip : nil) {
            ZMTile(.milk, padding: 18) {
                VStack(alignment: .leading, spacing: 18) {
                    ZMOnbReadRow(glyph: .heart, title: "Apple Egészség", chips: [("alvás", false), ("mozgás", false), ("pulzus", false)])
                    Rectangle().fill(ZM.hairline).frame(height: 1)
                    ZMOnbReadRow(glyph: .calendar, title: "Naptár",
                                 chips: calendarTags(link.calendarAccess).map { ($0.text, $0.warn) })
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if link.calendarAccess == .denied {
                Text("A naptárat a telefon Beállítások között kapcsolhatod be, ennél az appnál.")
                    .font(.footnote.weight(.medium)).foregroundStyle(ZM.watch).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
            ZMTile(.tinted, padding: 16) {
                HStack(alignment: .top, spacing: 12) {
                    ZMGlyphView(.spark, size: 20).zmInk(.accent)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Egy kérés").font(.subheadline.weight(.semibold)).zmInk(.primary)
                        Text("Amikor az iPhone megkérdezi, mennyi adatot adjon, a teljeset válaszd — így látom mind a 60 napot.")
                            .font(.subheadline).zmInk(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        } footer: {
            ZMOnbButton(title: busy ? "Pillanat…" : "Engedélyezem", busy: busy) { if !busy { allow() } }
            ZMOnbButton(title: "Most kihagyom", kind: .quiet, action: onSkip)
        }
        .task { await link.refreshCalendarAccess() }
    }

    private func allow() {
        busy = true
        Task {
            await link.requestPermissions()
            busy = false
            onAllowed()
        }
    }
}

struct ZMBackfillStep: View {
    let link: HealthLink
    let onDone: () -> Void
    @Environment(Session.self) private var session

    private var progress: Double {
        if case .running(let p) = link.sync.phase { return p }
        if case .done = link.sync.phase { return 1 }
        return 0
    }

    var body: some View {
        ZMOnboardingFrame(stage: .health, eyebrow: "Első lépések · Egészség és naptár", title: "Behúzom az elmúlt 60 napot",
                          sub: "Pár perc, közben használhatod a telefont.", lights: progress) {
            switch link.sync.phase {
            case .idle, .running:
                running
            case .done(let summary):
                if let line = summaryLine(summary) {
                    ZMTile(.milk, padding: 18) {
                        HStack(alignment: .top, spacing: 12) {
                            ZMGlyphView(.atlas, size: 24, weight: 1.5).zmInk(.accent)
                            (Text(line.0) + Text(line.1).bold() + Text(line.2))
                                .font(.body).zmInk(.primary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    failure("Nem látok adatot az Egészségből.", "Nézd meg: Egészség app › Megosztás › Appok, itt válaszd ki ezt az appot, és kapcsold be.")
                }
                if link.sync.calendarFailed { note("A naptáradat most nem tudtam elküldeni — a következő megnyitáskor újra próbálom.") }
                if link.calendarAccess == .denied { note("A naptárhoz nincs engedélyem — a telefon Beállítások között kapcsolhatod be, ennél az appnál.") }
            case .failed(let error):
                failure("Megakadtam.", syncErrorText(error))
            }
        } footer: {
            switch link.sync.phase {
            case .done: ZMOnbButton(title: "Tovább", action: onDone)
            case .failed: ZMOnbButton(title: "Most kihagyom", kind: .quiet, action: onDone)
            default: EmptyView()
            }
        }
        .onChange(of: link.sync.phase) { _, p in if p == .failed(.unauthorized) { session.signOut() } }
    }

    private func note(_ t: String) -> some View {
        Text(t).font(.footnote.weight(.medium)).foregroundStyle(ZM.watch)
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
    }

    private func failure(_ title: String, _ text: String) -> some View {
        ZMTile(.milk, padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text(title).font(.title3.weight(.semibold)).zmInk(.primary)
                Text(text).font(.subheadline).zmInk(.secondary).fixedSize(horizontal: false, vertical: true)
                ZMButton("Újra próbálom", kind: .quiet) { Task { await link.syncNow() } }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var running: some View {
        ZMTile(.milk, padding: 18) {
            VStack(spacing: 16) {
                ZMOnbRing(progress: max(0.02, progress))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Behúzás: \(Int((progress * 100).rounded())) százalék")
                Text(countsLine).font(.subheadline.weight(.medium)).zmInk(.secondary).monospacedDigit()
                    .contentTransition(.numericText())
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
        .animation(ZMMotion.numeric, value: progress)
    }

    private var countsLine: String {
        guard let p = link.sync.pending else { return "Éjszakák · napok · edzések" }
        return "\(p.nights) éjszaka · \(p.days) nap · \(p.workouts) edzés"
    }
}

/// The backfill's progress in the kit's style: a thin glacier ring on a frost track, the percent as a light numeral.
private struct ZMOnbRing: View {
    let progress: Double
    var body: some View {
        ZStack {
            Circle().stroke(ZM.frost, lineWidth: 5)
            Circle().trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(ZM.glacier, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            ZMNumeral("\(Int((progress * 100).rounded()))", unit: "%", size: 44)
        }
        .frame(width: 150, height: 150)
        .padding(.vertical, 6)
    }
}
