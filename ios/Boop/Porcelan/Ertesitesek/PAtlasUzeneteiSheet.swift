import SwiftUI
import BoopCore
import BoopDesign

/// **When and how Atlas writes** (`mezo-r36n9.635.2`, spec 2027-01-02 §3 Package 3): the two messages Atlas starts,
/// each at the owner's own rhythm until he sets a time by hand; the two check-in reminders he may switch on; the
/// bedtime reminder; and what the Lock Screen may show. SPIKE: the values live in this view's state, nothing is
/// scheduled from here yet.
struct PAtlasUzeneteiSheet: View {
    /// The owner's own rhythm: his usual waking time and the close before his bedtime.
    struct Rhythm { var wake: (h: Int, m: Int); var close: (h: Int, m: Int) }
    let rhythm: Rhythm
    let onClose: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(AtlasKapcsolok.lockDetailKey) private var lockDetail = false
    @AppStorage(AtlasKapcsolok.messagesKey) private var messages = true
    @AppStorage(AtlasKapcsolok.silenceKey) private var silence = false
    @State private var morningOn = true
    @State private var eveningOn = true
    @State private var morningOwn: Date? = PAtlasUzeneteiSheet.stillOwn
    @State private var eveningOwn: Date?
    @State private var noonOn = false
    @State private var noon = PAtlasUzeneteiSheet.clock(12, 30)
    @State private var afternoonOn = false
    @State private var afternoon = PAtlasUzeneteiSheet.clock(16, 0)
    @State private var bedtimeOn = false
    @State private var bedtimeLead = 30

