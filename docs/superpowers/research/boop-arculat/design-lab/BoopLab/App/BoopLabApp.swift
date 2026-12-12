import SwiftUI

// Boop — Design Lab. A throwaway, simulator-only app for comparing five visual directions on the four main screens.
// It shares nothing with the shipped app: no account, no network, no stored data; every value is an invented fixture.

@main
struct BoopLabApp: App {
    @StateObject private var lab = LabState()

    var body: some Scene {
        WindowGroup {
            Group {
                if lab.showGallery {
                    GalleryView().environmentObject(lab)
                } else {
                    LabPrototype(lab: lab)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: lab.showGallery)
        }
    }
}

/// Which view draws which concept. Each concept owns one root view in Concepts/<letter>/.
@ViewBuilder func conceptRoot(_ concept: Concept) -> some View {
    switch concept {
    case .a: ConceptARoot()
    case .b: ConceptBRoot()
    case .c: ConceptCRoot()
    case .d: ConceptDRoot()
    case .e: ConceptERoot()
    }
}

/// The lab's front page: the five directions, the comparison, and the shared library (Boop's mark, the three
/// motions, the graphics drawn in code).
struct GalleryView: View {
    @EnvironmentObject private var lab: LabState
    @State private var compare = false
    @State private var boop: BoopState = .jelen
    @State private var clip = "origin"
    @State private var replay = 0

    private var pal: Palette { Concept.b.palette(dark: lab.dark) }

    var body: some View {
        ZStack {
            pal.paper.ignoresSafeArea()
            LabScroll {
                VStack(alignment: .leading, spacing: 28) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Design Lab").font(.avenir(12, .demi)).textCase(.uppercase).tracking(1.6).foregroundStyle(pal.graphite)
                        Text("Boop — öt irány, négy képernyő").font(.avenir(30, .medium, relativeTo: .title)).foregroundStyle(pal.ink)
                        Text("Kitalált mintaadatokkal. Az éles alkalmazás változatlan.").font(.avenir(15)).foregroundStyle(pal.graphite)
                    }
                    controls
                    VStack(spacing: 0) { ForEach(Concept.allCases) { conceptRow($0) } }
                    Button { compare = true } label: {
                        Text("Két irány egymás mellett").font(.avenir(17, .demi)).foregroundStyle(pal.onInverse)
                            .frame(maxWidth: .infinity, minHeight: 52).background(pal.inverse, in: RoundedRectangle(cornerRadius: 2))
                    }
                    boopSection
                    motionSection
                    graphicsSection
                }
                .padding(.horizontal, 22).padding(.top, 24).padding(.bottom, 48)
            }
        }
        .environment(\.pal, pal)
        .preferredColorScheme(lab.dark ? .dark : .light)
        .fullScreenCover(isPresented: $compare) { CompareView(base: lab) }
        .onAppear {
            if let s = lab.launchBoop { boop = s }
            if let c = UserDefaults.standard.string(forKey: "clip") { clip = c }
            if UserDefaults.standard.bool(forKey: "compare") { compare = true }
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Kinézet", selection: $lab.dark) {
                Text("Világos grafit").tag(false)
                Text("Sötét kréta").tag(true)
            }
            .pickerStyle(.segmented)
            Picker("Állapot", selection: $lab.dataState) {
                ForEach(LabDataState.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
        }
    }

