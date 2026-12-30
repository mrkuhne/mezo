import SwiftUI
import BoopCore
import BoopDesign

/// **The Szakértők page in Porcelán** (row 4, `mezo-r36n9.421.30`; owner round 2026-12-21): the same store, answers
/// and states as `SzakertokPage`, in Ma's teal, in three layers. The hero is „A mai teendő": the day's cards one after
/// the other in the page's one coloured card. Under it three doors, each to its own page: Kísérletek, Jóslatok,
/// Vélemények rólad. Who the seven experts are lives behind the „i".
struct PSzakertokPage: View {
    let store: SzakertokStore
    let onClose: () -> Void
    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @State private var sub: PSzkSub?
    @State private var info = false

    private var page: SzakertokPageData? {
        #if DEBUG
        if PSzkPreview.state == "loading" { return nil }
        #endif
        return store.page
    }
    private var pageState: SzakertokStore.LoadState {
        #if DEBUG
        switch PSzkPreview.state {
        case "failed": return .failed
        case "offline": return .offline
        case "loading": return .loading
        default: break
        }
        #endif
        return store.pageState
    }

    var body: some View {
        PSzBackPage(title: "Szakértők", onClose: onClose) {
            PCRoundButton("info", label: "Kik a szakértők?", size: 40, weight: .regular) { info = true }
        } content: {
            // the day's cards come from Ma's own load: answerable while the page data loads, fails or is offline
            if store.today?.cards.isEmpty == false {
                PSzkTodayHero(store: store, onCheckin: router.map { r in { r.open(.checkin) } })
            }
            if page == nil && (pageState == .failed || pageState == .offline) {
                retryRow
            } else if let page, page.available {
                let m = PSzkPageModel(page: page, todayCards: store.today?.cards ?? [])
                VStack(spacing: PC.gap) {
                    PSzkDoorCard(icon: .kiserlet, title: "Kísérletek", line: m.experimentsLine,
                                 hint: "Megnyitja a kísérleteket") { sub = .kiserletek }
                    PSzkDoorCard(icon: .joslat, title: "Jóslatok", line: m.predictionsLine,
                                 hint: "Megnyitja a jóslatokat") { sub = .joslatok }
                    PSzkDoorCard(icon: .velemeny, title: "Vélemények rólad",
                                 line: m.opinionsLine(answered: Set(store.answers.keys)),
                                 hint: "Megnyitja a szakértők véleményeit") { sub = .velemenyek }
                }
                if pageState == .failed || pageState == .offline { retryRow }
            } else if page != nil {
                PCAtlasNote(title: "A szakértők még nem írtak rólad",
                            text: "Ha Atlas elég mindent lát a napjaidból, a hét szakértő itt mondja el, mit gondol rólad, és kísérleteket javasol.")
            } else {
                loading
            }
        }
        .task { await store.loadPage() }
        .sheet(isPresented: $info) { PSzkInfoSheet().pcSheetStyle([.large]) }
        .navigationDestination(item: $sub) { s in
            switch s {
            case .kiserletek: PSzkExperimentsPage(store: store, onClose: { sub = nil })
            case .joslatok: PSzkPredictionsPage(store: store, onClose: { sub = nil })
            case .velemenyek: PSzkOpinionsPage(store: store, onClose: { sub = nil })
            }
        }
        #if DEBUG
        .task { if let s = UserDefaults.standard.string(forKey: "szakertokSub") { sub = PSzkSub(rawValue: s) } }
        .task { if UserDefaults.standard.bool(forKey: "szakertokInfo") { info = true } }
        #endif
    }

    private var loading: some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCBone(height: 84, radius: PC.tileRadius)
            PCBone(height: 84, radius: PC.tileRadius)
            PCBone(height: 84, radius: PC.tileRadius)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm a szakértőket")
    }

    private var retryRow: some View {
        PSzkRetryRow(offline: pageState == .offline) { Task { await store.loadPage() } }
    }
}

/// The area's three own pages.
enum PSzkSub: String, Identifiable, Hashable {
    case kiserletek, joslatok, velemenyek
    var id: String { rawValue }
}

/// „Most nem sikerült betölteni." with a raised „Újra".
struct PSzkRetryRow: View {
    let offline: Bool
    let retry: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(offline ? "Most nincs kapcsolat — amit korábban láttál, az látszik." : "Most nem sikerült betölteni.")
                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            PCSecondaryButton("Újra", symbol: "arrow.clockwise", action: retry)
        }
    }
}

/// A part of a Szakértők subpage that has nothing yet: the same card, with why it is empty and when it fills.
struct PSzkEmptyCard: View {
    let name: String
    let icon: String
    let headline: String
    let text: String
    var body: some View {
        PCCalmCard(name, icon: icon, hue: .recovery, pressed: true, inset: true) {
            VStack(alignment: .leading, spacing: 4) {
                Text(headline).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Text(text).font(PCFont.body).foregroundStyle(PC.ink2)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
        }
    }
}

/// A group with nothing in it yet: one quiet well, the headline and one sentence.
struct PSzkCalm: View {
    let headline: String
    let text: String
    var body: some View {
        PCWell(padding: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(headline).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}
