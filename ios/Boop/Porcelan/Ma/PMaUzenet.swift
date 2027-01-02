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
    let store: DayMessageStore
    /// The day the page stands on: a stop of the way back even without a message.
    let opened: String
    /// The brief's own words of the days the page knows: what stands there while a day has no message.
    let briefs: [DayMessage]
    /// The reviews of finished days: a past day opens on its own, the messages stand beside it.
    let reviews: DayReviewStore?
    /// `YYYY-MM-DD`, the live day.
    let today: String
    /// Opens the chat with this question written in.
    let onChat: (String) -> Void
    /// The whole day's review is open instead of one part's message.
    @State private var whole: Bool
    @State private var day: String
    @State private var part: DayMessage.Part?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    init(store: DayMessageStore, opened: String, briefs: [DayMessage], reviews: DayReviewStore?, today: String, onChat: @escaping (String) -> Void) {
        self.store = store; self.opened = opened; self.briefs = briefs; self.reviews = reviews; self.today = today; self.onChat = onChat
        _day = State(initialValue: opened)
        _whole = State(initialValue: opened < today && reviews?.review(for: opened) != nil)
        // the part he opened stays: a message that arrives while he reads never takes its place
        _part = State(initialValue: store.messages.lead(on: opened)?.part)
        #if DEBUG
        if let p = UserDefaults.standard.string(forKey: "pMaUzenetPart").flatMap({ DayMessage.Part(rawValue: $0) }) {
            _part = State(initialValue: p); _whole = State(initialValue: false)
        }
        if UserDefaults.standard.string(forKey: "pMaUzenetNap") == "tegnap", let y = store.messages.day(before: opened) {
            _day = State(initialValue: y); _whole = State(initialValue: true)
        }
        #endif
    }

    private var messages: DayMessages { store.messages }
    private var list: [DayMessage] { messages.messages(on: day) }
    private var review: DayReview? { day < today ? reviews?.review(for: day) : nil }
    /// With no message that day the review is all there is.
    private var showsWhole: Bool { review != nil && (whole || list.isEmpty) }
    private var shown: DayMessage? { list.first { $0.part == part } ?? list.last ?? briefs.first { $0.date == day } }

    var body: some View {
        VStack(spacing: 0) {
            // the day and the close stay in reach however long the text is
            HStack(spacing: 8) {
                dayStepper
                Spacer(minLength: 0)
                PCRoundButton("xmark", label: "Bezárom", size: 40) { dismiss() }
            }
            .padding(.horizontal, PC.margin).padding(.top, 22).padding(.bottom, 8)
            text
        }
        .background { PCGround() }
        .environment(\.pcSkin, .ma)
        // the days before are read ahead, so a step back opens on its text at once
        // the day's latest message on the screen is read; the card stops calling it new
        .task(id: readNow?.id) { if let readNow { await store.markRead(readNow) } }
        .task(id: day) {
            await store.load(day)
            await reviews?.load(day)
            if let b = messages.day(before: day) { await store.load(b) }
            if let b = calendarDay(before: day) { await reviews?.load(b) }
        }
    }

    private var readNow: DayMessage? {
        guard day == today, !showsWhole, let last = messages.lead(on: today), last.id == shown?.id else { return nil }
        return last
    }

    private var text: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if showsWhole, let review {
                    wholeDay(review)
                } else if let shown {
                    PCSceneCard(hue: .recovery, scene: shown.part.scene, object: shown.part.object, fallback: shown.part.fallback,
                                height: 168, zoom: 1.2) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(shown.title).font(PCFont.display(25, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            // a day's only message has no tray to say when it was written
                            if list.count == 1, review == nil { Text(shown.part.word).font(PCFont.body).foregroundStyle(PC.ink2) }
                        }
                        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                    }
                    if list.count > 1 || (review != nil && !list.isEmpty) { parts(shown.part) }
                    ForEach(Array(shown.body.enumerated()), id: \.offset) { _, t in
                        Text(t).font(.body).foregroundStyle(PC.ink).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
                    }
                    if list.isEmpty { missing(hasBrief: !shown.body.isEmpty) }
                    if !shown.body.isEmpty { chatDoor }
                } else {
                    missing(hasBrief: false)
                }
            }
            .padding(.horizontal, PC.margin).padding(.top, 10).padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .id(day)   // another day starts at its top
    }

    /// The review of a finished day: its marks, what went well, the one thing for the day after.
    @ViewBuilder private func wholeDay(_ review: DayReview) -> some View {
        PCSceneCard(hue: .recovery, scene: "este", object: "pc-obj-tegnap", fallback: "sunset.fill", height: 168, zoom: 1.2) {
            Text("Így telt a napod").font(PCFont.display(25, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
        }
        if !list.isEmpty { parts(nil) }
        PNapErtekelesMarks(chips: review.chips)
        Text(review.good).font(.body).foregroundStyle(PC.ink).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel("\(PNapErtekelesText.goodLabel(review)). \(review.good)")
        if let next = review.next {
            PNapErtekelesNext(label: day == calendarDay(before: today) ? "Ma erre figyelj" : "Másnap erre figyelj", text: next)
        }
        chatDoor
    }

    private var chatDoor: some View {
        HStack {
            Spacer(minLength: 0)
            PCRoundButton("bubble.left.and.text.bubble.right.fill", label: "Beszéljük meg", filled: true, size: 56) {
                onChat(showsWhole ? Self.question(day: day, today: today) : Self.question(shown, today: today))
            }
        }
        .padding(.top, 4)
    }

    /// What „Beszéljük meg" writes into the chat (`mezo-r36n9.595`): which message it is about, and an open question.
    static func question(_ m: DayMessage?, today: String) -> String {
        guard let m else { return "Beszéljük meg a napomat! Mire figyeljek ma?" }
        let which = switch m.part { case .morning: "reggeli"; case .midday: "déli"; case .evening: "esti" }
        return m.date == today ? "Beszéljük meg a mai \(which) üzenetedet: „\(m.title)”. Mit jelent ez nekem ma?"
            : "Beszéljük meg egy korábbi \(which) üzenetedet (\(PAlvasText.day(m.date))): „\(m.title)”. Mit jelentett ez nekem?"
    }
    static func question(day: String, today: String) -> String {
        "Beszéljük meg, hogyan telt a napom\(day == today ? "" : " (\(PAlvasText.day(day)))")! Mit csináljak holnap másképp?"
    }

    private func calendarDay(before d: String) -> String? {
        let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f.date(from: d).flatMap { f.calendar.date(byAdding: .day, value: -1, to: $0) }.map(f.string(from:))
    }

    /// What stands there without a message: not read yet, not reachable, and „there is none" are three things.
    @ViewBuilder private func missing(hasBrief: Bool) -> some View {
        switch store.state(of: day) {
        case .failed:
            VStack(alignment: .leading, spacing: 14) {
                line("Az üzeneteimet most nem érem el.")
                PCPrimaryButton("Újra", compact: true) { Task { await store.load(day, force: true) } }
            }
        case .loading where !hasBrief: line("Betöltöm az üzeneteimet.")
        // no writing sign here: nobody writes yet, Atlas waits for the day's data, and that can last for hours
        case .ready where !hasBrief: line(day == today ? "Még gyűjtöm a mai képet." : "Erre a napra nem írtam üzenetet.")
        default: EmptyView()
        }
    }

    private func line(_ text: String) -> some View {
        Text(text).font(.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - ‹ day ›

    private var dayStepper: some View {
        let also = Set(reviews?.reviews.keys.map { $0 } ?? []).union([opened])
        let before = messages.day(before: day, also: also), after = messages.day(after: day, today: today, also: also)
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
        part = messages.lead(on: to)?.part
        whole = to < today && reviews?.review(for: to) != nil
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

    /// `on` nil = the whole day's review is open.
    private func parts(_ on: DayMessage.Part?) -> some View {
        // a finished day can have four keys, which need the width sooner
        let layout = typeSize >= (review == nil ? .accessibility3 : .accessibility1) ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
        return layout {
            if review != nil { key("Egész nap", label: "Az egész nap értékelése", on: on == nil) { whole = true } }
            ForEach(list) { m in
                key(m.part.word, label: "\(m.part.word) írt üzenet", on: m.part == on) { part = m.part; whole = false }
            }
        }
            .padding(5)
            .background { PCRaised(radius: 25) }
    }

    private func key(_ word: String, label: String, on: Bool, pick: @escaping () -> Void) -> some View {
        Button(action: pick) {
            Text(word).font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(on ? PCHue.recovery.text : PC.ink2).lineLimit(1).minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background { if on { PCPressed(radius: 20, tint: .recovery) } }
                .contentShape(Capsule())
        }
        .buttonStyle(PCPress())
        .accessibilityLabel(label)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}

#if DEBUG
/// Sample answers of the server (invented person and numbers): `-previewUzenet nincs|reggel|del|este`, `hiba` = the read
/// fails, `lassu` = it never ends.
enum PMaUzenetPreview {
    static var state: String { UserDefaults.standard.string(forKey: "previewUzenet") ?? "" }

    /// nil = the read fails.
    static func json(_ path: String) -> Data? {
        guard state != "hiba" else { return nil }
        let date = path.components(separatedBy: "date=").last ?? ""
        let all = ["", "lassu"].contains(state) ? [] : samples
        let list: [[String: Any]] = all.filter { $0.date == date }.map { m in
            var one: [String: Any] = ["part": m.part.rawValue, "title": m.title, "body": m.body]
            if let lead = m.lead { one["lead"] = lead }
            return one
        }
        return try? JSONSerialization.data(withJSONObject: ["date": date, "messages": list, "days": Set(all.map(\.date)).sorted()])
    }

    private static var samples: [DayMessage] {
        let today = evadToday(BoopClock.now(), calendar: .current)
        func back(_ n: Int) -> String {
            evadToday(Calendar.current.date(byAdding: .day, value: -n, to: BoopClock.now()) ?? BoopClock.now(), calendar: .current)
        }
        let count = ["nincs": 0, "reggel": 1, "del": 2, "este": 3][state] ?? 3
        let earlier = [
            DayMessage(date: back(1), part: .morning, title: "Pihenőnap, nyugodt kezdés", body: [
                "Ma nincs edzés a tervedben, és hét órát aludtál. Nincs mit behoznod, a nap mehet a saját tempójában.",
                "Ha délután lesz fél órád, egy séta jól jön a holnapi edzés előtt."]),
            DayMessage(date: back(1), part: .midday, title: "Csendes délelőtt, jó ebéd", body: [
                "Az ebéded időben megvolt, és a délelőtt nyugodt maradt. A sétára négy után lesz a legtöbb időd."]),
            DayMessage(date: back(1), part: .evening, title: "Séta a hidegben, korai este", body: [
                "Lett a sétából 45 perc, pedig reggel még csak talán volt. Estére azt írtad, hogy ellazultál.",
                "Holnap váll- és hátedzés jön. Mi segítene ma, hogy fél tizenegykor már ágyban legyél?"]),
            DayMessage(date: back(4), part: .midday, title: "Fél nap, két találkozó", body: [
                "A délelőttöd tele volt, az ebéd viszont időben megvolt. Délután négyig nincs programod, az a legjobb idő egy kis mozgásra."]),
        ]
        return earlier + Array(todays(today).prefix(count))
    }

    private static func todays(_ d: String) -> [DayMessage] {
        [
            DayMessage(date: d, part: .morning, title: "Pihenten a váll- és hátnapra",
                       lead: "Bőven aludtál, ma mehet a tervezett súly.", body: [
                "Hét óra tizenkét percet aludtál, valamivel többet, mint tegnap, és csak egyszer ébredtél fel. A nyugalmi pulzusod a megszokott alatt van. Ilyen éjszaka után nálad általában a délutáni edzés is könnyebben megy.",
                "Mára váll- és hátedzés van a tervben. A húzásoknál nyugodtan maradhatsz a tervezett súlynál: két hete egy hasonló éjszaka után minden sorozatod meglett. Az ebédet próbáld fél kettő előtt megenni, mert a délutáni megbeszéléseid között nem lesz rá időd. Ha este tíz körül le tudod tenni a telefont, a holnapi nap már rendes alvással indulhat."]),
            DayMessage(date: d, part: .midday, title: "Több energia, mint amit vártam",
                       lead: "Délután öttől van időd az edzésre, addig egyél még egyszer.", body: [
                "A reggelid 38 gramm fehérjét adott, és a déli bejelentkezésednél tízből hétre tetted az energiádat. Tegnap ilyenkor még ötöt írtál.",
                "A naptárad ötig tele van, utána szabad vagy. Az edzés előtt nagyjából két órával egyél még valamit, mert az ebéd és az este hat között sok idő telne el. Ha mégis elfáradnál, a két utolsó gyakorlat nyugodtan elmaradhat."]),
            DayMessage(date: d, part: .evening, title: "Meglett az edzés, jöhet a pihenés",
                       lead: "Ma számít a korai lefekvés, holnap nyolckor kezdesz.", body: [
                "Megcsináltad a váll- és hátedzést, 62 perc lett, és a húzásoknál minden tervezett sorozat meglett. A végén azt írtad: „jobban ment, mint gondoltam”.",
                "Holnap nyolckor már megbeszélésed van, edzés viszont nincs. Ha tizenegy előtt elalszol, meglehet a hét és fél óra.",
                "Mi vinné el ma legkönnyebben az estédet, és hogyan tudnád megelőzni?"]),
        ]
    }
}
#endif
