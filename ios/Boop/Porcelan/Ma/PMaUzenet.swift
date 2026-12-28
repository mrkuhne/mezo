import SwiftUI
import BoopCore
import BoopDesign

// Atlas's messages of the day on Ma (`mezo-r36n9.574`): the look of each part of the day, and the sheet that holds the
// whole text, the day's other messages and the way back to earlier days.

extension DayMessage.Part {
    var word: String {
        switch self { case .morning: "Reggel"; case .midday: "Délben"; case .evening: "Este" }
    }
    /// The character's scene: stretching, a coffee, an evening cup.
    var scene: String {
        switch self { case .morning: "reggel"; case .midday: "kave"; case .evening: "este" }
    }
    var object: String { self == .evening ? "pc-obj-tegnap" : "pc-obj-reggel" }
    var fallback: String { self == .evening ? "sunset.fill" : "sun.max.fill" }
}

/// The whole message: ‹ day › on top, the part of the day under the scene, the text, and the round door into the chat.
struct PMaUzenetSheet: View {
    let messages: DayMessages
    /// The page's day in the brief's own words: what stands there while that day has no message.
    let brief: DayMessage
    /// `YYYY-MM-DD`, the live day.
    let today: String
    let onChat: () -> Void
    @State private var day: String
    @State private var part: DayMessage.Part?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    init(messages: DayMessages, brief: DayMessage, today: String, onChat: @escaping () -> Void) {
        self.messages = messages; self.brief = brief; self.today = today; self.onChat = onChat
        _day = State(initialValue: brief.date)
        #if DEBUG
        _part = State(initialValue: UserDefaults.standard.string(forKey: "pMaUzenetPart").flatMap { DayMessage.Part(rawValue: $0) })
        #endif
    }

    private var list: [DayMessage] { messages.messages(on: day) }
    private var shown: DayMessage? { list.first { $0.part == part } ?? list.last ?? (day == brief.date ? brief : nil) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 8) {
                    if messages.isEmpty { PCAtlasMark(size: 30) } else { dayStepper }
                    Spacer(minLength: 0)
                    PCRoundButton("xmark", label: "Bezárom", size: 40) { dismiss() }
                }
                if let shown {
                    PCSceneCard(hue: .recovery, scene: shown.part.scene, object: shown.part.object, fallback: shown.part.fallback,
                                height: 168, zoom: 1.2) {
                        Text(shown.title).font(PCFont.display(25, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    }
                    if list.count > 1 { parts(shown.part) }
                    ForEach(Array(shown.body.enumerated()), id: \.offset) { _, t in
                        Text(t).font(.body).foregroundStyle(PC.ink).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
                    }
                    if shown.body.isEmpty { waitingLine }
                    HStack {
                        Spacer(minLength: 0)
                        PCRoundButton("bubble.left.and.text.bubble.right.fill", label: "Beszéljük meg", filled: true, size: 56,
                                      action: onChat)
                    }
                    .padding(.top, 4)
                } else {
                    waitingLine
                }
            }
            .padding(.horizontal, PC.margin).padding(.top, 22).padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .background { PCGround() }
        .environment(\.pcSkin, .ma)
    }

