import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the weekly review (`WeekReviewDeck`'s new face): one page per muscle that would change, with its own
// figure; every change says what it would be and what it is now, and takes a yes or a no. Then the muscles that stay, then
// the week in one page, which sends everything at once. Nothing is sent before that last button.

extension WeekReviewDeck {
    @ViewBuilder var porcelainFace: some View {
        switch model.phase {
        case .ready:
            if let review = model.review { pDeck(review) }
        case .loading:
            PMcPage(title: "A hét javaslata", onBack: onClose) { EmptyView() } content: { PMcLoading() } foot: { EmptyView() }
        case .nothing:
            PMcPage(title: "A hét javaslata", onBack: onClose) { EmptyView() } content: {
                PMcNote(text: "Ezen a héten nincs mit átnézned. Hétfőn jön a következő.")
            } foot: { EmptyView() }
        case .failed(let e):
            PMcPage(title: "A hét javaslata", onBack: onClose) { EmptyView() } content: {
                PAloldalRetry(text: planErrorText(e)) { Task { await model.load() } }
            } foot: { EmptyView() }
        }
    }

    private func pGo(_ i: Int) { withAnimation(reduceMotion ? nil : .smooth) { index = i } }

    private func pDeck(_ review: WeekReview) -> some View {
        let muscles = review.reviewMuscles
        let count = muscles.count + 2
        return VStack(spacing: 0) {
            VStack(spacing: 10) {
                PMcHead(title: pWeek(review), short: "\(review.week). hét", onBack: onClose) {
                    if review.isOpen, index < count - 1 {
                        PAloldalPill(title: "Mind elfogadom") { model.review?.acceptAllOpen(); pGo(count - 1) }
                            .fixedSize()
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                HStack(spacing: 5) {
                    ForEach(0..<count, id: \.self) { i in
                        Capsule().fill(i <= index ? PC.load : PC.ink3.opacity(0.22)).frame(height: 5)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(index + 1). lap \(mezoOf(count))")
            }
            .padding(.horizontal, PC.margin - 4).padding(.bottom, 8)
            TabView(selection: $index) {
                ForEach(Array(muscles.enumerated()), id: \.element) { i, m in
                    PMcReviewMuscle(model: model, muscle: m) { pGo(i + 1) }.tag(i)
                }
                PMcReviewQuiet(review: review) { pGo(count - 1) }.tag(count - 2)
                PMcReviewSummary(model: model, onOpen: pGo, onDone: onClose).tag(count - 1)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .pcNarrow()   // a deck he swipes: its cards keep their width
            .ignoresSafeArea(edges: .bottom)
        }
        .background { PCGround(lean: PCTab.edzes.lean) }
        .environment(\.pcSkin, .edzes)
        .navigationBarBackButtonHidden()
        .sensoryFeedback(.selection, trigger: index)
    }

    private func pWeek(_ review: WeekReview) -> String {
        guard let range = reviewWeekRange(review.createdAt) else { return "\(review.week). hét" }
        return "\(review.week). hét, \(range.lowercased())"
    }
}

/// One page of the deck: it scrolls, its buttons stay at the foot.
private struct PMcReviewPage<Content: View, Foot: View>: View {
    @ViewBuilder var content: Content
    @ViewBuilder var foot: Foot
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PC.groupGap) { content }
                .padding(.horizontal, PC.margin).padding(.top, 8).padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom, spacing: 0) { PMcFoot { foot } }
        .pcOwnFoot()
    }
}

// MARK: - One muscle

private struct PMcReviewMuscle: View {
    let model: WeekReviewModel
    let muscle: String
    let next: () -> Void

    var body: some View {
        if let review = model.review {
            let lines = review.lines(muscle), open = review.open(muscle)
            let yes = lines.filter { review.decision($0.id) == .accepted }.count
            PMcReviewPage {
                PCSceneCard(hue: PMc.hue, scene: PMc.scene(muscle), object: "pc-obj-edzes", fallback: "dumbbell.fill", height: 168) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(SubMuscles.groupName(muscle)).font(PCFont.display(30, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                        Text(sentence(review, lines.count)).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                VStack(spacing: PC.gap) {
                    ForEach(lines) { line in
                        PMcReviewLine(line: line, decision: review.decision(line.id), editable: review.isOpen && line.serverDecision == nil,
                                       // a single change is answered at the foot; its own buttons come once there is an answer to change
                                       answersShown: lines.count > 1 || review.decision(line.id) != nil) {
                            model.review?.decide(line.id, $0)
                        }
                    }
                }
            } foot: {
                if !review.isOpen || open == 0 {
                    VStack(spacing: 8) {
                        if review.isOpen, lines.count > 1 {
                            Text("\(yes) elfogadva, \(lines.count - yes) marad").font(PCFont.footnote).foregroundStyle(PC.ink2)
                        }
                        PKozbenButton(title: "Tovább", action: next)
                    }
                } else {
                    PMcBesideOrBelow(spacing: 10) {
                        PKozbenButton(title: open == lines.count ? (lines.count == 1 ? "Marad" : "Marad mind") : "A többi marad", primary: false) {
                            withAnimation(.snappy) { model.review?.decideAll(muscle, .kept) }
                        }
                        PKozbenButton(title: open == lines.count ? (lines.count == 1 ? "Elfogadom" : "Elfogadom mind") : "A többit is") {
                            withAnimation(.snappy) { model.review?.decideAll(muscle, .accepted) }
                        }
                    }
                }
            }
            .sensoryFeedback(.success, trigger: open == 0)
        }
    }

    private func sentence(_ review: WeekReview, _ n: Int) -> String {
        let goal = switch review.muscle(muscle)?.tier ?? .grow {
        case .emphasize: "Ez most a hangsúlyos izmod."
        case .grow: "Ezt az izmot most építed."
        case .maintain: "Ezt az izmot most szinten tartod."
        }
        return goal + (review.isOpen ? " \(n) dolog változna a héten." : " \(n) dolog változott a héten.")
    }
}

/// One change: what it would be, what it is now, why, and his answer.
private struct PMcReviewLine: View {
    let line: BoopCore.ReviewLine
    let decision: LineDecision?
    let editable: Bool
    let answersShown: Bool
    let decide: (LineDecision?) -> Void

    var body: some View {
        let words = PMcChange(line.kind)
        PCTile {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(PMc.title(line.exerciseName)).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    if !line.dayName.isEmpty { Text(PMc.day(line.dayName)).font(PCFont.footnote).foregroundStyle(PC.ink2) }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(decision == .kept ? "Marad \(words.from)" : words.to)
                        .font(PCFont.number(26, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(decision == .kept ? "A javaslat \(words.to) volt." : "Eddig \(words.from).")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                if let why { Text(why).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true) }
                if editable, answersShown {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) { answers }
                        VStack(spacing: 10) { answers }
                    }
                } else if !editable, let decision {
                    PCStatusPill(decision == .accepted ? "Elfogadva" : "Maradt", hue: decision == .accepted ? .action : .neutral)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .animation(.snappy, value: decision)
        .sensoryFeedback(.impact(weight: .light), trigger: decision)
    }

    private var why: String? {
        let reasons = line.reasons.isEmpty ? nil : line.reasons.joined(separator: ", ").capitalizedFirst + "."
        return [line.note, reasons].compactMap { $0 }.map(PEdzesText.atlas).joined(separator: " ").nilIfEmpty
    }

    @ViewBuilder private var answers: some View {
        PMcAnswer(title: "Marad", on: decision == .kept, spoken: "Marad, \(line.exerciseName)") { decide(decision == .kept ? nil : .kept) }
        PMcAnswer(title: "Elfogadom", on: decision == .accepted, spoken: "Elfogadom, \(line.exerciseName)") { decide(decision == .accepted ? nil : .accepted) }
    }
}

/// One of the two answers: raised, filled once chosen; a second tap takes it back.
private struct PMcAnswer: View {
    let title: String, on: Bool, spoken: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(on ? PC.onAction : PC.ink).lineLimit(1)
                .padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 46)
                .background { if on { Capsule().fill(PC.action) } else { PCRaised(radius: 23) } }
                .contentShape(Capsule())
        }
        .buttonStyle(PCPress())
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A change in words: „3 sorozat", „62,5 kg".
struct PMcChange {
    let from: String, to: String
    init(_ kind: ReviewLineKind) {
        func n(_ v: Double) -> String { v.rounded() == v ? String(Int(v)) : String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") }
        switch kind {
        case .sets(let a, let b): (from, to) = ("\(a) sorozat", "\(b) sorozat")
        case .weight(let a, let b): (from, to) = (formatKg(a), formatKg(b))
        case .reps(let a, let b): (from, to) = ("\(a) ismétlés", "\(b) ismétlés")
        case .technique(let a, let b, let challenge): (from, to) = (a.name.lowercased(), challenge ? "Kihívás" : b.name)
        case .repRange(let a, let b): (from, to) = ("\(a) ismétlés", "\(b) ismétlés")
        case .other(let a, let b): (from, to) = (n(a), "\(n(b)) (változás)")
        }
    }
}

// MARK: - The muscles that stay

private struct PMcReviewQuiet: View {
    let review: WeekReview
    let next: () -> Void
    var body: some View {
        let quiet = review.quietMuscles
        PMcReviewPage {
            PCSceneCard(hue: PMc.hue, scene: "piheno", object: "pc-obj-edzes", fallback: "dumbbell.fill", height: 178) {
              VStack(alignment: .leading, spacing: 8) {
                Text(quiet.isEmpty ? "Minden izomnál van valami" : "\(quiet.count) izom marad, ahol volt")
                    .font(PCFont.display(28, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                if !quiet.isEmpty {
                    Text("Itt most nincs okunk lépni: ugyanazt csinálod, mint múlt héten.").font(PCFont.body).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
              }
              .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !quiet.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(quiet.enumerated()), id: \.element.muscle) { i, m in
                        if i > 0 { PCRule(inset: 0) }
                        HStack(spacing: 10) {
                            Text(SubMuscles.groupName(m.muscle)).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                            Spacer(minLength: 8)
                            Text("\(m.tier.hungarian.lowercased()), \(m.setsBefore) sorozat").font(PCFont.body).monospacedDigit().foregroundStyle(PC.ink2)
                        }
                        .padding(.vertical, 14)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.horizontal, PC.tilePadding)
                .background { PCRaised(radius: PC.tileRadius) }
            }
        } foot: {
            PKozbenButton(title: "Tovább az összegzéshez", action: next)
        }
    }
}

// MARK: - The week in one page

private struct PMcReviewSummary: View {
    let model: WeekReviewModel
    let onOpen: (Int) -> Void
    let onDone: () -> Void

    var body: some View {
        if let review = model.review {
            let open = review.openCount
            PMcReviewPage {
                PCSceneCard(hue: PMc.hue, scene: open == 0 ? "siker" : "tervez", object: "pc-obj-edzes", fallback: "dumbbell.fill", height: 190) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(headline(review, open)).font(PCFont.display(28, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                        Text("A héten \(review.setsBefore + review.addedSets) sorozat, múlt héten \(review.setsBefore) volt.")
                            .font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        if review.acceptedCount + review.keptCount > 0 {
                            Text("\(review.acceptedCount) elfogadva, \(review.keptCount) marad.").font(PCFont.body).foregroundStyle(PC.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if review.acceptedCount > 0 { PZarasSection("Ami változik") { PZarasCells(cells: cells(review), columns: 3) } }
                PZarasSection("Izmonként") {
                    ForEach(Array(review.reviewMuscles.enumerated()), id: \.element) { i, m in
                        if i > 0 { PCRule(inset: 0) }
                        Button { onOpen(i) } label: { muscleRow(review, m) }.buttonStyle(PCPress())
                    }
                }
                if !review.days.isEmpty {
                    PZarasSection("Hol érzed a héten") {
                        ForEach(Array(review.days.enumerated()), id: \.element.0) { i, day in
                            if i > 0 { PCRule(inset: 0) }
                            let n = review.acceptedOn(day: day.0)
                            HStack {
                                Text(PMc.day(day.1)).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                                Spacer(minLength: 8)
                                Text(n == 0 ? "nem változik" : "\(n) változás").font(PCFont.body).foregroundStyle(n == 0 ? PC.ink3 : PC.ink)
                            }
                            .padding(.vertical, 14)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            } foot: {
                if let error = model.sendError { PMcFootNote(text: planErrorText(error), problem: true) }
                PKozbenButton(title: button(review, open)) {
                    if review.isOpen { Task { if await model.submitFinal() { onDone() } } } else { onDone() }
                }
                .disabled(model.sending).opacity(model.sending ? 0.6 : 1)
            }
        }
    }

    private func button(_ review: WeekReview, _ open: Int) -> String {
        if model.sending { return "Küldöm…" }
        return !review.isOpen ? "Rendben" : open == 0 ? "Indulhat a hét" : "Így is indulhat, a többi marad"
    }

    private func headline(_ review: WeekReview, _ open: Int) -> String {
        if !review.isOpen { return review.wasAppliedAutomatically ? "Magától életbe lépett" : "Ez lépett életbe" }
        return open == 0 ? "Kész a heted" : "Még \(open) döntés vár"
    }

    private func cells(_ review: WeekReview) -> [PZarasCell] {
        let added = review.addedSets
        return [PZarasCell(value: added > 0 ? "+\(added)" : added < 0 ? "−\(abs(added))" : "0", label: "sorozat"),
                PZarasCell(value: "\(review.acceptedCount { if case .weight = $0 { true } else { false } })", label: "súly"),
                PZarasCell(value: "\(review.acceptedCount { if case .reps = $0 { true } else { false } })", label: "ismétlés")]
    }

    private func muscleRow(_ review: WeekReview, _ muscle: String) -> some View {
        let lines = review.lines(muscle)
        let yes = lines.filter { review.decision($0.id) == .accepted }
        let kept = lines.filter { review.decision($0.id) == .kept }.count
        let open = lines.count - yes.count - kept
        let parts = yes.map { PMcChange($0.kind).to.lowercasedFirst } + (kept > 0 ? ["\(kept) marad"] : []) + (open > 0 ? ["\(open) döntés vár"] : [])
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(SubMuscles.groupName(muscle)).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Text(parts.joined(separator: ", ")).font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
        }
        .padding(.vertical, 14).contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The card that leads here

extension WeekReviewEntrance {
    @ViewBuilder var porcelainFace: some View {
        if model.phase == .ready, let review = model.review {
            if review.isOpen {
                let n = review.reviewMuscles.count
                VStack(alignment: .leading, spacing: PC.gap) {
                    PCGroupHead("A hét javaslata").padding(.horizontal, 4)
                    PCTile {
                        VStack(alignment: .leading, spacing: 14) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(n == 0 ? "Ezen a héten nem változna semmi" : "\(n) izomnál változna valami").font(PCFont.tile).foregroundStyle(PC.ink)
                                Text([summary(review), "Amíg nem döntesz, a múlt heti számok maradnak."].filter { !$0.isEmpty }.joined(separator: " "))
                                    .font(PCFont.body).foregroundStyle(PC.ink2)
                            }
                            .fixedSize(horizontal: false, vertical: true)
                            VStack(spacing: 10) {
                                PKozbenButton(title: "Átnézem", height: 50, action: openReview)
                                PKozbenButton(title: accepting ? "Elfogadom…" : "Elfogadom átnézés nélkül", primary: false, height: 50) {
                                    guard !accepting else { return }
                                    accepting = true
                                    Task { await model.acceptEverything(); accepting = false }
                                }
                            }
                            if let e = model.sendError { PMcNote(text: planErrorText(e), problem: true) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            } else if review.status == "applied" || review.status == "auto_applied" {
                let n = review.lines.filter { review.decision($0.id) != .kept }.count
                PCTray {
                    PMcRow(symbol: "checklist", title: "A hét javaslata életbe lépett",
                           line: "\(n) változás él \(PMcWords.theWeek(review.week)) héten" + (review.status == "auto_applied" ? ", magától." : "."), opens: true) { openReview() }
                }
            }
        }
    }
}

extension String {
    fileprivate var nilIfEmpty: String? { isEmpty ? nil : self }
    fileprivate var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
}
