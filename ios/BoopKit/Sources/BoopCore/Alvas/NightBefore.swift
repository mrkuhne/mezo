import Foundation

/// The hours before a night (`mezo-r36n9.595`): what the server knows of them, and the one thing only the phone can tell,
/// when it got dark where he is.
public struct NightBefore: Sendable, Equatable {
    public struct Item: Sendable, Equatable, Identifiable {
        /// An open string: a kind this version does not know still shows, with a neutral icon.
        public let kind: String
        /// `HH:mm`; nil for something of the whole day.
        public let time: String?
        public let title: String, text: String
        /// It may have played a part in how the night went.
        public let notable: Bool
        public var id: String { "\(kind)|\(time ?? "")|\(title)" }
        public init(kind: String, time: String? = nil, title: String, text: String, notable: Bool = false) {
            self.kind = kind; self.time = time; self.title = title; self.text = text; self.notable = notable
        }
    }
    /// A few sentences on what these hours may have to do with the night.
    public let says: String
    /// The things of the whole day first, then in time order, the bedtime last.
    public let items: [Item]
    /// What he did not write down, in one sentence.
    public let notSeen: String?

    public init(says: String, items: [Item], notSeen: String? = nil) {
        self.says = says; self.items = items; self.notSeen = notSeen
    }

    public var notableCount: Int { items.count { $0.notable } }

    /// The same evening with the hour of darkness in its place. It is never `notable`: how early it gets dark says
    /// nothing about a night by itself.
    public func addingDusk(_ night: Night, place: NightPlace, calendar: Calendar) -> NightBefore {
        guard let bed = nightInterval(night, calendar: calendar)?.start, let eve = nightEve(night.date),
              let dusk = SunTimes.dusk(year: eve.year, month: eve.month, day: eve.day, at: place) else { return self }
        let before = Int((bed.timeIntervalSince(dusk) / 60).rounded())
        let c = calendar.dateComponents([.hour, .minute], from: dusk)
        let text = before < 0 ? "Lefekvéskor még világos volt." : "Ekkor lett sötét nálad, \(Self.about(before)) lefekvés előtt."
        let item = Item(kind: "dusk", time: String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0), title: "Sötétedés", text: unparted(text))

        // clock times carry no day: every timed item but the dusk is before the bedtime
        let bedtime = night.bedtime.flatMap(clockMinutes) ?? 0
        func untilBed(_ i: Item) -> Int? { i.time.flatMap(clockMinutes).map { (bedtime - $0 + 1440) % 1440 } }
        var at = items.firstIndex { $0.time != nil || $0.kind == "pulse" } ?? items.count
        for (n, i) in items.enumerated() where (untilBed(i) ?? .min) >= before { at = max(at, n + 1) }
        return NightBefore(says: says, items: items[..<at] + [item] + items[at...], notSeen: notSeen)
    }

    /// Hours away the minutes mean nothing: to the half hour.
    static func about(_ minutes: Int) -> String {
        minutes < 120 ? by(minutes) : "körülbelül " + by(Int((Double(minutes) / 30).rounded()) * 30)
    }

    /// „8 óra 30 perccel", „3 órával", „40 perccel".
    static func by(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        return h == 0 ? "\(m) perccel" : m == 0 ? "\(h) órával" : "\(h) óra \(m) perccel"
    }
}

/// Where he is, only as exactly as the hour of darkness needs it (a tenth of a degree, about ten kilometres: under a
/// minute's difference). It is kept on the phone and goes nowhere from there.
public struct NightPlace: Codable, Sendable, Equatable {
    public let latitude: Double, longitude: Double
    public init(latitude: Double, longitude: Double) {
        self.latitude = (latitude * 10).rounded() / 10
        self.longitude = (longitude * 10).rounded() / 10
    }
}

/// When it gets dark: the end of civil twilight, the sun six degrees under the horizon, when a street needs its lamps.
public enum SunTimes {
    /// Nil where the sun does not go that deep on the day (a northern summer) or does not come up from it.
    public static func dusk(year: Int, month: Int, day: Int, at place: NightPlace) -> Date? {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .gmt
        guard let noon = c.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) else { return nil }
        let rad = Double.pi / 180
        // the sunrise equation: days since 2000-01-01 12:00 UTC, the sun's mean place, and its real one
        let n = (noon.timeIntervalSince1970 - 946_728_000) / 86_400
        let mean = n + 0.0009 - place.longitude / 360
        let m = (357.5291 + 0.98560028 * mean).truncatingRemainder(dividingBy: 360) * rad
        let centre = 1.9148 * sin(m) + 0.02 * sin(2 * m) + 0.0003 * sin(3 * m)
        let along = (m / rad + centre + 180 + 102.9372).truncatingRemainder(dividingBy: 360) * rad
        let transit = mean + 0.0053 * sin(m) - 0.0069 * sin(2 * along)
        let tilt = asin(sin(along) * sin(23.4397 * rad)), lat = place.latitude * rad
        let hour = (sin(-6 * rad) - sin(lat) * sin(tilt)) / (cos(lat) * cos(tilt))
        guard abs(hour) <= 1 else { return nil }
        return Date(timeIntervalSince1970: 946_728_000 + (transit + acos(hour) / rad / 360) * 86_400)
    }
}

/// The same words with every number held to the one after it („8 óra", „5 ütéssel"): a line never ends between the two.
public func unparted(_ words: String) -> String {
    words.replacingOccurrences(of: #"(\d) (?=\p{L})"#, with: "$1\u{a0}", options: .regularExpression)
}

/// The calendar day before the night's own (the day he woke on).
private func nightEve(_ date: String) -> (year: Int, month: Int, day: Int)? {
    let p = date.split(separator: "-").compactMap { Int($0) }
    var c = Calendar(identifier: .gregorian)
    c.timeZone = .gmt
    guard p.count == 3, let d = c.date(from: DateComponents(year: p[0], month: p[1], day: p[2])),
          let eve = c.date(byAdding: .day, value: -1, to: d) else { return nil }
    let e = c.dateComponents([.year, .month, .day], from: eve)
    return (e.year ?? 0, e.month ?? 0, e.day ?? 0)
}