    private var waitingLine: some View {
        Text("Még gyűjtöm a mai képet.").font(.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - ‹ day ›

    private var dayStepper: some View {
        let before = messages.day(before: day), after = messages.day(after: day, today: today)
        return HStack(spacing: 6) {
            PCRoundButton("chevron.left", label: "Korábbi nap üzenetei", size: 40) { go(before) }
                .disabled(before == nil).opacity(before == nil ? 0.35 : 1)
            Text(Self.dayWord(day, today: today)).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                .lineLimit(1).minimumScaleFactor(0.8).frame(minWidth: 92)
                .accessibilityLabel("Atlas üzenetei, \(Self.dayWord(day, today: today))")
            PCRoundButton("chevron.right", label: "Későbbi nap üzenetei", size: 40) { go(after) }
                .disabled(after == nil).opacity(after == nil ? 0.35 : 1)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func go(_ to: String?) {
        guard let to else { return }
        part = nil
        day = to
    }

    /// „Ma", „Tegnap", then the short date.
    static func dayWord(_ day: String, today: String) -> String {
        let label = NaploDate.label(day, today: today, calendar: .current)
        if label.hasPrefix("Ma · ") { return "Ma" }
        if label.hasPrefix("Tegnap · ") { return "Tegnap" }
        return label.components(separatedBy: " · ").last ?? label
    }

    // MARK: - Reggel · Délben · Este

    private func parts(_ on: DayMessage.Part) -> some View {
        let layout = typeSize >= .accessibility3 ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
        return layout { ForEach(list) { m in key(m.part, on: m.part == on) } }
            .padding(5)
            .background { PCRaised(radius: 25) }
            .sensoryFeedback(.selection, trigger: on)
    }

    private func key(_ p: DayMessage.Part, on: Bool) -> some View {
        Button { part = p } label: {
            Text(p.word).font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(on ? PCHue.recovery.text : PC.ink2).lineLimit(1).minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background { if on { PCPressed(radius: 20, tint: .recovery) } }
                .contentShape(Capsule())
        }
        .buttonStyle(PCPress(tick: false))
        .accessibilityLabel("\(p.word) írt üzenet")
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}

#if DEBUG
/// The look's sample texts (invented person and numbers): `-previewUzenet nincs|reggel|del|este`.
enum PMaUzenetPreview {
    static var messages: DayMessages? {
        guard let state = UserDefaults.standard.string(forKey: "previewUzenet") else { return nil }
        let today = evadToday(BoopClock.now(), calendar: .current)
        func back(_ n: Int) -> String {
            evadToday(Calendar.current.date(byAdding: .day, value: -n, to: BoopClock.now()) ?? BoopClock.now(), calendar: .current)
        }
        let count = ["nincs": 0, "reggel": 1, "del": 2, "este": 3][state] ?? 3
        let earlier = [
            DayMessage(date: back(1), part: .morning, title: "Pihenőnap, nyugodt kezdés", body: [
                "Ma nincs edzés a tervedben, és hét órát aludtál. Nincs mit behoznod, a nap mehet a saját tempójában.",
                "Ha délután lesz fél órád, egy séta jól jön a holnapi edzés előtt."]),
            DayMessage(date: back(1), part: .evening, title: "Séta a hidegben, korai este", body: [
                "Lett a sétából 45 perc, pedig reggel még csak talán volt. Estére azt írtad, hogy ellazultál.",
                "Holnap váll- és hátedzés jön. Mi segítene ma, hogy fél tizenegykor már ágyban legyél?"]),
            DayMessage(date: back(4), part: .midday, title: "Fél nap, két találkozó", body: [
                "A délelőttöd tele volt, az ebéd viszont időben megvolt. Délután négyig nincs programod, az a legjobb idő egy kis mozgásra."]),
        ]
        return DayMessages(earlier + Array(todays(today).prefix(count)))
    }

    private static func todays(_ d: String) -> [DayMessage] {
        [
            DayMessage(date: d, part: .morning, title: "Rövid éjszaka, könnyebb nap",
                       lead: "Hat és fél órát aludtál, ezért az edzést vedd lazábbra.", body: [
                "Hat és fél órát aludtál, egy órával kevesebbet, mint tegnap, és kétszer ébredtél fel. A pulzusod közben a szokásos szinten maradt, tehát csak kevesebb pihenést kaptál. Ilyen éjszaka után nálad általában délután jön a mélypont, nem reggel.",
                "Mára váll- és hátedzés van a tervben. A húzásokat érdemes a múlt heti súllyal hagyni: két hete egy hasonló éjszaka után ugyanígy tettél, és a következő edzésen már könnyebben ment. Az ebédet próbáld fél kettő előtt megenni, mert a délutáni megbeszéléseid között nem lesz rá időd. Ha este tíz körül le tudod tenni a telefont, a holnapi nap már rendes alvással indulhat."]),
            DayMessage(date: d, part: .midday, title: "Több energia, mint amit vártam",
                       lead: "Délután öttől van időd az edzésre, addig egyél még egyszer.", body: [
                "A reggelid 38 gramm fehérjét adott, és a déli bejelentkezésednél hetes energiát írtál. Ez több, mint amit a rövid éjszaka után vártam.",
                "A naptárad ötig tele van, utána szabad vagy. Az edzés előtt nagyjából két órával egyél még valamit, mert az ebéd és az este hat között sok idő telne el. Ha mégis elfáradnál, a két utolsó gyakorlat nyugodtan elmaradhat."]),
            DayMessage(date: d, part: .evening, title: "Meglett az edzés, jöhet a pihenés",
                       lead: "Ma számít a korai lefekvés, holnap nyolckor kezdesz.", body: [
                "Megcsináltad a váll- és hátedzést, 62 perc lett, és a húzásoknál a múlt heti súlynál maradtál. A végén azt írtad: „jobban ment, mint gondoltam”.",
                "Holnap nyolckor már megbeszélésed van, edzés viszont nincs. Ha tizenegy előtt elalszol, meglehet a hét és fél óra.",
                "Mi vinné el ma legkönnyebben az estédet, és hogyan tudnád megelőzni?"]),
        ]
    }
}
#endif