    private func conceptRow(_ c: Concept) -> some View {
        let p = c.palette(dark: lab.dark)
        return VStack(alignment: .leading, spacing: 12) {
            Rectangle().fill(pal.hair).frame(height: 1)
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(c.rawValue).font(.avenir(34, .ultraLight, relativeTo: .title)).foregroundStyle(pal.ink).frame(width: 30, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.name).font(.avenir(19, .demi, relativeTo: .headline)).foregroundStyle(pal.ink)
                    Text("\(c.magyar) · \(c.egySzo)").font(.avenir(14)).foregroundStyle(pal.graphite)
                }
                Spacer()
                HStack(spacing: 0) {
                    ForEach(Array([p.paper, p.ink, p.load, p.recovery].enumerated()), id: \.offset) { _, color in
                        Rectangle().fill(color).frame(width: 16, height: 16)
                    }
                }
                .overlay(Rectangle().strokeBorder(pal.hair, lineWidth: 1))
                .accessibilityHidden(true)
            }
            HStack(spacing: 8) {
                ForEach(LabTab.allCases) { tab in
                    Button {
                        lab.concept = c
                        lab.tab = tab
                        lab.showGallery = false
                    } label: {
                        Text(tab.title).font(.avenir(15, .demi)).foregroundStyle(pal.ink)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(pal.ink.opacity(0.4), lineWidth: 1))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(c.name), \(tab.title)")
                }
            }
        }
        .padding(.bottom, 16)
    }

    private func sectionTitle(_ eyebrow: String, _ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Rectangle().fill(pal.ink).frame(height: 1)
            Text(eyebrow).font(.avenir(11, .demi)).textCase(.uppercase).tracking(1.4).foregroundStyle(pal.graphite).padding(.top, 8)
            Text(title).font(.avenir(22, .medium, relativeTo: .title2)).foregroundStyle(pal.ink)
            Text(text).font(.avenir(14)).foregroundStyle(pal.graphite)
        }
    }

    private var boopSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionTitle("Közös", "Boop jele: nyitott gyűrű és pont", "A gyűrű nem forog. A pont él: a résben pihen, figyel, bejárja a gyűrűt, válaszol, elpihen, ünnepel.")
            HStack(spacing: 18) {
                BoopMark(state: boop, color: pal.ink).frame(width: 150, height: 150)
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(BoopState.allCases) { s in
                        Button { boop = s } label: {
                            HStack(spacing: 8) {
                                Circle().fill(boop == s ? pal.ink : .clear).overlay(Circle().strokeBorder(pal.ink, lineWidth: 1)).frame(width: 9, height: 9)
                                Text(s.title).font(.avenir(15, boop == s ? .demi : .regular)).foregroundStyle(pal.ink)
                            }
                            .frame(minHeight: 30, alignment: .leading).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            HStack(spacing: 22) {
                ForEach([56.0, 32.0, 20.0], id: \.self) { s in BoopMark(state: boop, color: pal.ink).frame(width: s, height: s) }
                BoopMark(state: boop, color: pal.ink, dot: pal.load).frame(width: 56, height: 56)
                BoopMark(state: boop, color: pal.ink, dot: pal.recovery).frame(width: 56, height: 56)
                Spacer()
                VStack(spacing: 4) {
                    BoopContourMark(color: pal.ink).frame(width: 56, height: 56)
                    Text("alternatíva").font(.avenir(11)).foregroundStyle(pal.graphite)
                }
            }
        }
    }

    private var motionSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Közös", "Három néma mozgás", "Origin: az első megnyitás. Ignition: edzés indítása. Completion: edzés lezárása.")
            Picker("Mozgás", selection: $clip) {
                Text("Origin").tag("origin")
                Text("Ignition").tag("ignition")
                Text("Completion").tag("completion")
            }
            .pickerStyle(.segmented)
            InkMotion(name: clip, loop: true)
                .id("\(clip)-\(replay)-\(lab.dark)")
                .frame(height: 300)
                .frame(maxWidth: .infinity)
        }
    }

    private var graphicsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionTitle("Közös", "Kódból rajzolt grafikák", "Mind adatból születik: a kép az értékek rajza, nem háttér.")
            ContourField(bumps: Fx.muscles.enumerated().map { i, m in
                Bump(x: 0.14 + 0.24 * Double(i % 4), y: i < 4 ? 0.32 : 0.7, amp: Double(m.level) / 100, r: 0.11)
            }, color: pal.ink).frame(height: 190)
            HStack(alignment: .center, spacing: 18) {
                OrbitRings(values: [0.34, 0.74, 0.78], colors: [pal.load, pal.recovery, pal.ink], track: pal.hair).frame(width: 130, height: 130)
                VStack(alignment: .leading, spacing: 14) {
                    Sparkline(values: Fx.metricGroups[1].metrics[1].series, band: Fx.metricGroups[1].metrics[1].band, color: pal.ink, bandColor: pal.recoveryTint).frame(height: 54)
                    RangeBar(value: 34, band: 20...40, top: 100, color: pal.load, track: pal.hair, bandColor: pal.loadTint)
                    WeekBars(loads: Fx.mezoLoads, current: Fx.mezoCurrent, color: pal.load, track: pal.ink.opacity(0.12)).frame(height: 44)
                }
            }
            HStack(spacing: 6) {
                ForEach(Array(Fx.learnGoodDays.enumerated()), id: \.offset) { i, good in
                    DustPile(amount: good ? 0.8 : 0.12, seed: UInt64(i + 3), color: pal.ink).frame(height: 54)
                }
            }
            HStack(spacing: 14) {
                Halftone(level: 0.9, mode: .radial, pitch: 5, color: pal.ink).frame(width: 96, height: 96)
                Hatch(spacing: 5, color: pal.ink).frame(height: 96).clipShape(Rectangle())
                NightBars(nights: Fx.nights, band: Fx.nightBand, color: pal.ink, quiet: pal.ink.opacity(0.3), bandColor: pal.ink.opacity(0.07)).frame(height: 96)
            }
        }
    }
}

/// The same screen in two directions, side by side. Each side is a live prototype of its own.
struct CompareView: View {
    @ObservedObject var base: LabState
    @StateObject private var left = LabState()
    @StateObject private var right = LabState()
    @Environment(\.dismiss) private var dismiss
    @State private var ready = false

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                picker($left.concept)
                Picker("Képernyő", selection: Binding(get: { left.tab }, set: { left.tab = $0; right.tab = $0 })) {
                    ForEach(LabTab.allCases) { Text($0.title).tag($0) }
                }
                picker($right.concept)
                Button("Kész") { dismiss() }
            }
            .padding(.horizontal, 12)
            GeometryReader { geo in
                let w = (geo.size.width - 6) / 2
                let scale = w / 440
                HStack(spacing: 6) {
                    pane(left, scale: scale, width: w, height: geo.size.height)
                    pane(right, scale: scale, width: w, height: geo.size.height)
                }
            }
        }
        .background(Color(white: base.dark ? 0.2 : 0.82).ignoresSafeArea())
        .onAppear {
            guard !ready else { return }
            ready = true
            for (state, fallback) in [(left, Concept.b), (right, Concept.c)] {
                state.concept = fallback
                state.tab = base.tab
                state.dark = base.dark
                state.dataState = base.dataState
                state.showGallery = false
                state.chrome = false
                state.sheet = nil
            }
            left.concept = base.concept
            if base.concept == .c { right.concept = .b }
            if let other = UserDefaults.standard.string(forKey: "with"), let c = Concept(rawValue: other.uppercased()) { right.concept = c }
        }
    }
    private func picker(_ selection: Binding<Concept>) -> some View {
        Picker("Koncepció", selection: selection) { ForEach(Concept.allCases) { Text($0.rawValue).tag($0) } }
    }
    private func pane(_ state: LabState, scale: CGFloat, width: CGFloat, height: CGFloat) -> some View {
        LabPrototype(lab: state)
            .frame(width: 440, height: height / scale)
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: width, height: height, alignment: .topLeading)
            .clipped()
    }
}
