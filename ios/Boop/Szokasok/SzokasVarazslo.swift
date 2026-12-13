import SwiftUI
import BoopCore
import BoopDesign

/// The habit wizard (spec 2026-12-11 §4.4, look = spike round 3): lánc · horgony · pici tett · nehézség · pipálás ·
/// ünneplés · vállalom. Every step is saved to the draft, so closing it keeps what he typed.
struct SzokasVarazslo: View {
    let store: HabitStore
    @State var draft: HabitDraft
    var onClose: () -> Void
    /// Called once the habit is saved (before the cover closes).
    var onSaved: () -> Void = {}
    /// false: closing leaves the saved half-done draft alone (a kept experiment must not overwrite his own draft).
    var keepsDraft = true

    @State private var ownAnchor = ""
    @State private var ownCheer = ""
    @State private var vowed = false
    @State private var vowBurst = 0
    @State private var landed = false
    @State private var scrolling = false
    @State private var saving = false
    @State private var saved = 0
    @FocusState private var typing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    let count = 7
    private var step: Int { min(max(draft.step, 1), count) }
    private var chain: SzChainView? { store.chains.first { $0.key == draft.chainKey } }
    private var szHue: SzHue { chain?.hue ?? (draft.chainKey.contains("esti") ? .evening : .morning) }
    private var hue: Color { szHue.color }
    private var hue2: Color { szHue == .evening ? VK.regen : VK.terheles2 }
    private var editing: Bool { draft.editingDefId != nil }

