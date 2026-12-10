#if DEBUG
import SwiftUI
import BoopDesign

// THROWAWAY SPIKE round 3 (mezo-r36n9.319) — the full-screen fact card (source, date, certainty, where it was used,
// evidence, confirm + three actions) and the quick review that confirms facts heard only once. Invented data.
// Launch: `-previewTudas kartya|kartyaUj|atnezes|atnezesKesz`.

private struct KUse: Identifiable { let id = UUID(); let art: String; let label: String; let count: Int }
private struct KFact: Identifiable {
    let id = UUID(); let text: String; let source: String; let sourceArt: String; let date: String
    let confirmed: Int; let uses: [KUse]; let last: String; let quotes: [(String, String)]
    var total: Int { uses.reduce(0) { $0 + $1.count } }
    var certainty: (word: String, dots: Int) {
        confirmed >= 3 || source == "te írtad" ? ("erős", 3) : confirmed >= 1 ? ("megerősödött", 2) : ("egyszer hallottam", 1)
    }
}

private enum K {
    static let hue = VKHue.terheles
    static let facts: [KFact] = [
        KFact(text: "A bal térded hosszú futás után fáj, ezért 8 km fölé nem mész.", source: "beszélgetésből", sourceArt: "ikon-chat",
              date: "nov. 3.", confirmed: 4,
              uses: [KUse(art: "ikon-morning", label: "reggeli üzenet", count: 9), KUse(art: "ikon-chat", label: "beszélgetés", count: 3),
                     KUse(art: "ikon-journal", label: "heti összefoglaló", count: 2)],
              last: "tegnap", quotes: [("nov. 3. · beszélgetés", "„Megint fáj a térdem a 10 km után, inkább maradok 8 alatt.”"),
                                       ("nov. 17. · napló", "„Rövid futás, a térd most nem jelzett.”")]),
        KFact(text: "Lépcsőzés után jegeled a térded.", source: "beszélgetésből", sourceArt: "ikon-chat", date: "okt. 21.", confirmed: 0,
              uses: [], last: "", quotes: [("okt. 21. · beszélgetés", "„Lépcső után mindig jegelek egy kicsit.”")]),
        KFact(text: "Guggolásnál térdszalagot használsz.", source: "heti átnézésből", sourceArt: "ikon-journal", date: "okt. 13.", confirmed: 1,
              uses: [KUse(art: "ikon-trend", label: "háttérelemzés", count: 2)], last: "nov. 30.", quotes: []),
    ]
    static let review: [KFact] = facts + facts.prefix(2)
}

struct TudasKartyaRoot: View {
    let state: String
    var body: some View {
        Group {
            if state.hasPrefix("atnezes") { KReview(done: state == "atnezesKesz") }
            else { KDeck(start: state == "kartyaUj" ? 1 : 0) }
        }
        .vkScheme()
    }
}

// MARK: - Full-screen deck

private struct KDeck: View {
    let start: Int
    @State private var page: Int?
    var body: some View {
        ZStack(alignment: .top) {
            VK.ground.ignoresSafeArea()
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(Array(K.facts.enumerated()), id: \.offset) { i, f in
                        KCardPage(fact: f, index: i, count: K.facts.count).containerRelativeFrame(.horizontal).id(i)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $page)
            .scrollIndicators(.hidden)
            .ignoresSafeArea(edges: .top)
            HStack {
                VKCloseButton(symbol: "chevron.down", label: "Bezárom") {}
                Spacer()
                HStack(spacing: 6) {
                    ForEach(0..<K.facts.count, id: \.self) { i in
                        Capsule().fill(i == (page ?? start) ? Color.white : Color.white.opacity(0.4))
                            .frame(width: i == (page ?? start) ? 18 : 6, height: 6)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 10).background(Capsule().fill(.black.opacity(0.18)))
            }
            .padding(.horizontal, 16).padding(.top, 8)
        }
        .onAppear { page = start }
    }
}

private struct KCardPage: View {
    let fact: KFact
    let index: Int
    let count: Int
    @State private var confirmedNow = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // The coloured head with the drawn picture.
                ZStack(alignment: .bottomLeading) {
                    LinearGradient(colors: [K.hue.strong, K.hue.strong.opacity(0.75), K.hue.strong.opacity(0.0)],
                                   startPoint: .top, endPoint: .bottom)
                    Circle().fill(.white.opacity(0.16)).frame(width: 260).offset(x: 190, y: -150)
                    Circle().fill(.white.opacity(0.10)).frame(width: 140).offset(x: -40, y: -40)
                    VKGlossIcon(symbol: "circle", hue: .white, size: 110, art: "ikon-hike")
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(.top, 90).padding(.trailing, 26)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("TÉRD · \(index + 1) / \(count)").font(.caption.weight(.heavy)).tracking(1.2).foregroundStyle(.white.opacity(0.85))
                        Text(fact.text).font(.title.weight(.bold)).foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 22).padding(.bottom, 8)
                }
                .frame(height: 380)

