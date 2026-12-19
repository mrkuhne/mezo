import SwiftUI
import BoopCore
import BoopDesign

/// The first run in the new look, after sign-in: the four chapters, page by page (`IndulasModel`). Neutral skin: no
/// area colour, white porcelain and the action colour only (decision #274).
struct PIndulasFlow: View {
    @State private var model: IndulasModel
    @Environment(\.pcFigureSex) private var profileSex
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(name: String, driver: any IndulasDriver, start: IndulasPage = .nem, onDone: @escaping @MainActor () -> Void) {
        _model = State(initialValue: IndulasModel(name: name, driver: driver, start: start, onDone: onDone))
    }

    var body: some View {
        ZStack {
            PCGround(lean: .pale)
            page
                .id(model.page)
                .transition(reduceMotion ? .opacity : .asymmetric(
                    insertion: .move(edge: model.forward ? .trailing : .leading).combined(with: .opacity),
                    removal: .move(edge: model.forward ? .leading : .trailing).combined(with: .opacity)))
        }
        .animation(reduceMotion ? PCMotion.fade : PCMotion.navigate, value: model.page)
        .environment(\.pcFigureSex, model.sex ?? profileSex)
        .sensoryFeedback(.error, trigger: model.problem) { _, now in now != nil }
        .vkScheme()
        #if DEBUG
        .task { await model.seedForStill() }
        #endif
    }

    @ViewBuilder private var page: some View {
        switch model.page {
        case .nem: PINemPage(m: model)
        case .szuletes: PISzuletesPage(m: model)
        case .magassag: PIMagassagPage(m: model)
        case .suly: PISulyPage(m: model)
        case .miert: PIMiertPage(m: model)
        case .cel: PICelPage(m: model)
        case .tempo: PITempoPage(m: model)
        case .eletmod: PIEletmodPage(m: model)
        case .alvas: PIAlvasPage(m: model)
        case .terv: PITervPage(m: model)
        case .egeszseg: PIEgeszsegPage(m: model)
        case .behuzas: PIBehuzasPage(m: model)
        case .latom: PILatomPage(m: model)
        case .naptar: PINaptarPage(m: model)
        case .atlas: PIAtlasPage(m: model)
        case .rutin: PIRutinPage(m: model)
        }
    }
}

/// The door from the root (`OnboardingFlow`): the new first run for a person who is signed in and not yet onboarded.
/// First cut: it plays on the sample driver; the live driver comes with the build.
struct PIndulasDoor: View {
    let me: Me
    @Environment(Session.self) private var session

    var body: some View {
        PIndulasFlow(name: me.name, driver: IndulasSample(pace: Self.still ? 0 : 1), start: Self.start) {
            Task { await session.markOnboarded() }
        }
    }

    private static var still: Bool {
        #if DEBUG
        PorcelanStill.on
        #else
        false
        #endif
    }
    private static var start: IndulasPage {
        #if DEBUG
        UserDefaults.standard.string(forKey: "indulasPage").flatMap(IndulasPage.init(rawValue:)) ?? .nem
        #else
        .nem
        #endif
    }
}

extension IndulasModel {
    /// The round back button's action, or nil on the first page.
    var backAction: (() -> Void)? { page == .nem ? nil : { [weak self] in self?.back() } }
}

// MARK: - Shared parts of the pages

/// One of a few, as rows: a raised row with a seat, a title and a quiet line; the chosen one is pressed in with a tick.
struct PIChoiceRow<Trailing: View>: View {
    let symbol: String
    /// 1…3 = the seat draws that many of three rising bars instead of an icon (a pace has no picture of its own).
    var pace: Int?
    let title: String
    var line: String?
    let picked: Bool
    var enabled = true
    let action: () -> Void
    @ViewBuilder var trailing: Trailing

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                if let pace { PIPaceSeat(level: pace, picked: picked) }
                else { PCGlyphSeat(symbol, hue: picked ? .action : .neutral, size: 42) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(PCFont.tile).foregroundStyle(PC.ink)
                    if let line {
                        Text(line).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 8)
                trailing
                if picked {
                    Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(PC.onAction)
                        .frame(width: 24, height: 24).background(Circle().fill(PC.action)).accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .background { if picked { PCPressed(radius: 24) } else { PCRaised(radius: 24) } }
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .opacity(enabled ? 1 : 0.5)
        }
        .buttonStyle(PCPress(tick: false))
        .disabled(!enabled)
        .accessibilityAddTraits(picked ? [.isSelected, .isButton] : .isButton)
    }
}

