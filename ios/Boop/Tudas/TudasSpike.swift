#if DEBUG
import SwiftUI
import BoopDesign

// THROWAWAY SPIKE (mezo-r36n9.319) — „Mit tud rólam Boop” on invented data, for the owner's look OK only.
// Launch: `-previewTudas page|topic|fact|evidence|forget|person|empty|paused|light`.

private struct SFact: Identifiable, Hashable { let id = UUID(); let text: String; let source: String; let date: String; var muted = false }
private struct STopic: Identifiable { let id: String; let name: String; let art: String; let hue: VKHue; let facts: [SFact] }
private struct SPerson: Identifiable { let id = UUID(); let initial: String; let name: String; let rel: String; let facts: [String] }

private enum SpikeData {
    static let topics: [STopic] = [
        STopic(id: "health", name: "Egészség", art: "ikon-heart-rate", hue: .regeneracio, facts: [
            SFact(text: "Reggelente érzékeny a gyomrod, ezért 9 előtt nem eszel sokat.", source: "beszélgetésből", date: "nov. 18."),
            SFact(text: "A bal térded hosszú futás után fáj, ezért 8 km fölé nem mész.", source: "beszélgetésből", date: "nov. 3."),
            SFact(text: "Kevés alvás után délután elfáradsz, és ilyenkor több édességet kívánsz.", source: "egy észrevételből", date: "okt. 27."),
            SFact(text: "Laktózérzékeny vagy, a tejet növényire cseréled.", source: "te írtad", date: "szept. 30."),
            SFact(text: "A kávét délután 2 után már nem iszod, mert rontja az alvásodat.", source: "heti átnézésből", date: "okt. 13."),
            SFact(text: "Tavasszal pollenallergiád van.", source: "egy kérdésre válaszoltad", date: "szept. 22.", muted: true),
        ]),
        STopic(id: "train", name: "Edzés", art: "edzes-dumbbell", hue: .terheles, facts: [
            SFact(text: "Hetente háromszor edzel konditeremben, hétfőn, szerdán és pénteken.", source: "beszélgetésből", date: "nov. 20."),
            SFact(text: "A guggolás a kedvenc gyakorlatod.", source: "beszélgetésből", date: "nov. 1."),
            SFact(text: "Hétvégén szívesen kirándulsz.", source: "heti átnézésből", date: "okt. 20."),
        ]),
        STopic(id: "fuel", name: "Étkezés", art: "meal-main", hue: .kaja, facts: [
            SFact(text: "Napi 140 g fehérjét célzol meg.", source: "te írtad", date: "nov. 10."),
            SFact(text: "Hétköznap ebédre általában előre főzött ételt viszel.", source: "beszélgetésből", date: "okt. 29."),
        ]),
        STopic(id: "life", name: "Életmód", art: "ikon-morning", hue: .alvas, facts: [
            SFact(text: "Korán kelő vagy, hétköznap 6:15-kor kelsz.", source: "beszélgetésből", date: "nov. 15."),
            SFact(text: "Este olvasással vezeted le a napot.", source: "beszélgetésből", date: "nov. 2."),
            SFact(text: "Otthonról dolgozol keddenként és csütörtökönként.", source: "te írtad", date: "okt. 8."),
        ]),
    ]
    static let people: [SPerson] = [
        SPerson(initial: "A", name: "Anna", rel: "párod", facts: ["Vegetáriánus.", "Szombatonként együtt főztök.", "Tavasszal félmaratont fut."]),
        SPerson(initial: "B", name: "Bence", rel: "barátod", facts: ["Vele jársz kirándulni.", "Ő ajánlotta a konditermet."]),
        SPerson(initial: "É", name: "Éva", rel: "édesanyád", facts: ["Vasárnap hívod.", "Cukorbeteg."]),
        SPerson(initial: "G", name: "Gergő", rel: "edződ", facts: ["Kéthetente nézi át a terved."]),
    ]
    static let portrait = "Korán kelő vagy, aki hetente háromszor edz, és a guggolást szereti a legjobban. Figyelsz a fehérjére, a térdedet kíméled, és ha keveset alszol, délutánra elfáradsz. Anna a párod, Bencével jársz kirándulni, és vasárnap felhívod anyukádat."
}

