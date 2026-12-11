import SwiftUI
import BoopCore
import BoopDesign

/// One habit's page (spec 2026-12-11 §4.3): its recipe sentence, how far it is from running by itself, the last
/// eight weeks, and what helps it.
struct SzokasHabitPage: View {
    let store: HabitStore
    let habit: SzHabitView
    let hue: SzHue
    @Environment(\.dismiss) private var dismiss
    @State private var formation: SzFormation?
    @State private var loaded = false
    @State private var wizard: SzWizardLaunch?

    static let stages = ["még tudatos", "épül", "kezd magától menni", "magától megy"]

    var body: some View {
        ScrollView {
            VStack(spacing: VK.gap) {
                VStack(spacing: 12) {
                    Spacer().frame(height: 64)
                    Text(chainLine).font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                    Text(habit.title).font(.largeTitle.weight(.bold)).foregroundStyle(.white).multilineTextAlignment(.center)
                    recipe.padding(.top, 4)
                }
                .padding(.horizontal, 20).padding(.bottom, 26).frame(maxWidth: .infinity)
                .background { RTLivingHero(tone: hue == .evening ? .alvas : .terheles) }
                VStack(spacing: VK.gap) {
                    RTCard(tint: hue.color) {
                        HStack {
                            Text("Mennyire megy már magától").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                            Spacer()
                            if let stage { Text(Self.stages[stage]).font(.subheadline.weight(.bold)).foregroundStyle(hue.text) }
                        }
                        vessel
                        Text(estimateLine).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    if let f = formation, !f.days.isEmpty {
                        RTCard(tint: hue.color) {
                            Text("Az elmúlt 8 hét").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                            grid(f.days)
                            HStack(spacing: 14) {
                                legend(hue.color, "megvolt"); legend(VK.worse.opacity(0.55), "kimaradt"); legend(VK.track, "nem volt napja")
                            }
                        }
                    }
                    if !signals.isEmpty {
                        RTCard(tint: hue.color) {
                            Text("Ami segít neki").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                            ForEach(signals, id: \.0) { s in signal(s.0, Double(s.1) / 100) }
                        }
                    }
                    if let c = chain, let current = c.habits.first(where: { $0.key == habit.key }) {
                        VKButton("Szerkesztem") { wizard = SzWizardLaunch(draft: .editing(current, chainKey: c.key, chain: c)) }
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden).background(VK.ground.ignoresSafeArea()).ignoresSafeArea(edges: .top)
        .overlay(alignment: .topLeading) {
            VKCloseButton(symbol: "chevron.left", label: "Vissza") { dismiss() }.padding(.leading, 16).padding(.top, 8)
        }
        .navigationBarBackButtonHidden()
        .task { formation = await store.formation(habit.key); loaded = true }
        .fullScreenCover(item: $wizard) { l in SzokasVarazslo(store: store, draft: l.draft) { wizard = nil } }
        .vkScheme()
    }

    // MARK: Parts

    private var chain: SzChainView? { store.chains.first { $0.habits.contains { $0.key == habit.key } } }

    private var chainLine: String {
        guard let c = chain, let i = c.habits.firstIndex(where: { $0.key == habit.key }) else { return "Szokás" }
        return "\(c.title) · \(i + 1)."
    }

    private var anchorTitle: String? {
        if let a = habit.anchorCopy, !a.isEmpty { return a }
        if let k = habit.anchorKey, let t = chain?.habits.first(where: { $0.key == k })?.title { return "miután: \(t.lowercased())" }
        return nil
    }

    private var recipe: some View {
        var t = Text("")
        if let a = anchorTitle {
            t = t + Text(a.prefix(1).uppercased() + a.dropFirst()).bold().foregroundStyle(.white)
                + Text(" → ").foregroundStyle(.white.opacity(0.8))
        }
        t = t + Text(habit.title).bold().foregroundStyle(.white)
        if let c = habit.celebration, !c.isEmpty {
            t = t + Text(". Ünneplésül: ").foregroundStyle(.white.opacity(0.8)) + Text(c).bold().foregroundStyle(.white)
        }
        return t.font(.title3).multilineTextAlignment(.center)
            .padding(16).background(RoundedRectangle(cornerRadius: 20).fill(.white.opacity(0.14)))
    }

    private var stage: Int? {
        guard let f = formation, let a = f.automaticityPct else { return nil }
        if a >= f.thresholdPct { return 3 }
        if a >= 60 { return 2 }
        if a >= 25 { return 1 }
        return 0
    }

    private var estimateLine: String {
        guard loaded else { return "Számolom…" }
        guard let f = formation else { return "Most nem értem el a becslést." }
        if f.automaticityPct == nil || f.reps < f.minReps {
            return "Még gyűlik az adat: \(max(1, f.minReps - f.reps)) ismétlés a becslésig."
        }
        if stage == 3 { return "Beérett: magától megy. Láncolj rá újat." }
        if let lo = f.weeksLo, let hi = f.weeksHi {
            let l = max(1, Int(lo.rounded())), h = max(l, Int(hi.rounded()))
            let range = l == h ? "\(l)" : "\(l)–\(h)"
            return "Még nagyjából \(range) hét, amíg magától megy. Egy kihagyás nem nulláz, csak lassít."
        }
        return "Egy kihagyás nem nulláz, csak lassít."
    }

    private var vessel: some View {
        let fill = Double(formation?.automaticityPct ?? 0) / 100
        return VStack(spacing: 8) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(VK.track)
                    Capsule().fill(LinearGradient(colors: [hue.color2, hue.color], startPoint: .leading, endPoint: .trailing))
                        .frame(width: g.size.width * fill)
                    ForEach([0.25, 0.6, Double(formation?.thresholdPct ?? 85) / 100], id: \.self) { m in
                        Rectangle().fill(VK.ground.opacity(0.6)).frame(width: 2).offset(x: g.size.width * m)
                    }
                }
            }
            .frame(height: 18)
            ViewThatFits(in: .horizontal) {
                HStack {
                    ForEach(Array(Self.stages.enumerated()), id: \.offset) { i, s in
                        Text(s).font(.caption2.weight(i == stage ? .bold : .regular)).foregroundStyle(i == stage ? VK.ink : VK.ink3)
                        if i < Self.stages.count - 1 { Spacer(minLength: 2) }
                    }
                }
                Text(stage.map { Self.stages[$0] } ?? "").font(.caption2.weight(.bold)).foregroundStyle(VK.ink)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(formation?.automaticityPct.map { "Magától megy: \($0) százalék" } ?? "Még nincs becslés")
    }

    /// The last 56 days as 8 week columns, Monday at the top.
    private func grid(_ days: [SzStreakDay]) -> some View {
        let byDate = Dictionary(days.map { ($0.date, $0.state) }, uniquingKeysWith: { a, _ in a })
        var cal = Calendar(identifier: .gregorian); cal.firstWeekday = 2; cal.timeZone = .current
        let today = cal.startOfDay(for: Date())
        let weekStart = cal.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let first = cal.date(byAdding: .day, value: -49, to: weekStart) ?? today
        let names = ["H", "K", "Sz", "Cs", "P", "Sz", "V"]
        return VStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { d in
                HStack(spacing: 4) {
                    Text(names[d]).font(.caption2).foregroundStyle(VK.ink3).frame(width: 18, alignment: .leading)
                    ForEach(0..<8, id: \.self) { w in
                        let date = cal.date(byAdding: .day, value: w * 7 + d, to: first) ?? today
                        let state = byDate[HabitStore.dayString(date)]
                        RoundedRectangle(cornerRadius: 4)
                            .fill(state == .done ? hue.color : state == .missed ? VK.worse.opacity(0.55) : VK.track)
                            .frame(height: 16)
                    }
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Az elmúlt 8 hétből \(days.filter { $0.state == .done }.count) nap megvolt")
    }

    private var signals: [(String, Int)] {
        guard let f = formation else { return [] }
        var out: [(String, Int)] = []
        if let t = f.timeConstancyPct { out.append(("Azonos napszak", t)) }
        if let a = f.anchorConstancyPct { out.append((anchorTitle.map { "Horgony: \($0)" } ?? "Horgony", a)) }
        if let c = f.consistencyPct { out.append(("Rendszeresség", c)) }
        return out
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 12, height: 12)
            Text(t).font(.caption).foregroundStyle(VK.ink2)
        }
    }

    private func signal(_ t: String, _ f: Double) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(t).font(.subheadline).foregroundStyle(VK.ink)
                Spacer()
                Text("\(Int(f * 100))%").font(.caption.weight(.bold)).foregroundStyle(VK.ink2)
            }
            RTFillLine(fraction: f, color: hue.color, delay: 0.4)
        }
        .accessibilityElement(children: .combine)
    }
}