                // Source · date · certainty.
                HStack(spacing: 8) {
                    chip(art: fact.sourceArt, text: fact.source)
                    chip(symbol: "calendar", text: fact.date)
                }
                .padding(.horizontal, 20)
                certaintyCard.padding(.horizontal, 16)
                usageCard.padding(.horizontal, 16)
                if !fact.quotes.isEmpty { evidenceCard.padding(.horizontal, 16) }
                actions.padding(.horizontal, 16).padding(.bottom, 40)
            }
        }
        .scrollIndicators(.hidden)
        .ignoresSafeArea(edges: .top)
    }

    private func chip(art: String? = nil, symbol: String? = nil, text: String) -> some View {
        HStack(spacing: 6) {
            if let art { VKGlossIcon(symbol: "circle", hue: VK.ink, size: 16, art: art) }
            if let symbol { Image(systemName: symbol).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2) }
            Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(Capsule().fill(VK.track))
    }

    private var certaintyCard: some View {
        let c = confirmedNow ? ("erős", 3) : fact.certainty
        let n = fact.confirmed + (confirmedNow ? 1 : 0)
        return VKTintCard(hue: K.hue.strong, padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    HStack(spacing: 4) {
                        ForEach(0..<3, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 3).fill(i < c.1 ? K.hue.strong : VK.track).frame(width: 22, height: 10)
                        }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(c.0.prefix(1).uppercased() + c.0.dropFirst()).font(.headline).foregroundStyle(VK.ink)
                        Text(n == 0 ? "Még egyszer sem erősítetted meg" : "\(n)× megerősítve\(confirmedNow ? " · ma te is" : "")")
                            .font(.subheadline).foregroundStyle(VK.ink2)
                    }
                    Spacer()
                }
                Button { withAnimation(.spring) { confirmedNow = true } } label: {
                    HStack(spacing: 8) {
                        Image(systemName: confirmedNow ? "checkmark.circle.fill" : "hand.thumbsup.fill")
                        Text(confirmedNow ? "Megerősítetted" : "Igaz, megerősítem")
                    }
                    .font(.headline).foregroundStyle(confirmedNow ? VK.ink : VK.ground)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(Capsule().fill(confirmedNow ? VK.track : Color.white.opacity(0.95)))
                }
                .buttonStyle(.plain).disabled(confirmedNow)
            }
        }
    }

    private var usageCard: some View {
        VKCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(fact.total == 0 ? "Az elmúlt hónapban nem használtam" : "Az elmúlt hónapban \(fact.total)-szor használtam")
                        .font(.headline).foregroundStyle(VK.ink)
                    Spacer()
                }
                if fact.total == 0 {
                    Text("Megvan, de még egyik üzenetemhez sem kellett. Ha már nem igaz, nyugodtan felejtsd el.")
                        .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                } else {
                    ForEach(fact.uses) { u in
                        HStack(spacing: 10) {
                            VKGlossIcon(symbol: "circle", hue: K.hue.strong, size: 22, art: u.art).frame(width: 30)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(u.label).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                                    Spacer()
                                    Text("\(u.count)").font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(VK.ink)
                                }
                                GeometryReader { g in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(VK.track)
                                        Capsule().fill(LinearGradient(colors: [K.hue.strong, K.hue.light], startPoint: .leading, endPoint: .trailing))
                                            .frame(width: g.size.width * CGFloat(u.count) / CGFloat(max(fact.total, 1)))
                                    }
                                }
                                .frame(height: 8)
                            }
                        }
                    }
                    Text("utoljára: \(fact.last)").font(.caption.weight(.semibold)).foregroundStyle(VK.ink3)
                }
            }
        }
    }

    private var evidenceCard: some View {
        VKCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    VKGlossIcon(symbol: "circle", hue: VK.ink, size: 20, art: "ikon-search")
                    Text("Honnan tudom").font(.headline).foregroundStyle(VK.ink)
                }
                ForEach(Array(fact.quotes.enumerated()), id: \.offset) { _, q in
                    HStack(alignment: .top, spacing: 10) {
                        RoundedRectangle(cornerRadius: 2).fill(K.hue.strong).frame(width: 3)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(q.0).font(.caption.weight(.semibold)).foregroundStyle(VK.ink3)
                            Text(q.1).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
    }

    private var actions: some View {
        HStack(spacing: 12) {
            action("pencil", "Javítom", VK.fat)
            action("pause.fill", "Most ne\nhasználd", VK.alvas)
            action("trash.fill", "Felejtsd el", VK.worse)
        }
    }

    private func action(_ symbol: String, _ title: String, _ hue: Color) -> some View {
        Button {} label: {
            VStack(spacing: 8) {
                Image(systemName: symbol).font(.title3.weight(.semibold)).foregroundStyle(.white)
                    .frame(width: 54, height: 54)
                    .background(Circle().fill(LinearGradient(colors: [hue, hue.opacity(0.7)], startPoint: .top, endPoint: .bottom)))
                    .shadow(color: hue.opacity(0.45), radius: 10, y: 6)
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(VK.ink).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 14)
            .background(VKCardBackground(radius: 22))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Quick review (confirm facts heard only once)

private struct KReview: View {
    let done: Bool
    @State private var index = 0
    @State private var drag: CGSize = .zero
    @State private var yes = 0
    var finished: Bool { done || index >= K.review.count }
    var body: some View {
        ZStack {
            VK.ground.ignoresSafeArea()
            LinearGradient(colors: [VK.alvas.opacity(0.55), VK.ground], startPoint: .top, endPoint: .center).ignoresSafeArea()
            VStack(spacing: 18) {
                HStack {
                    VKCloseButton(symbol: "xmark", label: "Bezárom") {}
                    Spacer()
                    Text(finished ? "Kész" : "\(index + 1) / \(K.review.count)").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink2)
                    Spacer()
                    Color.clear.frame(width: 44, height: 44)
                }
                .padding(.horizontal, 16).padding(.top, 8)
                if finished { doneView } else {
                    VStack(spacing: 6) {
                        Text("Igaz még?").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
                        Text("Ezeket csak egyszer hallottam. Húzd jobbra, ha igaz, balra, ha már nem.")
                            .font(.subheadline).foregroundStyle(VK.ink2).multilineTextAlignment(.center).padding(.horizontal, 30)
                    }
                    ZStack {
                        ForEach(Array(K.review.enumerated().reversed()), id: \.offset) { i, f in
                            if i >= index && i < index + 3 {
                                reviewCard(f, depth: i - index)
                            }
                        }
                    }
                    .frame(height: 400).padding(.horizontal, 24)
                    HStack(spacing: 40) {
                        roundButton("xmark", "Már nem igaz", VK.worse) { next(false) }
                        roundButton("checkmark", "Igaz", VK.better) { next(true) }
                    }
                }
                Spacer()
            }
        }
    }

    private func reviewCard(_ f: KFact, depth: Int) -> some View {
        let top = depth == 0
        return ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 30).fill(VK.ground)
            RoundedRectangle(cornerRadius: 30).fill(LinearGradient(colors: [K.hue.strong, K.hue.strong.opacity(0.6)], startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle().fill(.white.opacity(0.15)).frame(width: 220).offset(x: 160, y: -150)
            VKGlossIcon(symbol: "circle", hue: .white, size: 90, art: "ikon-hike")
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).padding(24)
            VStack(alignment: .leading, spacing: 10) {
                Text("TÉRD").font(.caption.weight(.heavy)).tracking(1.2).foregroundStyle(.white.opacity(0.85))
                Text(f.text).font(.title2.weight(.bold)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                Text("\(f.source) · \(f.date)").font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
            }
            .padding(24)
            if top && abs(drag.width) > 30 {
                Text(drag.width > 0 ? "IGAZ" : "MÁR NEM").font(.title.weight(.heavy)).foregroundStyle(.white)
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 12).fill(drag.width > 0 ? VK.better : VK.worse))
                    .rotationEffect(.degrees(drag.width > 0 ? -12 : 12))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: drag.width > 0 ? .topLeading : .topTrailing).padding(24)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 30)).shadow(color: .black.opacity(0.3), radius: 18, y: 12)
        .scaleEffect(1 - CGFloat(depth) * 0.05).offset(y: CGFloat(depth) * 14)
        .offset(x: top ? drag.width : 0).rotationEffect(.degrees(top ? Double(drag.width / 20) : 0))
        .gesture(top ? DragGesture().onChanged { drag = $0.translation }.onEnded { v in
            if abs(v.translation.width) > 110 { next(v.translation.width > 0) } else { withAnimation(.spring) { drag = .zero } }
        } : nil)
    }

    private func next(_ isTrue: Bool) {
        withAnimation(.spring(duration: 0.35)) { if isTrue { yes += 1 }; index += 1; drag = .zero }
    }

    private func roundButton(_ symbol: String, _ title: String, _ hue: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: symbol).font(.title.weight(.bold)).foregroundStyle(.white)
                    .frame(width: 72, height: 72).background(Circle().fill(hue)).shadow(color: hue.opacity(0.5), radius: 12, y: 6)
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
            }
        }
        .buttonStyle(.plain)
    }

    private var doneView: some View {
        VStack(spacing: 16) {
            VKBoopFace(size: 110).padding(.top, 60)
            Text("Köszönöm!").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
            Text(done ? "4 dolgot megerősítettél, 1-et kijavítunk." : "\(yes) dolgot megerősítettél.")
                .font(.title3).foregroundStyle(VK.ink2)
            Text("Amit megerősítesz, abban biztosabb vagyok, és többször használom.")
                .font(.subheadline).foregroundStyle(VK.ink3).multilineTextAlignment(.center).padding(.horizontal, 40)
            VKButton("Vissza az oldalra") {}.padding(.horizontal, 24).padding(.top, 10)
        }
    }
}
#endif