struct TudasSpikeRoot: View {
    let state: String
    @State private var topic: STopic?
    @State private var person: SPerson?
    @State private var fact: SFact?
    @State private var showEvidence = false
    @State private var toast: String?
    @State private var paused = false

    var body: some View {
        ZStack {
            if state == "empty" { SpikeEmpty() }
            else { SpikePage(paused: $paused, openTopic: { topic = $0 }, openPerson: { person = $0 }) }
            if let topic {
                SpikeTopic(topic: topic, onBack: { self.topic = nil }, openFact: { fact = $0 })
                    .transition(.move(edge: .trailing))
            }
            if let person {
                SpikePerson(person: person, onBack: { self.person = nil }).transition(.move(edge: .trailing))
            }
        }
        .sheet(item: $fact) { f in
            SpikeFactSheet(fact: f, showEvidence: $showEvidence, onForget: { fact = nil; toast = "Elfelejtettem." })
                .presentationDetents([.medium, .large]).presentationBackground(VK.ground)
        }
        .vkToast($toast, action: "Visszavonom") {}
        .onAppear {
            let t = SpikeData.topics[0]
            switch state {
            case "topic": topic = t
            case "fact": topic = t; fact = t.facts[0]
            case "evidence": topic = t; fact = t.facts[0]; showEvidence = true
            case "forget": topic = t; toast = "Elfelejtettem."
            case "person": person = SpikeData.people[0]
            case "paused": paused = true
            default: break
            }
        }
        .vkScheme()
    }
}

private struct SpikeHead: View {
    let title: String
    let onBack: () -> Void
    var body: some View {
        HStack {
            VKCloseButton(symbol: "chevron.left", label: "Vissza", action: onBack)
            Spacer()
            Text(title).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink2)
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 16).padding(.top, 8)
    }
}

