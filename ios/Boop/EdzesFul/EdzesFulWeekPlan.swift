import SwiftUI
import BoopDesign

/// One planned thing on a day of the weekly plan.
struct EdzesFulPlanItem: Equatable, Identifiable {
    enum Kind: Equatable { case gym, sport }
    var id: String
    var kind: Kind
    var title: String
    /// „17:30 · 60 perc".
    var detail: String
    /// „mezociklus" / „minden héten" / „csak ezen a héten".
    var source: String
    var done: Bool
}

struct EdzesFulPlanDay: Equatable, Identifiable {
    var id: String { date }
    var date: String
    var title: String
    var isToday: Bool
    var isPast: Bool
    var items: [EdzesFulPlanItem]
}

struct EdzesFulWeekPlanModel: Equatable {
    var weekTitle: String
    var weekRange: String
    var mezo: EdzesFulMezo?
    var gymTimes: String?
    var days: [EdzesFulPlanDay]
    var summary: String
}

/// **Heti terv** (owner round 2): the one page where the week is put together — the mezociklus (or build / start one),
/// the gym times, and each day with its gym session and sports; „+" on a day adds a gym time or a sport (every week,
/// or only this week). Everything it writes goes to the server's own week data (gym times, sport rhythm, sport events).
struct EdzesFulWeekPlanPage: View {
    let model: EdzesFulWeekPlanModel
    var onBack: () -> Void = {}
    var onWeek: (Int) -> Void = { _ in }
    var onMezo: () -> Void = {}
    var onBuild: () -> Void = {}
    var onGymTimes: () -> Void = {}
    var onAdd: (EdzesFulPlanDay, AddKind) -> Void = { _, _ in }
    var onItem: (EdzesFulPlanItem) -> Void = { _ in }

