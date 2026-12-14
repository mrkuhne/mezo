import SwiftUI
import BoopCore
import BoopDesign

// Shared helpers of the Harmat faces (`mezo-r36n9.433`): the one week every page's head shows, and the day strings.

enum HarmatDate {
    static let hu = Locale(identifier: "hu_HU")
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.locale = hu
        return c
    }

    /// `yyyy-MM-dd` of a date, device zone.
    static func string(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Noon of a `yyyy-MM-dd` day (noon never slips a day on a clock change).
    static func date(_ day: String) -> Date? {
        let p = day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
    }

    /// „szombat, dec. 13." — the line beside the page's name.
    static func line(_ date: Date, today: Bool) -> String {
        let f = DateFormatter()
        f.locale = hu
        f.setLocalizedDateFormatFromTemplate("EEEE MMM d")
        return today ? "ma · \(f.string(from: date))" : f.string(from: date)
    }

    /// „dec. 13." — the chip of the condensed head.
    static func chip(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = hu
        f.setLocalizedDateFormatFromTemplate("MMM d")
        return f.string(from: date)
    }

    /// The same weekday, `weeks` weeks away, never after `latest`.
    static func shifted(_ day: String, weeks: Int, latest: String?) -> String? {
        guard let d = date(day), let moved = calendar.date(byAdding: .day, value: 7 * weeks, to: d) else { return nil }
        let s = string(moved)
        if let latest, s > latest { return latest == day ? nil : latest }
        return s
    }
}

/// The Monday-first week around `selected`, as the shared head draws it. Each page brings its own marks.
func harmatWeek(selected: String, today: String, mark: (String) -> VKWeekDay.Mark = { _ in .none },
                dot: (String) -> Color? = { _ in nil }) -> [VKWeekDay] {
    let cal = HarmatDate.calendar
    guard let picked = HarmatDate.date(selected),
          let start = cal.dateInterval(of: .weekOfYear, for: picked)?.start else { return [] }
    let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
    let spoken = DateFormatter()
    spoken.locale = HarmatDate.hu
    spoken.setLocalizedDateFormatFromTemplate("EEEE MMMM d")
    return (0..<7).compactMap { i in
        guard let d = cal.date(byAdding: .day, value: i, to: start) else { return nil }
        let s = HarmatDate.string(d)
        return VKWeekDay(date: s, letter: letters[i], number: "\(cal.component(.day, from: d))", isToday: s == today,
                         isSelected: s == selected, mark: mark(s), dot: dot(s),
                         accessibility: spoken.string(from: d) + (s == today ? ", ma" : ""))
    }
}

extension ScoreKind {
    /// What the score means in the look's two-accent language: load is warm, recovery is the go colour, sleep is indigo.
    var hmTone: HMTone {
        switch self { case .terheles: .warm; case .regeneracio: .good; case .alvas: .sleep }
    }
}

extension TimelineEntry.Kind {
    var hmTone: HMTone {
        switch self {
        case .sleep, .bedtime: .sleep
        case .meal: .warm
        case .workout, .sport: .good
        case .checkin: .plain
        }
    }
}