private struct SpikePage: View {
    @Binding var paused: Bool
    let openTopic: (STopic) -> Void
    let openPerson: (SPerson) -> Void
    var body: some View {
        ScrollView {
            VStack(spacing: VK.gap) {
                VStack(spacing: 0) {
                    SpikeHead(title: "Mit tud rólam Boop", onBack: {})
                    VStack(spacing: 14) {
                        VKBoopFace(size: 76)
                        Text("Így ismerlek").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                        Text(SpikeData.portrait).font(.body).foregroundStyle(VK.ink).multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("14 dolog · 4 ember · frissítve ma reggel").font(.footnote.weight(.medium)).foregroundStyle(VK.ink2)
                    }
                    .padding(.horizontal, 24).padding(.top, 18).padding(.bottom, 30)
                }
                .frame(maxWidth: .infinity)
                .background { VKHeroPanel(tone: .alvas) }

                if paused { SpikePausedStrip(paused: $paused).padding(.horizontal, 16) }

                VStack(alignment: .leading, spacing: 12) {
                    VKEyebrow("Amit tudok rólad", VK.ink2)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach(SpikeData.topics) { t in
                            Button { openTopic(t) } label: { SpikeTopicCard(topic: t) }.buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 16)

                VStack(alignment: .leading, spacing: 12) {
                    VKEyebrow("Akikről meséltél", VK.ink2).padding(.horizontal, 16)
                    VKSceneCarousel(items: SpikeData.people, widthFraction: 0.46, height: 150) { p in
                        Button { openPerson(p) } label: { SpikePersonCard(person: p) }.buttonStyle(.plain)
                    }
                }

                SpikePauseRow(paused: $paused).padding(.horizontal, 16)
                Text("Itt csak az látszik, amit Boop biztosan tud. Amit még csak sejt, azt a beszélgetésben vagy a heti átnézésben kérdezi meg.")
                    .font(.footnote).foregroundStyle(VK.ink3).padding(.horizontal, 24).padding(.bottom, 60)
            }
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
    }
}

private struct SpikeTopicCard: View {
    let topic: STopic
    var used: Int { topic.facts.filter { !$0.muted }.count }
    var body: some View {
        VKTintCard(hue: topic.hue.strong, padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VKGlossIcon(symbol: "circle", hue: topic.hue.strong, size: 22, art: topic.art)
                    Spacer()
                    ZStack {
                        VKRing(spec: VKRingSpec(value: Double(used) / Double(topic.facts.count), hue: topic.hue), size: 40, stroke: 5, sweeps: false)
                        Text("\(topic.facts.count)").font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(VK.ink)
                    }
                }
                Text(topic.name).font(.headline).foregroundStyle(VK.ink)
                Text(topic.facts[0].text).font(.caption).foregroundStyle(VK.ink2).lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(topic.name), \(topic.facts.count) dolog, ebből \(used) használatban")
        .accessibilityAddTraits(.isButton)
    }
}

private struct SpikePersonCard: View {
    let person: SPerson
    var body: some View {
        VKCard(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(person.initial).font(.title2.weight(.bold)).foregroundStyle(VK.onHue)
                    .frame(width: 44, height: 44).background(Circle().fill(VK.alvas2))
                Text(person.name).font(.headline).foregroundStyle(VK.ink)
                Text("\(person.rel) · \(person.facts.count) dolog").font(.caption).foregroundStyle(VK.ink2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

private struct SpikePauseRow: View {
    @Binding var paused: Bool
    var body: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 8) {
                Toggle(isOn: $paused) {
                    Text("Most ne tanulj").font(.headline).foregroundStyle(VK.ink)
                }
                .tint(VK.alvas)
                Text(paused
                     ? "Szünetel a tanulás holnap 7:00-ig. Amit tudok, azt továbbra is használom."
                     : "Ha bekapcsolod, magamtól semmit nem jegyzek meg — és abból, amit közben mondasz vagy írsz, később sem tanulok.")
                    .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct SpikePausedStrip: View {
    @Binding var paused: Bool
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "pause.circle.fill").foregroundStyle(VK.alvas2).accessibilityHidden(true)
            Text("Szünetel a tanulás · eddig: holnap 7:00").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
            Spacer()
            Button("Újra tanulhatsz") { paused = false }.font(.subheadline.weight(.bold)).foregroundStyle(VK.alvas2)
        }
        .padding(14).background(VKCardBackground(radius: 18))
    }
}

private struct SpikeTopic: View {
    let topic: STopic
    let onBack: () -> Void
    let openFact: (SFact) -> Void
    var active: [SFact] { topic.facts.filter { !$0.muted } }
    var muted: [SFact] { topic.facts.filter { $0.muted } }
    var body: some View {
        ScrollView {
            VStack(spacing: VK.gap) {
                VStack(spacing: 0) {
                    SpikeHead(title: "Mit tud rólam Boop", onBack: onBack)
                    HStack(spacing: 16) {
                        ZStack {
                            VKRing(spec: VKRingSpec(value: Double(active.count) / Double(topic.facts.count), hue: topic.hue), size: 84, stroke: 9)
                            VKGlossIcon(symbol: "circle", hue: topic.hue.strong, size: 30, art: topic.art)
                        }
                        .frame(width: 124, height: 124)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(topic.name).font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                            Text("\(topic.facts.count) dolog · \(active.count) használatban").font(.subheadline).foregroundStyle(VK.ink2)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 24).padding(.top, 16).padding(.bottom, 26)
                }
                .background { VKHeroPanel(tone: topic.id == "train" ? .terheles : topic.id == "fuel" ? .kaja : topic.id == "life" ? .alvas : .regeneracio) }

                VStack(spacing: 10) {
                    ForEach(active) { f in SpikeFactRow(fact: f, hue: topic.hue.strong) { openFact(f) } }
                }
                .padding(.horizontal, 16)
                if !muted.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        VKEyebrow("Most nem használom (\(muted.count))", VK.ink3)
                        ForEach(muted) { f in SpikeFactRow(fact: f, hue: VKHue.neutral.strong) { openFact(f) }.opacity(0.6) }
                    }
                    .padding(.horizontal, 16)
                }
                Color.clear.frame(height: 60)
            }
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
    }
}

private struct SpikeFactRow: View {
    let fact: SFact
    let hue: Color
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                RoundedRectangle(cornerRadius: 2).fill(hue).frame(width: 4).padding(.vertical, 2)
                VStack(alignment: .leading, spacing: 6) {
                    Text(fact.text).font(.body).foregroundStyle(VK.ink).multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(fact.source) · \(fact.date)").font(.caption).foregroundStyle(VK.ink3)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(VK.ink3).padding(.top, 4)
            }
            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(VKCardBackground(radius: 18))
        }
        .buttonStyle(.plain)
    }
}

private struct SpikeFactSheet: View {
    let fact: SFact
    @Binding var showEvidence: Bool
    let onForget: () -> Void
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(fact.text).font(.title3.weight(.semibold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 24)
                Text("\(fact.source) · \(fact.date)").font(.subheadline).foregroundStyle(VK.ink2)
                if showEvidence {
                    VKCard(padding: 14) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Honnan tudom").font(.headline).foregroundStyle(VK.ink)
                            evidence(day: "nov. 18. · beszélgetés", quote: "„Reggel nem bírok enni, a gyomrom csak 9 után áll helyre.”")
                            evidence(day: "nov. 12. · napló", quote: "„Megint kihagytam a reggelit, de délre jól voltam.”")
                        }
                    }
                }
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        VKButton("Javítom", primary: false, icon: "pencil") {}
                        VKButton("Honnan tudod", primary: false, icon: "questionmark.circle") { withAnimation { showEvidence.toggle() } }
                    }
                    HStack(spacing: 10) {
                        VKButton(fact.muted ? "Használd újra" : "Most ne használd", primary: false, icon: fact.muted ? "play.circle" : "pause.circle") {}
                        VKButton("Felejtsd el", primary: false, icon: "trash", action: onForget)
                    }
                }
                .padding(.top, 6)
            }
            .padding(.horizontal, 20).padding(.bottom, 30)
        }
        .vkScheme()
    }
    private func evidence(day: String, quote: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(day).font(.caption.weight(.semibold)).foregroundStyle(VK.ink3)
            Text(quote).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct SpikePerson: View {
    let person: SPerson
    let onBack: () -> Void
    var body: some View {
        ScrollView {
            VStack(spacing: VK.gap) {
                VStack(spacing: 0) {
                    SpikeHead(title: "Akikről meséltél", onBack: onBack)
                    VStack(spacing: 10) {
                        Text(person.initial).font(.largeTitle.weight(.bold)).foregroundStyle(VK.onHue)
                            .frame(width: 84, height: 84).background(Circle().fill(VK.alvas2))
                        Text(person.name).font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                        Text(person.rel).font(.subheadline).foregroundStyle(VK.ink2)
                    }
                    .padding(.top, 16).padding(.bottom, 26)
                }
                .frame(maxWidth: .infinity)
                .background { VKHeroPanel(tone: .alvas) }
                VStack(alignment: .leading, spacing: 10) {
                    VKEyebrow("Amit tudok róla", VK.ink2)
                    ForEach(person.facts, id: \.self) { f in
                        SpikeFactRow(fact: SFact(text: f, source: "beszélgetésből", date: "nov."), hue: VK.alvas2) {}
                    }
                }
                .padding(.horizontal, 16)
                Color.clear.frame(height: 60)
            }
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
    }
}

private struct SpikeEmpty: View {
    var body: some View {
        VKScreen(tone: .alvas, onBack: {}) {
            VStack(spacing: 16) {
                VKBoopFace(size: 96).padding(.top, 120)
                Text("Még keveset tudok rólad").font(.title.weight(.bold)).foregroundStyle(VK.ink).multilineTextAlignment(.center)
                Text("Amit beszélgetés közben elmondasz, azt itt látod majd témák szerint, és bármikor kijavíthatod.")
                    .font(.body).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                VKButton("Mesélj magadról", icon: "bubble.left.fill") {}.padding(.top, 8)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
#endif
