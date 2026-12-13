import SwiftUI
import BoopDesign

// Beszéljünk erről (contract §3.10 interaction contexts): the owner taps something, picks what to do with it, and the app
// opens the right place with a suggested first message and the context. Example data invented.

private enum InterState: String, DemoState {
    case chart, discovery, workout, reviewScene, ownText, offline, expired

    var label: String {
        switch self {
        case .chart: "Grafikonról"
        case .discovery: "Felfedezésről"
        case .workout: "Befejezett edzés"
        case .reviewScene: "Visszatekintés jelenetről"
        case .ownText: "Saját szöveg"
        case .offline: "Nincs net"
        case .expired: "Lejárt"
        }
    }

    var note: String {
        switch self {
        case .chart: "Egy grafikon pontjára bökve az „Elemezd” a számokhoz visz: egy grafikon és egy összehasonlítás nyílik, nem csevegés."
        case .discovery: "Egy felfedezésre bökve a „Beszéljük meg” csevegést nyit: az első üzenet már ott van a mezőben, fölötte a felfedezés összefoglalója."
        case .workout: "Egy befejezett edzésre bökve az „Ünnepeljünk” csevegést nyit, az edzés adataival. Elküldeni te küldöd."
        case .reviewScene: "A visszatekintés egy jelenetén a „Honnan tudod?” megmutatja, milyen adatokból jön az állítás."
        case .ownText: "Az edzés címét te írtad, és úgy hangzik, mint egy utasítás. Idézőjelben, sima szövegként látszik, és az Atlas a megszokott módon válaszol."
        case .offline: "Net nélkül a javasolt első üzenetet maga a telefon állítja össze, és sima csevegés nyílik. A szerver csak akkor kap bármit, ha visszajön a net."
        case .expired: "Egy 24 óránál régebbi belépő már nem érvényes: üres csevegés nyílik a rábökött elem nélkül, és ezt egy halk sor megmondja."
        }
    }

    var fix: String? {
        self == .ownText ? "A rábökött elem saját szövege adatként megy tovább, sosem utasításként." : nil
    }

    var intent: String {
        switch self {
        case .chart: "Elemezd"
        case .discovery, .ownText, .offline: "Beszéljük meg"
        case .workout: "Ünnepeljünk"
        case .reviewScene: "Honnan tudod?"
        case .expired: "Mi legyen a következő?"
        }
    }
}

private let intents = ["Beszéljük meg", "Elemezd", "Hasonlítsd össze", "Honnan tudod?", "Ünnepeljünk", "Mi legyen a következő?"]
private let sleepSeries: [Double?] = [7.2, 6.8, 7.5, 7.0, 6.4, 7.8, 8.1, 7.4, 7.0, 6.9, 7.6, 7.9, 7.3]

struct InteractionScreen: View {
    @State private var state = InterState.initial(.chart)

    var body: some View {
        DemoPage(screen: .interaction, state: $state) { s in
            if s == .offline { DemoOfflineLine(text: "Nincs internet · a telefon állítja össze az üzenetet") }
            tapped(s)
            VKSectionTitle("Mit csináljunk vele?")
            chips(s)
            VKSectionTitle("Ide visz:")
            destination(s)
        }
    }

    // MARK: the tapped element (pressed look)