    enum AddKind { case gym, sportWeekly, sportOnce }
    @State private var adding: EdzesFulPlanDay?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VK.gap) {
                hero
                VStack(alignment: .leading, spacing: VK.gap) {
                    gymCard
                    VKSectionTitle("A hét napjai")
                    VStack(spacing: 0) {
                        ForEach(Array(model.days.enumerated()), id: \.element.id) { i, day in
                            dayRow(day, last: i == model.days.count - 1)
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .confirmationDialog(adding.map { "Mit adsz hozzá: \($0.title)?" } ?? "", isPresented: Binding(
            get: { adding != nil }, set: { if !$0 { adding = nil } }), titleVisibility: .visible) {
            if let day = adding {
                Button("Edzőterem ezen a napon") { onAdd(day, .gym) }
                Button("Sport minden héten ezen a napon") { onAdd(day, .sportWeekly) }
                Button("Sport csak ezen a héten") { onAdd(day, .sportOnce) }
                Button("Mégsem", role: .cancel) {}
            }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button(action: onBack) {
                Image(systemName: "chevron.left").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                    .frame(width: 44, height: 44)
                    .glassEffect(.regular.interactive(), in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Vissza")
            Text("Heti terv").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
            HStack(spacing: 12) {
                weekButton("chevron.left", -1, "Előző hét")
                VStack(spacing: 0) {
                    Text(model.weekTitle).font(.headline).foregroundStyle(VK.ink)
                    Text(model.weekRange).font(.subheadline).foregroundStyle(VK.ink2)
                }
                .frame(maxWidth: .infinity)
                weekButton("chevron.right", 1, "Következő hét")
            }
            Text(model.summary).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 24)
        .background { VKHeroPanel(tone: .terheles) }
    }

    private func weekButton(_ icon: String, _ by: Int, _ label: String) -> some View {
        Button { onWeek(by) } label: {
            Image(systemName: icon).font(.headline).foregroundStyle(VK.ink)
                .frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var gymCard: some View {
        VKGlassCard {
            VStack(alignment: .leading, spacing: 14) {
                EdzesCardHead(icon: "dumbbell.fill", title: "Edzőterem", arrow: false)
                if let m = model.mezo {
                    Button(action: onMezo) {
                        HStack(spacing: 14) {
                            EdzesFulGlyphOrb(icon: "calendar", hue: EdzesFulHue.gym, size: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(m.title).font(.headline).foregroundStyle(VK.ink)
                                Text("Mezociklus · \(m.week). hét / \(m.weeks) · a napjait ő adja")
                                    .font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else {
                    Text(RutinFeature.enabled ? "Nincs futó mezociklus. A Rutinnal indul, és a napjai bekerülnek a hétbe."
                         : "Nincs futó mezociklus. Indíts vagy építs egyet, és a napjai bekerülnek a hétbe.")
                        .font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    EdzesFulBigButton(title: RutinFeature.enabled ? "Rutin építése" : "Mezociklus építése / indítása", icon: "plus", action: onBuild)
                }
                Rectangle().fill(VK.hairline).frame(height: 1)
                Button(action: onGymTimes) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Mikor mész edzeni").font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                            Text(model.gymTimes ?? "Még nincs megadva").font(.footnote).foregroundStyle(VK.ink3)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func dayRow(_ day: EdzesFulPlanDay, last: Bool) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 0) {
                Circle()
                    .fill(day.isToday ? AnyShapeStyle(LinearGradient(colors: [EdzesFulHue.gym.light, EdzesFulHue.gym.strong],
                                                                       startPoint: .top, endPoint: .bottom))
                                      : AnyShapeStyle(VK.track))
                    .frame(width: 14, height: 14)
                    .shadow(color: day.isToday ? EdzesFulHue.gym.strong.opacity(0.7) : .clear, radius: 6)
                    .padding(.top, 22)
                if !last {
                    Rectangle().fill(LinearGradient(colors: [.white.opacity(0.14), .white.opacity(0.04)],
                                                    startPoint: .top, endPoint: .bottom))
                        .frame(width: 2)
                }
            }
            .frame(width: 14)
            VKGlassCard(padding: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(day.title).font(.headline).foregroundStyle(day.isPast ? VK.ink2 : VK.ink)
                        if day.isToday {
                            Text("MA").font(.caption2.weight(.heavy)).tracking(1).foregroundStyle(.black.opacity(0.8))
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Capsule().fill(EdzesFulHue.gym.light))
                        }
                        Spacer()
                        if !day.isPast {
                            Button { adding = day } label: {
                                Image(systemName: "plus").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink)
                                    .frame(width: 34, height: 34).glassEffect(.regular.interactive(), in: .circle)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Hozzáadás: \(day.title)")
                        }
                    }
                    if day.items.isEmpty {
                        Text("Pihenőnap").font(.subheadline).foregroundStyle(VK.ink3)
                    } else {
                        ForEach(day.items) { item($0) }
                    }
                }
            }
            .padding(.bottom, 10)
        }
    }

    private func item(_ i: EdzesFulPlanItem) -> some View {
        let hue = i.kind == .gym ? EdzesFulHue.gym : EdzesFulHue.sport
        return Button { onItem(i) } label: {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 3).fill(LinearGradient(colors: [hue.light, hue.strong], startPoint: .top, endPoint: .bottom))
                    .frame(width: 5, height: 38)
                    .shadow(color: hue.strong.opacity(0.6), radius: 5)
                VStack(alignment: .leading, spacing: 1) {
                    Text(i.title).font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                    Text("\(i.detail) · \(i.source)").font(.footnote).foregroundStyle(VK.ink3)
                }
                Spacer(minLength: 0)
                if i.done {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(hue.strong)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

/// One saved „saját edzés" on the Egyedi edzés page.
struct EdzesFulCustomWorkout: Equatable, Identifiable {
    var id: String
    var name: String
    var detail: String
    var muscles: String
}

/// **Egyedi edzés** (owner round 2): start one of his saved own workouts now, or make a new one. Starting opens the
/// same briefing → player → ceremony as a mezociklus day.
struct EdzesFulCustomPage: View {
    let workouts: [EdzesFulCustomWorkout]
    var onBack: () -> Void = {}
    var onStart: (EdzesFulCustomWorkout) -> Void = { _ in }
    var onEdit: (EdzesFulCustomWorkout) -> Void = { _ in }
    var onNew: () -> Void = {}

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: VK.gap) {
                VStack(alignment: .leading, spacing: 14) {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                            .frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Vissza")
                    Text("Egyedi edzés").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                    Text("A mezociklustól függetlenül, bármikor. A súlyokat és a rekordokat ugyanúgy megjegyzem.")
                        .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 24)
                .background { VKHeroPanel(tone: .terheles) }
                VStack(alignment: .leading, spacing: VK.gap) {
                    VKGlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            EdzesCardHead(icon: "plus.circle.fill", title: "Új saját edzés", arrow: false)
                            Text("Adj neki nevet, válaszd ki a gyakorlatokat, és már indíthatod is.")
                                .font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                            EdzesFulBigButton(title: "Összeállítom", icon: "plus", action: onNew)
                        }
                    }
                    if !workouts.isEmpty { VKSectionTitle("Saját edzéseim") }
                    ForEach(workouts) { w in
                        VKGlassCard {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack(alignment: .top, spacing: 14) {
                                    EdzesFulGlyphOrb(icon: "dumbbell.fill", hue: EdzesFulHue.gym, size: 44)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(w.name).font(.headline).foregroundStyle(VK.ink)
                                        Text(w.detail).font(.footnote).foregroundStyle(VK.ink3)
                                        Text(w.muscles).font(.footnote).foregroundStyle(VK.ink2)
                                    }
                                    Spacer(minLength: 0)
                                    Button { onEdit(w) } label: {
                                        Image(systemName: "pencil").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                                            .frame(width: 36, height: 36).glassEffect(.regular.interactive(), in: .circle)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("\(w.name) szerkesztése")
                                }
                                EdzesFulBigButton(title: "Indítás", icon: "play.fill") { onStart(w) }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
    }
}