extension PIChoiceRow where Trailing == EmptyView {
    init(symbol: String = "", pace: Int? = nil, title: String, line: String? = nil, picked: Bool, enabled: Bool = true,
         action: @escaping () -> Void) {
        self.init(symbol: symbol, pace: pace, title: title, line: line, picked: picked, enabled: enabled, action: action) { EmptyView() }
    }
}

/// A pace, drawn: three rising bars, as many filled as the pace is fast.
struct PIPaceSeat: View {
    let level: Int
    let picked: Bool
    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(1...3, id: \.self) { i in
                Capsule().fill(i <= level ? (picked ? PC.action : PC.ink3) : PC.ink3.opacity(0.22))
                    .frame(width: 5, height: CGFloat(6 + i * 5))
            }
        }
        .frame(width: 42, height: 42)
        .background(Circle().fill(picked ? PC.actionSoft : PC.well))
        .accessibilityHidden(true)
    }
}

/// A raised shelf of rows (each row opens or explains something).
struct PIShelf<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }.padding(.vertical, 4).background { PCRaised(radius: PC.tileRadius) }
    }
}

/// Explaining rows that are only read: flat on the ground, a seat and two lines.
struct PIFactRow: View {
    let symbol: String
    var hue: PCHue = .neutral
    let title: String
    let line: String
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            PCGlyphSeat(symbol, hue: hue, size: 42)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                Text(line).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 1. Rólad

/// 3 · „Szia, ‹név›. Férfi vagy nő?" The two tiles carry the two figures; from here every scene follows the choice.
struct PINemPage: View {
    @Bindable var m: IndulasModel
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        PCStepPage("Szia, \(m.firstName)! Férfi vagy nő?", why: "Ebből számolom az alapigényed.", mark: m.mark, onBack: m.backAction) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
            layout {
                tile("M", "Férfi")
                tile("F", "Nő")
            }
            .sensoryFeedback(.selection, trigger: m.sex)
        } foot: {
            PCStepFoot("Tovább", disabled: m.sex == nil) { m.next() }
        }
    }

    private func tile(_ sex: String, _ name: String) -> some View {
        let picked = m.sex == sex
        return Button { m.pick(sex: sex) } label: {
            VStack(spacing: 10) {
                if !typeSize.isAccessibilitySize, let n = PCFigure.name("profil", sex: sex) {
                    Image(n, bundle: .main).resizable().scaledToFit().frame(height: 190)
                        .frame(height: 170, alignment: .top).clipped().accessibilityHidden(true)
                }
                HStack(spacing: 8) {
                    Text(name).font(PCFont.tile).foregroundStyle(PC.ink)
                    if picked {
                        Image(systemName: "checkmark").font(.caption2.weight(.bold)).foregroundStyle(PC.onAction)
                            .frame(width: 22, height: 22).background(Circle().fill(PC.action)).accessibilityHidden(true)
                    }
                }
                .frame(minHeight: 24)
            }
            .padding(.top, 14).padding(.bottom, 16).padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .background { if picked { PCPressed(radius: PC.tileRadius) } else { PCRaised(radius: PC.tileRadius) } }
            .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
        }
        .buttonStyle(PCPress(tick: false))
        .accessibilityLabel(name)
        .accessibilityAddTraits(picked ? [.isSelected, .isButton] : .isButton)
    }
}

/// 4 · „Mikor születtél?"
struct PISzuletesPage: View {
    @Bindable var m: IndulasModel
    var body: some View {
        PCStepPage("Mikor születtél?", scene: "profil", mark: m.mark, onBack: m.backAction) {
            DatePicker("Születési dátum", selection: $m.birth, in: Self.range, displayedComponents: .date)
                .datePickerStyle(.wheel).labelsHidden()
                .environment(\.locale, Locale(identifier: "hu_HU"))
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 8)
                .background { PCPressed(radius: PC.tileRadius) }
        } foot: {
            PCStepFoot("Tovább") { m.next() }
        }
    }
    private static let range: ClosedRange<Date> = {
        let cal = Calendar.current
        let from = cal.date(from: DateComponents(year: 1920, month: 1, day: 1)) ?? .distantPast
        return from...Date.now
    }()
}

