import SwiftUI
import BoopCore
import BoopDesign

/// The two small cards under the home's hero open one of these (spec 2026-12-08 §7.1): what the card's number is made
/// of. Only what the list carries is shown — nothing is guessed (records and per-week sessions are not in it; the
/// closed run's report holds them).
enum MezoStat: String, Identifiable {
    case rekord, eddig, szunet, hatra, indul, hossz
    var id: String { rawValue }
}

struct MezoStatSheet: View {
    let kind: MezoStat
    let card: MezoCard
    let today: Date
    /// The planned run waiting behind a paused one.
    let waiting: MezoCard?
    private let hue = VKHue.terheles

    @Environment(\.dismiss) var dismiss

    var body: some View {
        if PorcelanLook.on { porcelainFace } else { classicFace }
    }

    @ViewBuilder private var classicFace: some View {
        switch kind {
        case .rekord: records
        case .eddig: sofar
        case .szunet: pause
        case .hatra: remaining
        case .indul: starts
        case .hossz: length
        }
    }

    var week: Int { max(1, card.kind == .paused ? (card.pausedWeek ?? card.currentWeek) : card.currentWeek) }

    private var records: some View {
        VKSheetFrame(tone: .terheles, eyebrow: card.title, title: "Rekordok", scene: "rekord") {
            note("Rekord: többet emeltél, vagy ugyanannyit többször, mint eddig bármikor ezen a gyakorlaton.")
            block("Hol látod") {
                Text("A mezociklus rekordjait a zárójelentés gyűjti össze, amikor lezárod. Addig minden gyakorlat legjobbját a Gyakorlatok fülön találod.")
                    .font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var sofar: some View {
        VKSheetFrame(tone: .terheles, eyebrow: card.title, title: "\(week). hét \(mezoOf(card.weeks))") {
            MezoWeekBars(loads: card.loads, phases: card.phases, current: week, hue: hue)
                .frame(height: 120).padding(16).background { VKGlass(radius: VK.cardRadius) }
            block("Hol tartasz") {
                Text("\(max(0, week - 1)) hét kész, a \(week). folyamatban, \(max(0, card.weeks - week)) hét hátra van.")
                    .font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            }
            note("Hány edzést végeztél el és mi maradt ki, azt a zárójelentés mutatja meg a mezociklus végén.")
        }
    }

    private var pause: some View {
        let days = mezoDaysSince(card.pausedOn, today: today)
        return VKSheetFrame(tone: .nodata, eyebrow: card.title, title: "Szünetel — \(mezoPausedAgo(days))", scene: "piheno") {
            block("Mi történik közben") {
                Text("A heted ott áll, ahol abbahagytad: a \(week). hétnél. 14 nap után Boop szól, hogy folytatod vagy újrakezded.")
                    .font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var remaining: some View {
        let left = max(0, card.weeks - week + 1)
        return VKSheetFrame(tone: .nodata, eyebrow: card.title, title: "\(left) hét van hátra", scene: "naptar") {
            block("Folytatáskor") {
                Text("A hátralévő hetek a folytatás napjától számítanak\(waiting == nil ? "." : ", a tervezett következő mezociklus ugyanennyivel később indul.")")
                    .font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            }
            if let waiting {
                block("Várakozik") {
                    Text("„\(waiting.title)” — Vár, a szünetelő mezociklus miatt.")
                        .font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var starts: some View {
        VKSheetFrame(tone: .terheles, eyebrow: card.title, title: "Indul: \(mezoLongDate(card.startDate))", scene: "naptar") {
            MezoWeekBars(loads: card.loads, phases: card.phases, hue: hue)
                .frame(height: 120).padding(16).background { VKGlass(radius: VK.cardRadius) }
            note("Az Indítás ma gombbal előbb is kezdheted.")
        }
    }

    private var length: some View {
        let light = card.phases.lastIndex(of: "Pihenőhét").map { ", a \($0 + 1). könnyítő" } ?? ""
        return VKSheetFrame(tone: .terheles, eyebrow: card.title, title: "\(card.weeks) hét\(light)", scene: "naptar") {
            MezoWeekBars(loads: card.loads, phases: card.phases, hue: hue)
                .frame(height: 120).padding(16).background { VKGlass(radius: VK.cardRadius) }
            note("Emelkedő terhelés heteken át, a végén egy könnyítő hét a regenerálódásért.")
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func block<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
            content()
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).background { VKGlass(radius: VK.cardRadius) }
    }
}