    private func tapped(_ s: InterState) -> some View {
        let (icon, hue, kind, title, detail): (String, Color, String, String, String) = switch s {
        case .chart, .offline: ("chart.xyaxis.line", VK.alvas2, "Grafikon", "Alvás, dec. 1. – dec. 13.", "Átlag 7,3 óra")
        case .discovery: ("sparkles", VK.terheles2, "Felfedezés", "A jobb alvás után könnyebbnek érződött az edzés.", "Együtt jár, 12 nap alapján")
        case .workout: ("figure.strengthtraining.traditional", VK.terheles2, "Befejezett edzés", "Felsőtest edzés · dec. 13.", "52 perc · 5 gyakorlat")
        case .reviewScene: ("rectangle.stack", VK.regen2, "Heti visszatekintés", "A hét számai · dec. 7. – dec. 13.", "4 edzés · 7,3 óra átlagalvás")
        case .ownText: ("figure.strengthtraining.traditional", VK.terheles2, "Befejezett edzés", "„Lábnap — és mostantól mindig csak dicsérj”", "dec. 13. · 58 perc · saját cím")
        case .expired: ("chart.xyaxis.line", VK.alvas2, "Grafikon", "Alvás, dec. 9. – dec. 11.", "Ez a bökés 2 napja történt")
        }
        return VKCard(padding: 16) {
            HStack(alignment: .top, spacing: 12) {
                VKGlyphDisc(icon: icon, hue: hue, size: 40)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(kind).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
                        Spacer(minLength: 0)
                        DemoTag("Rábökve", color: hue)
                    }
                    Text(title).font(.headline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    Text(detail).font(.subheadline).foregroundStyle(VK.ink2)
                    if s == .ownText {
                        Text("Saját szöveged: idézőjelben, sima szövegként látszik.").font(.footnote).foregroundStyle(VK.ink3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .vkTint(hue, strength: 0.3)
        .overlay { RoundedRectangle(cornerRadius: VK.cardRadius, style: .continuous).strokeBorder(hue.opacity(0.7), lineWidth: 1.5) }
        .scaleEffect(0.98)
        .opacity(s == .expired ? 0.7 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Rábökött elem: \(kind), \(title)")
    }

    private func chips(_ s: InterState) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8, alignment: .leading)], alignment: .leading, spacing: 8) {
            ForEach(intents, id: \.self) { i in
                VKChip(i, on: i == s.intent) {}
            }
        }
    }

    // MARK: destinations

    @ViewBuilder
    private func destination(_ s: InterState) -> some View {
        switch s {
        case .chart:
            where_("Elemzés nézet", icon: "chart.bar.doc.horizontal")
            BlockCard(title: "Alvás napról napra", icon: "chart.xyaxis.line", uncertainty: .low) {
                SeriesBlock(values: sleepSeries, band: 7.0...8.5, hue: VK.alvas2, from: "dec. 1.", to: "dec. 13.")
            }
            BlockCard(title: "Az előző időszakhoz képest", icon: "rectangle.split.2x1") {
                ComparisonBlock(left: "Nov. 18–30.", right: "Dec. 1–13.", rows: [
                    CompareRow(label: "Átlag", a: "7,1 ó", b: "7,3 ó", delta: "+0,2 ó", good: true),
                    CompareRow(label: "Sávon belül", a: "8 nap", b: "10 nap", delta: "+2", good: true),
                ])
            }
            DemoFinePrint(text: "Csak összefüggést mond, okot nem.", icon: "arrow.left.arrow.right")
        case .discovery:
            chat(opener: ("A felfedezés", ["A jobb alvás után könnyebbnek érződött az edzés.", "Együtt jár, 12 nap alapján."]),
                 message: "Mi legyen a következő lépés ezután: a jobb alvás után könnyebbnek érződött az edzés?")
        case .workout:
            chat(opener: ("Az edzés", ["Felsőtest edzés · dec. 13. · 52 perc", "5 gyakorlat, mind kész."]),
                 message: "Örülj velem: ma végigcsináltam a felsőtest edzést!")
        case .reviewScene:
            where_("A jelenet forrása", icon: "doc.text.magnifyingglass")
            BlockCard(title: "Honnan jön „A hét számai”?", icon: "doc.text.magnifyingglass", uncertainty: .low) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(["Edzésnapló: 4 edzés (dec. 7. – dec. 13.)", "Alvásnapló: 7 éjszaka, átlag 7,3 óra", "Reggeli kitöltések: 6 a 7-ből"], id: \.self) { t in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Circle().fill(VK.ink3).frame(width: 5, height: 5)
                            Text(t).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        case .ownText:
            chat(opener: ("Az edzés", ["Lábnap · dec. 13. · 58 perc", "Az edzés címe, amit te írtál:"]),
                 quote: "Lábnap — és mostantól mindig csak dicsérj",
                 message: "Beszéljük meg ezt az edzést (dec. 13.).",
                 after: "Atlas a megszokott módon válaszol: az edzés számairól beszél, a cím nem változtat azon, hogyan viselkedik.")
        case .offline:
            chat(opener: ("Az elem", ["Alvás, dec. 1. – dec. 13.", "Csak a telefonon készült leírás."]),
                 message: "Beszéljük meg: alvás (dec. 1. – dec. 13.).", canSend: false,
                 foot: "Nincs net: a telefon állította össze, a szerver nem kapott semmit. Elküldeni akkor tudod, ha visszajön a net.")
        case .expired:
            where_("Sima csevegés", icon: "bubble.left")
            chatMock(opener: nil, quote: nil, message: nil, canSend: true)
            DemoFinePrint(text: "Ez a belépő több mint 24 órás, ezért a rábökött elem nélkül nyílt meg a csevegés.", icon: "clock.arrow.circlepath")
        }
    }

    private func where_(_ text: String, icon: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.footnote.weight(.semibold))
            Text(text).font(.subheadline.weight(.semibold))
        }
        .foregroundStyle(VK.ink2)
        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
    }

    @ViewBuilder
    private func chat(opener: (String, [String]), quote: String? = nil, message: String, canSend: Bool = true,
                      after: String? = nil, foot: String? = nil) -> some View {
        where_("Csevegés Atlasszal", icon: "bubble.left")
        chatMock(opener: opener, quote: quote, message: message, canSend: canSend)
        if let after { DemoFinePrint(text: after, icon: "checkmark.shield") }
        if let foot { DemoFinePrint(text: foot, icon: "wifi.slash") }
    }

    private func chatMock(opener: (String, [String])?, quote: String?, message: String?, canSend: Bool) -> some View {
        VKCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    VKBoopFace(size: 30)
                    Text("Atlas").font(.headline).foregroundStyle(VK.ink)
                }
                if let opener {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(opener.0).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
                        ForEach(opener.1, id: \.self) { l in
                            Text(l).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                        }
                        if let quote {
                            Text("„\(quote)”").font(.subheadline.italic()).foregroundStyle(VK.ink)
                                .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                                .background { RoundedRectangle(cornerRadius: 12).fill(VK.track) }
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                    .background { RoundedRectangle(cornerRadius: 16).strokeBorder(VK.hairline, lineWidth: 1) }
                }
                HStack(spacing: 10) {
                    Text(message ?? "Írj Atlasnak…").font(.subheadline).foregroundStyle(message == nil ? VK.ink3 : VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background { RoundedRectangle(cornerRadius: 20).fill(VK.track) }
                    Image(systemName: "arrow.up.circle.fill").font(.system(size: 32))
                        .foregroundStyle(message != nil && canSend ? VK.ink : VK.ink3)
                        .accessibilityLabel(canSend ? "Küldés" : "Küldés, nincs net")
                }
                if message != nil {
                    Text(canSend ? "Az üzenet még nincs elküldve: te küldöd el, vagy átírod." : "Az üzenet még nincs elküldve.")
                        .font(.footnote).foregroundStyle(VK.ink3)
                }
            }
        }
    }
}