/// One of the three scores as a Harmat dial: thin ring, the number in it, name and caption under it. Terhelés shows
/// its target band as a pale arc on the track and a coral cap when it runs past the full turn.
struct HarmatScoreDial: View {
    let ring: ScoreRing
    var waiting = false
    var size: CGFloat = 92

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                if let band = ring.band {
                    Circle().trim(from: CGFloat(min(100, band.lowerBound)) / 100, to: CGFloat(min(100, band.upperBound)) / 100)
                        .stroke(ring.kind.hmTone.mark.opacity(0.26), style: StrokeStyle(lineWidth: 15, lineCap: .butt))
                        .rotationEffect(.degrees(-90)).padding(4.5)
                }
                HMRing(ring.fraction ?? 0, tone: ring.kind.hmTone, width: 9) {
                    if let p = ring.percent {
                        HStack(alignment: .firstTextBaseline, spacing: 1) {
                            Text("\(p)").font(.hmNumberL).foregroundStyle(HM.ink).contentTransition(.numericText())
                            Text("%").font(.hmCaption).foregroundStyle(HM.ink3)
                        }
                    } else {
                        Text("–").font(.hmNumberL).foregroundStyle(HM.ink3)
                    }
                }
                if ring.over {
                    Circle().fill(HM.coral).frame(width: 12, height: 12)
                        .overlay(Circle().strokeBorder(HM.panelEdge, lineWidth: 2))
                        .offset(y: -size / 2 + 4.5)
                }
            }
            .frame(width: size, height: size)
            VStack(spacing: 2) {
                Text(ring.kind.title).font(.subheadline.weight(.semibold)).foregroundStyle(HM.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                if waiting {
                    HMBone(62, height: 10)
                } else {
                    Text(ring.caption).font(.caption).foregroundStyle(HM.ink3).multilineTextAlignment(.center)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(waiting ? "\(ring.kind.title): töltöm" : ring.accessibility)
        .accessibilityAddTraits(.isButton)
    }
}

/// Numbers as the look writes them: a thin space between thousands, a comma for the one decimal of a small value.
enum HarmatFmt {
    static func int(_ n: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = "\u{202F}"
        f.usesGroupingSeparator = abs(n) >= 10_000 || abs(n) >= 1000
        return f.string(from: NSNumber(value: n)) ?? "\(n)"
    }
    static func short(_ v: Double) -> String {
        v < 10 && v != floor(v) ? String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") : String(Int(v.rounded()))
    }
}

/// The look's own pictures. A human figure has a male and a female cut; which one shows comes only from the profile's
/// stored sex ("M" / "F") — never from a name or a photo — and anything else gets the neutral fallback (nil here: the
/// caller draws the arch). The pictures are mood, never data: a muscle's load is drawn by the body map.
enum HarmatArt {
    enum Slot: String { case edzes, test, etel, naplo, ma, pihen }

    /// Round 2 (2026-12-14, owner: lifelike athletes like the reference): the photo cut first, the sculpted figure
    /// as the older fallback, nil (the neutral arch) when the profile holds no sex.
    static func image(_ slot: Slot, sex: String?) -> Image? {
        let names: [String] = ["harmat-foto-\(slot.rawValue)", "harmat-\(slot.rawValue)"].flatMap { base -> [String] in
            switch sex {
            case "M": [base + "-m", base]
            case "F": [base + "-f", base]
            default: [base]
            }
        }
        for n in names where UIImage(named: n) != nil { return Image(n) }
        return nil
    }

    /// A food photo for a meal. The meal's own photo wins (the caller passes it first); this is the generic picture
    /// chosen from words in the meal's name, nil when nothing fits (the caller then draws the icon). Mood, not a
    /// claim: it never stands in for what is on the plate.
    static func food(_ name: String) -> Image? {
        let n = name.lowercased()
        let table: [(String, [String])] = [
            ("zabkasa", ["zab", "kása", "porridge", "müzli"]),
            ("joghurt", ["joghurt", "skyr", "túró", "kefir"]),
            ("turmix", ["turmix", "smoothie", "shake", "fehérjeital"]),
            ("tojas", ["tojás", "rántotta", "omlett"]),
            ("szendvics", ["szendvics", "pirítós", "kenyér", "wrap", "bagel", "toast"]),
            ("leves", ["leves", "krémleves"]),
            ("salata", ["saláta"]),
            ("teszta", ["tészta", "spagetti", "penne", "lasagne", "makaróni"]),
            ("hal", ["lazac", "tonhal", "hal", "pisztráng", "tőkehal"]),
            ("bulgur", ["bulgur", "quinoa", "kuszkusz", "csicseri", "bowl"]),
            ("hus", ["marha", "steak", "sertés", "pörkölt", "hús"]),
            ("csirke", ["csirke", "pulyka", "rizs"]),
            ("gyumolcs", ["gyümölcs", "alma", "banán", "narancs", "szőlő", "eper", "áfonya"]),
        ]
        for (slot, words) in table where words.contains(where: { n.contains($0) }) {
            let asset = "harmat-etel-\(slot)"
            if UIImage(named: asset) != nil { return Image(asset) }
        }
        return nil
    }
}