    /// Review stills: `-pErtOwn reggel` shows the morning time as set by hand. Nothing in a release build.
    private static var stillOwn: Date? {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "pErtOwn") == "reggel" { return clock(7, 15) }
        #endif
        return nil
    }

    var body: some View {
        PCSheetPage("Atlas üzenetei", scene: "naptar", onClose: onClose) {
            if silence { PCSheetNote("Teljes csend van: most semmi nem szól. A fiókodnál kapcsolod vissza.") }
            // the two Atlas starts, under the switch of the account sheet: off there, these wait, fainter
            PCGroupHead("Amit magamtól írok",
                        line: messages ? "Naponta legfeljebb ez a kettő." : "Most ki van kapcsolva a fiókodnál.")
            PCTray {
                own("Reggeli összefoglaló", "sunrise.fill", on: $morningOn, auto: Self.clock(rhythm.wake.h, rhythm.wake.m), $morningOwn,
                    autoLine: "A szokásos ébredésedhez igazodik.")
                PCRule(inset: 56)
                own("Esti zárás", "moon.fill", on: $eveningOn, auto: Self.clock(rhythm.close.h, rhythm.close.m), $eveningOwn,
                    autoLine: "75 perccel a lefekvésed előtt.")
            }
            .opacity(messages && !silence ? 1 : 0.5)
            PCGroupHead("Amit te kérsz", line: "Ezek nem számítanak bele a napi kettőbe.")
            PCTray {
                asked("Déli kitöltés", "sun.max.fill", on: $noonOn, at: $noon)
                PCRule(inset: 56)
                asked("Délutáni kitöltés", "sun.haze.fill", on: $afternoonOn, at: $afternoon)
            }
            .opacity(silence ? 0.5 : 1)
            PCTray { bedtime }.opacity(silence ? 0.5 : 1)
            PCTray {
                PCSwitchRow("Részletek a zárolt képernyőn",
                            line: "Kikapcsolva a reggeli és az esti üzenetem nem árulja el, miről szól.",
                            symbol: "lock.fill", isOn: $lockDetail)
            }
        }
        .environment(\.pcSkin, .ma)
    }

    /// One of Atlas's own two: its switch and the time it comes at. The picker shows his own rhythm until he moves
    /// it; a time set by hand stays until he hands it back. Same skeleton as the reminders he asks for below.
    private func own(_ title: String, _ symbol: String, on: Binding<Bool>, auto: Date, _ set: Binding<Date?>, autoLine: String) -> some View {
        let byHand = set.wrappedValue != nil
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                                                  : AnyLayout(HStackLayout(spacing: 12))
        return VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: on.haptic()) {
                HStack(spacing: 12) {
                    if !typeSize.isAccessibilitySize { PCGlyphSeat(symbol, hue: .action, size: 38) }
                    Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(PC.action)
            .accessibilityLabel("\(title) értesítés")
            layout {
                DatePicker("\(title) ideje", selection: Binding(get: { set.wrappedValue ?? auto }, set: { set.wrappedValue = $0 }).haptic(),
                           displayedComponents: .hourAndMinute)
                    .labelsHidden().pcOpenTap().tint(PC.action).environment(\.locale, Locale(identifier: "hu_HU"))
                if byHand {
                    Button { set.wrappedValue = nil } label: {
                        Text("Vissza a saját ritmusomhoz").font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.action)
                            .multilineTextAlignment(.leading)
                            .frame(minHeight: 44, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(PCPress())
                } else {
                    Text(autoLine).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.leading, typeSize.isAccessibilitySize ? 0 : 40)
            .opacity(on.wrappedValue ? 1 : 0.5)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    /// A check-in reminder he may ask for: off until he switches it on, its time in reach meanwhile (fainter).
    private func asked(_ title: String, _ symbol: String, on: Binding<Bool>, at: Binding<Date>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: on.haptic()) {
                HStack(spacing: 12) {
                    if !typeSize.isAccessibilitySize { PCGlyphSeat(symbol, hue: .action, size: 38) }
                    Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(PC.action)
            .accessibilityLabel("\(title) emlékeztető")
            DatePicker("\(title) ideje", selection: at.haptic(), displayedComponents: .hourAndMinute)
                .labelsHidden().pcOpenTap().tint(PC.action).environment(\.locale, Locale(identifier: "hu_HU"))
                .padding(.leading, typeSize.isAccessibilitySize ? 0 : 40)
                .opacity(on.wrappedValue ? 1 : 0.5)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    /// The bedtime reminder, as on the sheet this one replaces: its switch and the minutes before the target.
    private var bedtime: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: $bedtimeOn.haptic()) {
                HStack(spacing: 12) {
                    if !typeSize.isAccessibilitySize { PCGlyphSeat("bed.double.fill", hue: .action, size: 38) }
                    Text("Lefekvés").font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(PC.action)
            .accessibilityLabel("Lefekvés emlékeztető")
            // the stepper stacks its own label at the largest sizes and names itself for VoiceOver
            PCStepper(label: "Perc a célidő előtt", value: "\(bedtimeLead)",
                      onDown: { bedtimeLead = max(5, bedtimeLead - 5) }, onUp: { bedtimeLead = min(120, bedtimeLead + 5) })
                .opacity(bedtimeOn ? 1 : 0.5)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    static func clock(_ h: Int, _ m: Int) -> Date {
        Calendar.current.date(bySettingHour: h, minute: m, second: 0, of: Date()) ?? Date()
    }

    /// „6:40”.
    static func text(_ t: (h: Int, m: Int)) -> String { String(format: "%d:%02d", t.h, t.m) }
}

/// **The one permission moment** (spec §3: asked once, after the first morning brief was read, saying what will
/// arrive and when). „Igen, szólj” raises the system's own question; „Most nem” closes it for good.
struct PErtesitesKeres: View {
    let rhythm: PAtlasUzeneteiSheet.Rhythm
    let onYes: () -> Void
    let onNo: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        PCSheetPage("Szóljak reggel és este?", scene: "ebredes", onClose: onNo) {
            PCTray {
                PCShelfRow(symbol: "sunrise.fill", hue: .action, title: "Reggel \(PAtlasUzeneteiSheet.text(rhythm.wake)) körül",
                           line: "Amikor elkészült a reggeli összefoglalód.")
                PCRule(inset: 56)
                PCShelfRow(symbol: "moon.fill", hue: .action, title: "Este \(PAtlasUzeneteiSheet.text(rhythm.close)) körül",
                           line: "Amikor ideje lezárni a napot.")
            }
            Text("Magamtól ennél többet nem írok. A fiókodnál bármikor be- vagy kikapcsolod.")
                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
        } foot: {
            // At the largest sizes the two answers stand under each other, so neither is cut.
            if typeSize.isAccessibilitySize {
                VStack(spacing: 10) {
                    PCPrimaryButton("Igen, szólj", action: onYes)
                    PCSecondaryButton("Most nem", action: onNo)
                }
            } else {
                HStack(spacing: 12) {
                    PCSecondaryButton("Most nem", action: onNo)
                    Spacer(minLength: 0)
                    PCPrimaryButton("Igen, szólj", symbol: "bell.fill", action: onYes)
                }
            }
        }
        .environment(\.pcSkin, .ma)
    }
}