    private var grid: [GridItem] {
        typeSize.isAccessibilitySize ? [GridItem(.flexible())] : [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
    }

    // MARK: Choices from his chain

    private var anchors: [SzOption] {
        var out: [SzOption] = []
        let habits = (chain?.habits ?? []).filter { $0.defId != draft.editingDefId }
        for h in habits.suffix(2) {
            let strong = (h.strengthPct ?? 0) >= 60
            out.append(SzOption(key: "h:\(h.key)", title: "Kész: \(h.title.lowercased())",
                                line: "a lánc \((chain?.habits.firstIndex(of: h) ?? 0) + 1). szeme", art: h.art(szHue),
                                why: strong ? "A lánc előző szeme a legjobb horgony: ez már \(h.strengthPct ?? 0)%-ban magától megy, rá lehet építeni."
                                            : "Pont utána jön, ugyanott vagy. Tedd a kellékét oda, ahol ezt csinálod, és a jel magától ott lesz.",
                                tag: "láncból"))
        }
        out += SzChoices.moments(szHue).map { var o = $0; o.key = "m:\(o.title)"; return o }
        out.append(SzOption(key: "own", title: "Saját szavakkal", line: "bármi, ami naponta megvan", art: "ikon-text",
                            why: SzChoices.ownWhy))
        return out
    }

    private var anchorKey: String? {
        switch draft.anchor {
        case .habit(let k)?: "h:\(k)"
        case .moment(let s)?: "m:\(s)"
        case .own?: "own"
        case nil: nil
        }
    }

    private var anchorText: String? {
        switch draft.anchor {
        case .habit(let k)?: chain?.habits.first { $0.key == k }.map { "megvolt: \($0.title.lowercased())" }
        case .moment(let s)?: s.lowercased()
        case .own(let s)?: s.isEmpty ? nil : s
        case nil: nil
        }
    }

    private var cheerOptions: [SzOption] {
        SzChoices.cheers + [SzOption(key: "own", title: "Saját szavakkal", art: "ikon-text", why: SzChoices.cheerOwnWhy)]
    }
    private var cheerKey: String? {
        if draft.celebration.isEmpty { return nil }
        return SzChoices.cheers.contains { $0.key == draft.celebration } ? draft.celebration : "own"
    }

    private var meta: (eyebrow: String, title: String, line: String, art: String) {
        switch step {
        case 1: ("Lánc", "Melyik láncba kerül?", "A reggeli elindítja a napot, az esti előkészíti az alvást.", szHue.art)
        case 2: ("Horgony", "Mi után jön?", "Egy szokás akkor ragad, ha egy biztos pillanathoz kötöd.", "ikon-bell")
        case 3: ("Pici tett", "Mi a pici tett?", "Olyan pici legyen, hogy a legrosszabb napon is megcsináld.", "ikon-steps")
        case 4: ("Mennyibe kerül", "Mennyire nehéz?", "Négy gyors kérdés. Ha sok, segítek kisebbre venni.", "ikon-load")
        case 5: ("Pipálás", "Honnan tudjuk, hogy megvolt?", "Ha az adataidból látszik, nem kell pipálnod.", "ikon-checkin")
        case 6: ("Ünneplés", "Hogyan ünnepled?", "Rögtön utána. Ettől rögzül — tényleg.", "ikon-react-good")
        default: ("Vállalom", "Ilyen lesz a láncod", "Egy ígéret magadnak, nem egy beállítás.", "ikon-target")
        }
    }

    private var canGo: Bool {
        switch step {
        case 2:
            if case .own(let s)? = draft.anchor { return !s.trimmingCharacters(in: .whitespaces).isEmpty }
            return draft.anchor != nil
        case 3: return !draft.act.trimmingCharacters(in: .whitespaces).isEmpty
        case 6: return !draft.celebration.trimmingCharacters(in: .whitespaces).isEmpty
        case 7:
            guard vowed, !saving else { return false }
            if let chain, draft.needsPark(chain: chain) { return draft.parkDefId != nil }
            return true
        default: return true
        }
    }

    // MARK: Body

    var body: some View {
        let m = meta
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 0) {
                    HStack {
                        VKCloseButton(symbol: "chevron.left", label: "Vissza") { go(-1) }
                        Spacer()
                        Text(editing ? "Szokás szerkesztése" : "Új szokás").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        Spacer()
                        VKCloseButton(label: "Félbehagyom") { close(keep: true) }
                    }
                    .padding(.horizontal, 16).padding(.top, 8)
                    dots.padding(.top, 12)
                    SzFloatIcon(art: m.art, hue: hue).padding(.top, 8).id("icon\(step)\(draft.chainKey)")
                        .transition(.scale(scale: 0.5).combined(with: .opacity))
                    VStack(spacing: 6) {
                        Text(m.eyebrow.uppercased()).font(.caption.weight(.bold)).tracking(1.2).foregroundStyle(VK.ink2)
                        Text(m.title).font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader)
                        Text(m.line).font(.body).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 24)
                    sentence.padding(.horizontal, 20).padding(.top, 18)
                }
                .padding(.bottom, 24).frame(maxWidth: .infinity)
                .background { RTLivingHero(tone: szHue == .evening ? .alvas : .terheles).animation(.easeInOut(duration: 0.6), value: draft.chainKey) }
                VStack(spacing: 16) { content }.padding(.horizontal, 20)
                    .id(step)
                    .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                                     removal: .move(edge: .leading).combined(with: .opacity)))
                if let line = store.errorLine, step == count {
                    Text(line).font(.footnote).foregroundStyle(VK.worse).padding(.horizontal, 20)
                }
                Color.clear.frame(height: 24)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .onScrollPhaseChange { _, phase in scrolling = phase.isScrolling || UserDefaults.standard.bool(forKey: "szokasScroll") }
        .animation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.2), value: step)
        .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.3), value: draft.chainKey)
        .scrollIndicators(.hidden).background(PRGround().ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                if step == 4 { floatingGauge.transition(.move(edge: .bottom).combined(with: .opacity)) }
                VKButton(step == count ? (saving ? "Mentem…" : editing ? "Mentem" : "Vállalom") : "Tovább") { go(1) }
                    .disabled(!canGo)
                    .opacity(canGo ? 1 : 0.5)
            }
            .padding(.horizontal, 20).padding(.bottom, 8).padding(.top, 12)
            .background(LinearGradient(colors: [VK.ground.opacity(0), VK.ground], startPoint: .top, endPoint: .center).ignoresSafeArea())
        }
        .sensoryFeedback(.success, trigger: saved)
        .onAppear(perform: seedOwn)
        .onChange(of: draft) { _, d in if !saving, keepsDraft { store.drafts?.save(d) } }
        .vkScheme()
    }

    private func seedOwn() {
        if draft.step < 1 { draft.step = 1 }
        if case .own(let s)? = draft.anchor { ownAnchor = s }
        if cheerKey == "own" { ownCheer = draft.celebration }
        if editing { vowed = true }
    }

    private func go(_ d: Int) {
        typing = false
        if d < 0, step == 1 { close(keep: true); return }
        if d > 0, step == count { Task { await save() }; return }
        draft.step = min(max(step + d, 1), count)
        if draft.step == count { landed = false }
    }

    private func close(keep: Bool) {
        if keepsDraft { if keep, !editing { store.drafts?.save(draft) } else { store.drafts?.clear() } }
        onClose()
    }

    private func save() async {
        saving = true
        let ok = await store.save(draft, clearingDraft: keepsDraft)
        saving = false
        if ok {
            saved += 1; onSaved()
            // the first vow is when the chain reminders are worth asking for (once; the system remembers the answer)
            Task { await SzokasReminders.refresh(store, askPermission: true) }
            try? await Task.sleep(for: .milliseconds(450)); onClose()
        }
    }

    // MARK: Head

    private var dots: some View {
        HStack(spacing: 6) {
            ForEach(1...count, id: \.self) { i in
                Capsule().fill(i <= step ? AnyShapeStyle(LinearGradient(colors: [hue, hue2], startPoint: .leading, endPoint: .trailing)) : AnyShapeStyle(VK.track))
                    .frame(width: i == step ? 30 : 9, height: 9)
                    .shadow(color: i == step ? hue.opacity(0.6) : .clear, radius: 6)
            }
        }
        .animation(.spring(duration: 0.5, bounce: 0.4), value: step)
        .accessibilityElement().accessibilityLabel("\(step). lépés a \(count)-ból")
    }

    /// The recipe sentence filling up live.
    private var sentence: some View {
        let actArt = SzChoices.ideas(szHue).first { $0.title == draft.act }?.art ?? "ikon-steps"
        let cheerArt = cheerOptions.first { $0.key == cheerKey }?.art ?? "ikon-react-good"
        let anchorArt = anchors.first { $0.key == anchorKey }?.art ?? "ikon-bell"
        return VStack(spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { Text("Miután").font(.headline).foregroundStyle(VK.ink2); slot(step >= 2 ? anchorText : nil, anchorArt) }
                VStack(spacing: 6) { Text("Miután").font(.headline).foregroundStyle(VK.ink2); slot(step >= 2 ? anchorText : nil, anchorArt) }
            }
            slot(step >= 3 && !draft.act.isEmpty ? draft.act : nil, actArt)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { Text("Ünneplésül:").font(.headline).foregroundStyle(VK.ink2); slot(step >= 6 && !draft.celebration.isEmpty ? draft.celebration : nil, cheerArt) }
                VStack(spacing: 6) { Text("Ünneplésül:").font(.headline).foregroundStyle(VK.ink2); slot(step >= 6 && !draft.celebration.isEmpty ? draft.celebration : nil, cheerArt) }
            }
        }
        .padding(16).frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.ultraThinMaterial)
            RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
        }
        .animation(.spring(duration: 0.5, bounce: 0.45), value: step)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func slot(_ v: String?, _ art: String) -> some View {
        if let v {
            HStack(spacing: 6) {
                VKGlossIcon(symbol: "circle", hue: hue, size: 9, art: art).frame(width: 20, height: 20)
                Text(v).font(.headline).foregroundStyle(VK.ink).lineLimit(3)
            }
            .padding(.leading, 6).padding(.trailing, 12).padding(.vertical, 5)
            .background(Capsule().fill(LinearGradient(colors: [hue.opacity(0.35), hue2.opacity(0.22)], startPoint: .leading, endPoint: .trailing)))
            .transition(.scale(scale: 0.4).combined(with: .opacity))
        } else {
            Capsule().strokeBorder(VK.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])).frame(width: 120, height: 30)
                .transition(.opacity)
        }
    }

    // MARK: Steps

    @ViewBuilder private var content: some View {
        switch step {
        case 1: chainStep
        case 2: anchorStep
        case 3: actStep
        case 4: effortStep
        case 5: howStep
        case 6: cheerStep
        default: vowStep
        }
    }

    private var chainStep: some View {
        let lanes = store.chains.filter(\.isActive)
        let picked = chain
        return VStack(spacing: 16) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { ForEach(lanes) { lane($0) } }
                VStack(spacing: 12) { ForEach(lanes) { lane($0) } }
            }
            if let picked {
                SzWhy(title: picked.hue == .morning ? "Miért reggel?" : "Miért este?",
                      line: whyChain(picked), hue: picked.hue.color,
                      reserve: lanes.map(whyChain))
            }
        }
    }

    private func whyChain(_ c: SzChainView) -> String {
        let base = c.hue == .morning ? "Reggel még tiszta a fejed, és kevesebb dolog szól közbe."
                                     : "Az esti lánc a jó alvást készíti elő: ami este rendben van, az reggel energiaként jön vissza."
        return c.habits.count >= HabitChains.cap
            ? base + " Ebben már \(c.habits.count) szokás van, ez a határ — ha ezt hozzáteszed, egyet pihentetünk."
            : base + " Itt még van hely."
    }

    private func lane(_ c: SzChainView) -> some View {
        let on = draft.chainKey == c.key
        let c1 = c.hue.color, c2 = c.hue == .evening ? VK.regen : VK.terheles2
        return Button { draft.chainKey = c.key; draft.anchor = nil; draft.parkDefId = nil } label: {
            VStack(spacing: 10) {
                VKGlossIcon(symbol: "circle", hue: c1, size: 26, art: c.hue.art).frame(width: 60, height: 60)
                    .scaleEffect(on ? 1.15 : 0.95).rotationEffect(.degrees(on ? -8 : 0))
                Text(c.title).font(.headline).foregroundStyle(VK.ink)
                HStack(spacing: 4) {
                    ForEach(0..<min(c.habits.count, 6), id: \.self) { _ in
                        Circle().fill(c1).frame(width: 9, height: 9)
                    }
                    Circle().strokeBorder(on ? c1 : VK.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [2, 2])).frame(width: 12, height: 12)
                        .overlay { if on { Text("+").font(.caption2.weight(.heavy)).foregroundStyle(c1) } }
                }
                Text(c.habits.count >= HabitChains.cap ? "tele · egy pihen" : "van hely").font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
            }
            .padding(.vertical, 18).frame(maxWidth: .infinity)
            .background {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(LinearGradient(colors: [c1.opacity(on ? 0.40 : 0.10), c2.opacity(on ? 0.18 : 0.04)], startPoint: .top, endPoint: .bottom))
                RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(on ? c1 : VK.hairline, lineWidth: on ? 2 : 1)
            }
            .shadow(color: on ? c1.opacity(0.35) : .clear, radius: 14, y: 6)
            .scaleEffect(on ? 1 : 0.96)
        }
        .buttonStyle(.plain)
        .disabled(editing)
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    private var anchorStep: some View {
        let options = anchors
        let current = options.first { $0.key == anchorKey } ?? options.first
        return VStack(spacing: 16) {
            SzWhy(title: "Miért jó ez horgonynak?", line: current?.why ?? SzChoices.ownWhy, hue: hue, reserve: options.map(\.why))
            LazyVGrid(columns: grid, spacing: 12) {
                ForEach(options) { o in
                    SzTile(o: o, hue: hue, on: anchorKey == o.key) {
                        if o.key.hasPrefix("h:") { draft.anchor = .habit(String(o.key.dropFirst(2))) }
                        else if o.key.hasPrefix("m:") { draft.anchor = .moment(String(o.key.dropFirst(2))) }
                        else { draft.anchor = .own(ownAnchor); typing = true }
                    }
                }
            }
            if anchorKey == "own" {
                TextField("pl. miután leparkoltam", text: $ownAnchor)
                    .font(.title3.weight(.semibold)).foregroundStyle(VK.ink).focused($typing)
                    .padding(16).background { VKGlass() }
                    .onChange(of: ownAnchor) { _, s in draft.anchor = .own(s) }
            }
        }
    }

    private var actStep: some View {
        let words = draft.act.split(separator: " ").count
        let small = words <= 6
        return VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("A tett").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    Spacer()
                    HStack(spacing: 4) {
                        ForEach(0..<3, id: \.self) { k in
                            Capsule().fill(k < min(3, max(1, (words + 2) / 3)) ? (small ? VK.regen : VK.worse) : VK.track).frame(width: 14, height: 6)
                        }
                        Text(small ? "pici — jó" : "lehetne kisebb").font(.caption.weight(.bold)).foregroundStyle(small ? VK.regen : VK.worse)
                            .contentTransition(.interpolate)
                    }
                    .animation(.spring(duration: 0.4), value: words)
                    .accessibilityElement().accessibilityLabel(small ? "Mérete: pici, jó" : "Mérete: lehetne kisebb")
                }
                TextField("pl. kiiszom egy pohár vizet", text: $draft.act, axis: .vertical)
                    .font(.title3.weight(.semibold)).foregroundStyle(VK.ink).focused($typing)
                Text("A billentyűzet mikrofonjával el is mondhatod.").font(.footnote).foregroundStyle(VK.ink3)
            }
            .padding(16).background { VKGlass() }
            VStack(alignment: .leading, spacing: 10) {
                Text("Ötletek egy koppintásra").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                LazyVGrid(columns: grid, spacing: 10) {
                    ForEach(SzChoices.ideas(szHue)) { idea in
                        let on = draft.act == idea.title
                        Button { withAnimation(.spring(duration: 0.4, bounce: 0.4)) { draft.act = idea.title } } label: {
                            HStack(spacing: 8) {
                                VKGlossIcon(symbol: "circle", hue: hue, size: 12, art: idea.art).frame(width: 28, height: 28)
                                    .scaleEffect(on ? 1.15 : 1)
                                Text(idea.title).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink).multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .padding(10).frame(maxWidth: .infinity, minHeight: 58)
                            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(hue.opacity(on ? 0.25 : 0.07)))
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(on ? hue : .clear, lineWidth: 1.5))
                        }
                        .buttonStyle(.plain).sensoryFeedback(.selection, trigger: on)
                        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                    }
                }
            }
            let smallWhy = "A pici tettet a legrosszabb napon is megcsinálod — így nem szakad meg a sorozat. Ha kedved van, csinálj többet; a pipához ennyi elég."
            let bigWhy = "Ez már egy egész feladat. Vedd ki belőle az első mozdulatot: ne „edzek”, hanem „felveszem a cipőm”."
            SzWhy(title: "Miért ilyen pici?", line: small ? smallWhy : bigWhy, hue: small ? VK.regen : VK.worse, reserve: [smallWhy, bigWhy])
        }
    }

    private var effortLevel: Int { let t = draft.effort.reduce(0, +); return t <= 2 ? 0 : (t <= 5 ? 1 : 2) }

    private var effortStep: some View {
        VStack(spacing: 14) {
            VStack(spacing: 0) {
                ForEach(Array(SzChoices.effortQuestions.enumerated()), id: \.offset) { k, q in
                    if k > 0 { RTLine() }
                    effortRow(k, q.title, q.art, q.grades)
                }
            }
            .background { VKGlass() }
            SzWhy(title: "Miért kérdezem?", line: SzChoices.effortWhy[effortLevel],
                  hue: [VK.regen, VK.terheles, VK.worse][effortLevel], reserve: SzChoices.effortWhy)
        }
    }

    private func effortRow(_ k: Int, _ title: String, _ art: String, _ grades: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                VKGlossIcon(symbol: "circle", hue: hue, size: 12, art: art).frame(width: 28, height: 28).accessibilityHidden(true)
                Text(title).font(.headline).foregroundStyle(VK.ink)
            }
            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { g in
                    let on = draft.effort[k] == g
                    let c = [VK.regen, VK.terheles, VK.worse][g]
                    Button { withAnimation(.spring(duration: 0.4, bounce: 0.45)) { draft.effort[k] = g } } label: {
                        VStack(spacing: 6) {
                            HStack(alignment: .bottom, spacing: 3) {
                                ForEach(0..<3, id: \.self) { b in
                                    Capsule().fill(b <= g ? (on ? c : VK.ink3) : VK.track).frame(width: 6, height: CGFloat(8 + b * 6))
                                }
                            }
                            .frame(height: 22, alignment: .bottom)
                            Text(grades[g]).font(.caption.weight(.semibold)).foregroundStyle(on ? VK.ink : VK.ink2)
                                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 10).padding(.horizontal, 6).frame(maxWidth: .infinity, minHeight: 70)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(on ? c.opacity(0.22) : VK.track.opacity(0.5)))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(on ? c : .clear, lineWidth: 1.5))
                        .scaleEffect(on ? 1.04 : 1)
                    }
                    .buttonStyle(.plain).sensoryFeedback(.selection, trigger: on)
                    .accessibilityLabel("\(title) \(grades[g])")
                    .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                }
            }
        }
        .padding(14)
    }

    /// The meter above „Tovább": big while the page rests, a slim pill while it scrolls.
    private var floatingGauge: some View {
        let total = draft.effort.reduce(0, +)
        let level = effortLevel
        let color = [VK.regen, VK.terheles, VK.worse][level]
        let label = ["Könnyű", "Közepes", "Nehéz"][level]
        let f = Double(total) / 8
        let small = scrolling || typeSize.isAccessibilitySize
        let d: CGFloat = small ? 34 : 92
        let lw: CGFloat = small ? 6 : 11
        return HStack(spacing: small ? 10 : 16) {
            ZStack {
                Circle().trim(from: 0.5, to: 1).stroke(VK.track, style: StrokeStyle(lineWidth: lw, lineCap: .round))
                Circle().trim(from: 0.5, to: 0.5 + 0.5 * max(0.04, f))
                    .stroke(AngularGradient(colors: [VK.regen, VK.terheles, VK.worse], center: .center, startAngle: .degrees(180), endAngle: .degrees(360)),
                            style: StrokeStyle(lineWidth: lw, lineCap: .round))
                Capsule().fill(VK.ink).frame(width: small ? 2.5 : 3.5, height: d * 0.36).offset(y: -d * 0.18)
                    .rotationEffect(.degrees(-90 + 180 * f))
                Circle().fill(VK.ink).frame(width: small ? 6 : 10)
            }
            .frame(width: d, height: d).frame(height: d * 0.58, alignment: .top).offset(y: d * 0.08)
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(small ? .headline : .title2.weight(.bold)).foregroundStyle(color).contentTransition(.interpolate)
                if !small {
                    Text("ennyibe kerül most a szokás").font(.caption).foregroundStyle(VK.ink2).transition(.opacity)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, small ? 14 : 18).padding(.vertical, small ? 8 : 14)
        .background {
            RoundedRectangle(cornerRadius: small ? 22 : 28, style: .continuous).fill(.ultraThinMaterial)
            RoundedRectangle(cornerRadius: small ? 22 : 28, style: .continuous).fill(color.opacity(0.14))
            RoundedRectangle(cornerRadius: small ? 22 : 28, style: .continuous).strokeBorder(color.opacity(0.5), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.3), radius: 16, y: 6)
        .frame(maxWidth: small ? 220 : .infinity)
        .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.3), value: small)
        .animation(reduceMotion ? nil : .spring(duration: 0.6, bounce: 0.35), value: total)
        .accessibilityElement().accessibilityLabel("Nehézség: \(label)")
    }

    private var derivedMetric: String? { if case .derived(let m) = draft.tick { return m } else { return nil } }

    private var howStep: some View {
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                howTile(manual: true, "Én pipálom", "Egy koppintás a Ma oldalon", hue)
                howTile(manual: false, "Az adataimból", "Magától kipipálódik", VK.regen)
            }
            if derivedMetric != nil {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Miből látszik?").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    LazyVGrid(columns: grid, spacing: 8) {
                        ForEach(SzDraftTick.derivedNames, id: \.metric) { d in
                            let on = derivedMetric == d.metric
                            Button { draft.tick = .derived(d.metric) } label: {
                                Text(d.name).font(.footnote.weight(.semibold)).foregroundStyle(on ? VK.onHue : VK.ink)
                                    .padding(.vertical, 10).frame(maxWidth: .infinity)
                                    .background(Capsule().fill(on ? VK.regen : VK.track))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                        }
                    }
                }
            }
            let manualWhy = "Amit a telefon nem lát, azt te pipálod. A koppintás egyben a pillanat is, amikor megünnepled."
            let dataWhy = "Ha a tett nyomot hagy — mérlegelés, edzés, fehérjés reggeli, lefekvés —, a pipa magától jön, neked csak csinálnod kell."
            SzWhy(title: derivedMetric == nil ? "Miért pipálj te?" : "Honnan látom?", line: derivedMetric == nil ? manualWhy : dataWhy,
                  hue: derivedMetric == nil ? hue : VK.regen, reserve: [manualWhy, dataWhy])
        }
    }

    private func howTile(manual: Bool, _ title: String, _ line: String, _ c: Color) -> some View {
        let on = (derivedMetric == nil) == manual
        return Button {
            if manual { draft.tick = .manual } else if derivedMetric == nil { draft.tick = .derived(SzDraftTick.derivedNames[0].metric) }
        } label: {
            VStack(spacing: 12) {
                TimelineView(.animation(minimumInterval: 1.2, paused: reduceMotion || !on)) { ctx in
                    let beat = Int(ctx.date.timeIntervalSinceReferenceDate / 1.2) % 2 == 0
                    ZStack {
                        Circle().fill(c.opacity(0.15)).frame(width: 74, height: 74)
                        if manual {
                            RTTick(color: c, size: 44, filled: !on || beat).scaleEffect(on && beat ? 1.1 : 1)
                        } else {
                            VStack(spacing: 4) {
                                VKGlossIcon(symbol: "circle", hue: c, size: 14, art: "ikon-trend").frame(width: 32, height: 32)
                                Text("adatból").font(.caption2.weight(.bold)).foregroundStyle(VK.onHue)
                                    .padding(.horizontal, 6).padding(.vertical, 2).background(Capsule().fill(c))
                                    .opacity(!on || beat ? 1 : 0.35)
                            }
                        }
                    }
                    .animation(.spring(duration: 0.5, bounce: 0.5), value: beat)
                }
                .accessibilityHidden(true)
                Text(title).font(.headline).foregroundStyle(VK.ink)
                Text(line).font(.footnote).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
            }
            .padding(.vertical, 18).padding(.horizontal, 10).frame(maxWidth: .infinity)
            .background {
                RoundedRectangle(cornerRadius: 26, style: .continuous).fill(c.opacity(on ? 0.22 : 0.06))
                RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(on ? c : VK.hairline, lineWidth: on ? 2 : 1)
            }
            .scaleEffect(on ? 1 : 0.96)
        }
        .buttonStyle(.plain)
        .animation(.spring(duration: 0.45, bounce: 0.4), value: on)
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    private var cheerStep: some View {
        let options = cheerOptions
        let current = options.first { $0.key == cheerKey } ?? options[1]
        return VStack(spacing: 16) {
            SzWhy(title: "Miért ünnepelj?", line: current.why, hue: hue, reserve: options.map(\.why))
            LazyVGrid(columns: grid, spacing: 12) {
                ForEach(options) { o in
                    SzTile(o: o, hue: hue, on: cheerKey == o.key) {
                        if o.key == "own" { draft.celebration = ownCheer.isEmpty ? " " : ownCheer; typing = true }
                        else { draft.celebration = o.key }
                    }
                }
            }
            if cheerKey == "own" {
                TextField("pl. tapsolok egyet", text: $ownCheer)
                    .font(.title3.weight(.semibold)).foregroundStyle(VK.ink).focused($typing)
                    .padding(16).background { VKGlass() }
                    .onChange(of: ownCheer) { _, s in draft.celebration = s.isEmpty ? " " : s }
            }
        }
    }

    private var vowStep: some View {
        let all = chain?.habits ?? []
        let habits = all.filter { $0.defId != draft.editingDefId }
        let park = chain.map { draft.needsPark(chain: $0) } ?? false
        let newArt = SzChoices.ideas(szHue).first { $0.title == draft.act }?.art ?? "ikon-steps"
        let mine = draft.act.isEmpty ? "Új szokás" : draft.act
        return VStack(spacing: 16) {
            if park {
                SzWhy(title: "Melyik pihenjen?", line: "A lánc tele van. Koppints arra, amelyiket egy időre pihenteted — bármikor visszakapcsolhatod.", hue: hue)
            }
            VStack(alignment: .leading, spacing: 0) {
                if editing {
                    // his habit stays in its place; only its words change
                    ForEach(Array(all.enumerated()), id: \.element.key) { i, h in
                        let me = h.defId == draft.editingDefId
                        bead(me ? mine : h.title, me ? newArt : h.art(szHue), state: me ? 3 : 0, last: i == all.count - 1)
                    }
                } else {
                    ForEach(habits) { h in
                        let resting = draft.parkDefId == h.defId
                        Button { if park { draft.parkDefId = resting ? nil : h.defId } } label: {
                            bead(h.title, h.art(szHue), state: resting ? 1 : 0, last: false)
                        }
                        .buttonStyle(.plain)
                        .disabled(!park)
                        .accessibilityLabel(resting ? "\(h.title), pihen" : h.title)
                        .accessibilityHint(park ? "koppints, ha ez pihenjen" : "")
                    }
                    bead(mine, newArt, state: 2, last: true)
                        .offset(y: landed || reduceMotion ? 0 : -40).opacity(landed || reduceMotion ? 1 : 0)
                        .scaleEffect(landed || reduceMotion ? 1 : 0.6, anchor: .leading)
                }
            }
            .padding(16).background { VKGlass() }
            .onAppear { withAnimation(.spring(duration: 0.7, bounce: 0.5).delay(0.35)) { landed = true } }
            if !editing {
                Button {
                    withAnimation(.spring(duration: 0.4, bounce: 0.5)) { vowed.toggle() }
                    if vowed { vowBurst += 1 }
                } label: {
                    HStack(spacing: 12) {
                        RTTick(color: hue, size: 32, filled: vowed).scaleEffect(vowed ? 1.1 : 1)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Vállalom").font(.headline).foregroundStyle(VK.ink)
                            Text(szHue == .morning ? "Holnap reggeltől a láncom része" : "Ma estétől a láncom része")
                                .font(.footnote).foregroundStyle(VK.ink2)
                        }
                        Spacer()
                    }
                    .padding(16)
                    .background {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(LinearGradient(colors: [hue.opacity(vowed ? 0.32 : 0.08), hue2.opacity(vowed ? 0.18 : 0.03)], startPoint: .leading, endPoint: .trailing))
                        RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(vowed ? hue : VK.hairline, lineWidth: vowed ? 2 : 1)
                    }
                    .overlay(alignment: .leading) { SzBurst(trigger: vowBurst, hue: hue).padding(.leading, 32) }
                }
                .buttonStyle(.plain).sensoryFeedback(.success, trigger: vowBurst)
                .accessibilityAddTraits(vowed ? [.isButton, .isSelected] : .isButton)
            }
            SzWhy(title: "Mi történik ezután?",
                  line: editing ? "A helye a láncban nem változik — a sorrendet a lánc szerkesztőjében állíthatod. A sorozatod és az eddigi pipáid megmaradnak." : "A Ma oldalon a \(habits.count - (park && draft.parkDefId != nil ? 1 : 0) + 1). helyen vár. Az első 5 pipa után megmutatom, mennyire megy már magától — és szólok, ha a horgony nem működik.",
                  hue: hue)
        }
    }

    /// state: 0 = in the chain, 1 = resting, 2 = the new one, 3 = the one being edited.
    private func bead(_ title: String, _ art: String, state: Int, last: Bool) -> some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                if !last { Rectangle().fill(state == 1 ? VK.track : hue.opacity(0.45)).frame(width: 3).offset(y: 26) }
                Circle().fill(state >= 2 ? AnyShapeStyle(LinearGradient(colors: [hue, hue2], startPoint: .top, endPoint: .bottom))
                                         : AnyShapeStyle(state == 1 ? VK.track : hue.opacity(0.18)))
                    .frame(width: 40, height: 40)
                    .shadow(color: state >= 2 ? hue.opacity(0.55) : .clear, radius: 10)
                VKGlossIcon(symbol: "circle", hue: hue, size: 11, art: art).frame(width: 26, height: 26)
                    .saturation(state == 1 ? 0 : 1).opacity(state == 1 ? 0.5 : 1)
            }
            .frame(width: 40, height: 52)
            Text(title).font(state >= 2 ? .headline : .subheadline).foregroundStyle(state == 1 ? VK.ink3 : VK.ink)
                .strikethrough(state == 1).multilineTextAlignment(.leading)
            Spacer()
            if state > 0 {
                Text(state == 1 ? "pihen" : state == 3 ? "ezt írod át" : "új").font(.caption.weight(.bold)).foregroundStyle(state == 1 ? VK.ink2 : VK.onHue)
                    .padding(.horizontal, 9).padding(.vertical, 4).background(Capsule().fill(state == 1 ? VK.track : hue))
            }
        }
        .contentShape(Rectangle())
    }
}

extension HabitDraft {
    /// A draft that edits an existing habit: opens at „Vállalom" with its fields.
    static func editing(_ h: SzHabitView, chainKey: String, chain: SzChainView? = nil) -> HabitDraft {
        var d = HabitDraft(chainKey: chainKey)
        d.step = 7; d.editingDefId = h.defId; d.act = h.title; d.celebration = h.celebration ?? ""
        if let k = h.anchorKey { d.anchor = .habit(k) } else if let a = h.anchorCopy, !a.isEmpty { d.anchor = .own(a) }
        else if let c = chain, let i = c.habits.firstIndex(of: h), i > 0 { d.anchor = .habit(c.habits[i - 1].key) }
        d.tick = h.derived ? .derived(h.metric) : .manual
        return d
    }
}
