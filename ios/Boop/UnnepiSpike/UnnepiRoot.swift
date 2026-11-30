#if DEBUG
import SwiftUI
import BoopDesign

// Launch: `-preview shell -previewHome etel -previewUnnepi YES` opens the state list over the app's own preview day.
//   `-unnepi eros|rendben|testsuly|ures|visszanezes|kaja5|kaja2|kajafoto` opens that state straight away
//   `-unnepiStep 2` Részletek · `-unnepiFreeze 1.2` holds the pass at that second · `-unnepiStill YES` Reduce Motion
//   `-unnepiBig YES` largest text · `-unnepiScroll 300` opens scrolled

enum USpikeFlags {
    private static var d: UserDefaults { .standard }
    static var state: String? { d.string(forKey: "unnepi") }
    static var step: Int { d.integer(forKey: "unnepiStep") }
    static var freeze: Double? { d.string(forKey: "unnepiFreeze").flatMap(Double.init) }
    /// `-unnepiSlow 5`: the pass runs five times slower (to judge or tap it).
    static var slow: Double { max(1, d.double(forKey: "unnepiSlow")) }
    static var still: Bool { d.bool(forKey: "unnepiStill") }
    static var big: Bool { d.bool(forKey: "unnepiBig") }
    static var scroll: Double { d.double(forKey: "unnepiScroll") }
}

struct USpikeScroll: ViewModifier {
    @State private var position = ScrollPosition()
    func body(content: Content) -> some View {
        if USpikeFlags.scroll > 0 {
            content.scrollPosition($position)
                .task { try? await Task.sleep(for: .seconds(1.2)); position.scrollTo(y: USpikeFlags.scroll) }
        } else {
            content
        }
    }
}

struct UnnepiRoot<Behind: View>: View {
    @ViewBuilder let behind: () -> Behind

    private enum Sheet: Identifiable {
        case list, meal(UMeal), mealDetails(UMeal)
        var id: String {
            switch self {
            case .list: "list"
            case .meal(let m): m.id
            case .mealDetails(let m): "r-" + m.id
            }
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var systemType
    @State private var sheet: Sheet?
    @State private var next: Sheet?
    @State private var workout: UWorkout?
    @State private var nextWorkout: UWorkout?
    @State private var last: String?
    @State private var still = USpikeFlags.still
    @State private var big = USpikeFlags.big

    private var calm: Bool { still || reduceMotion }
    private var size: DynamicTypeSize { big ? .accessibility5 : systemType }

    var body: some View {
        behind()
            .overlay(alignment: .bottom) { bar }
            .sheet(item: $sheet, onDismiss: follow) { s in
                Group {
                    switch s {
                    case .list: list
                    case .meal(let m):
                        UnnepiMealSheet(meal: m, still: calm) { next = .mealDetails(m); sheet = nil }
                            .dynamicTypeSize(size)
                    case .mealDetails(let m): standIn(m)
                    }
                }
            }
            .fullScreenCover(item: $workout) { w in
                UnnepiWorkout(workout: w, still: calm) { workout = nil }
                    .dynamicTypeSize(size)
            }
            .task {
                try? await Task.sleep(for: .seconds(1.5))
                if let id = USpikeFlags.state { open(id) } else { sheet = .list }
            }
    }

    private func follow() {
        if let s = next { next = nil; sheet = s }
        if let w = nextWorkout { nextWorkout = nil; workout = w }
    }

    private func open(_ id: String) {
        last = id
        let w = UWorkout.all.first { $0.id == id }, m = UMeal.all.first { $0.id == id }
        if sheet != nil {
            nextWorkout = w; next = m.map(Sheet.meal); sheet = nil
        } else {
            workout = w; sheet = m.map(Sheet.meal)
        }
    }

    private var bar: some View {
        HStack(spacing: 10) {
            if let last { chip("Újra") { open(last) } }
            chip("Állapotok") { sheet = .list }
        }
        .padding(.bottom, 96)
    }

    private func chip(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
            .padding(.horizontal, 18).frame(minHeight: 44)
            .background(Capsule().fill(Color(hex: 0x35266B)).overlay(Capsule().stroke(.white.opacity(0.4))))
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("Ünnepi oldalak · próbaváltozat").font(.nkSerif(26)).foregroundStyle(.white)
                Text("Kitalált számokkal. A csillagokat a leírás szabálya számolja. A két kapcsoló minden állapotra érvényes.")
                    .font(.system(size: 14)).foregroundStyle(.white.opacity(0.75))
                VStack(spacing: 4) {
                    Toggle("Csökkentett mozgás", isOn: $still)
                    Toggle("Legnagyobb betűméret", isOn: $big)
                }
                .tint(Hue.mozgas.glow).font(.system(size: 16)).foregroundStyle(.white)
                .padding(16).nkGlass(20)
                section("Edzés lezárása", UWorkout.all.map { ($0.id, $0.title) })
                section("Étkezés rögzítése", UMeal.all.map { ($0.id, $0.title) })
            }
            .padding(20).padding(.top, 14)
        }
        .presentationDetents([.large])
        .presentationBackground(NK.ground).presentationCornerRadius(34).presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }

    private func section(_ title: String, _ rows: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            NKMono(title).padding(.top, 10)
            ForEach(rows, id: \.0) { row in
                Button { open(row.0) } label: {
                    HStack {
                        Text(row.1).font(.system(size: 16, weight: .medium)).multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).opacity(0.5)
                    }
                    .foregroundStyle(.white).padding(16).nkGlass(20).contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
            }
        }
    }

    private func standIn(_ meal: UMeal) -> some View {
        NKSheetFrame(hue: .fuel, eyebrow: "Helykitöltő", title: meal.name) {
            Text("Az éles appban itt az étkezés mostani, meglévő oldala nyílik meg. A próbaváltozatban ez csak helykitöltő.")
                .nkFont(16).foregroundStyle(.white.opacity(0.85)).padding(18).nkGlass()
        }
        .presentationDetents([.large])
        .presentationBackground(NK.ground).presentationCornerRadius(34)
    }
}
#endif