/// 5 · „Milyen magas vagy?" Leaving it forward writes the profile.
struct PIMagassagPage: View {
    @Bindable var m: IndulasModel
    var body: some View {
        PCStepPage("Milyen magas vagy?", scene: "meres", mark: m.mark, onBack: m.backAction) {
            PCScale(label: "Magasság", value: m.heightCm, step: 1, range: 50...260, hue: .action,
                    format: { "\(Int($0.rounded()))" },
                    onChange: { m.heightCm = $0 },
                    onSet: { typed in if let v = Double(typed) { m.heightCm = min(260, max(50, v)) } })
            Text("centi").font(PCFont.body).foregroundStyle(PC.ink3).frame(maxWidth: .infinity)
        } foot: {
            PCStepFoot("Tovább", busy: m.busy, problem: m.problem) { Task { await m.saveProfile() } }
        }
    }
}

/// 6 · „Mennyi vagy ma?" The first weigh-in, or „Most nincs mérlegem".
struct PISulyPage: View {
    @Bindable var m: IndulasModel
    var body: some View {
        PCStepPage("Mennyi vagy ma?", why: "Ébredés után a legpontosabb.", scene: "merleg", mark: m.mark, onBack: m.backAction) {
            if m.hasWeight {
                PCWell(padding: 20, radius: PC.tileRadius) {
                    VStack(spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(tdKg(m.weightKg)).font(PCFont.number(54, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                            Text("kiló").font(PCFont.body).foregroundStyle(PC.ink2)
                        }
                        Label("Rögzítve", systemImage: "checkmark.circle.fill").font(PCFont.bodyStrong).foregroundStyle(PC.actionText)
                        Text("Később a Súly oldalon tudod módosítani.").font(PCFont.footnote).foregroundStyle(PC.ink3)
                    }
                    .frame(maxWidth: .infinity)
                }
                .accessibilityElement(children: .combine)
            } else {
                PCScale(label: "Súly", value: m.weightKg, step: 0.1, range: 30...250, hue: .action,
                        format: { tdKg($0) },
                        onChange: { m.weightKg = $0 },
                        onSet: { typed in
                            if let v = Double(typed.replacingOccurrences(of: ",", with: ".")) { m.weightKg = min(250, max(30, v)) }
                        })
                Text("kiló").font(PCFont.body).foregroundStyle(PC.ink3).frame(maxWidth: .infinity)
            }
        } foot: {
            if m.hasWeight {
                PCStepFoot("Tovább") { m.next() }
            } else {
                PCStepFoot("Rögzítem", busy: m.busy, problem: m.problem, quiet: "Most nincs mérlegem", onQuiet: { m.skipWeight() }) {
                    Task { await m.logWeight() }
                }
            }
        }
    }
}

/// 7 · An informative page between two chapters: one true, cited finding, drawn. No question, one way on.
struct PIMiertPage: View {
    @Bindable var m: IndulasModel
    var body: some View {
        PCStepPage(nil, mark: m.mark, onBack: m.backAction) {
            PCColumns([.init(0, name: "Kipihenten", value: 2000, text: ""),
                       .init(1, name: "Kevés alvás után", value: 2385, text: "")],
                      marked: 1, badge: "+385 kcal", height: 190,
                      summary: "Két oszlop: kipihenten és kevés alvás után. A második 385 kalóriával magasabb.")
                .padding(.top, 8)
            VStack(alignment: .leading, spacing: 10) {
                Text("Kevés alvás után az emberek átlagosan napi 385 kalóriával többet ettek.")
                    .font(PCFont.display(27, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                Text("11 rövid, laboratóriumi vizsgálat összesítése, 172 résztvevővel. Al Khatib és társai, 2017.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
            }
            PCAtlasNote(text: "Ezért nézem egyben az alvásod, az evésed és a mozgásod.")
        } foot: {
            PCStepFoot("Tovább") { m.next() }
        }
    }
}
