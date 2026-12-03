import Foundation

/// A place on Earth in degrees. Comes from the city he types (Open-Meteo's geocoder, once) and stays on the phone.
public struct Coord: Codable, Hashable, Sendable {
    public let lat: Double, lon: Double
    public init(lat: Double, lon: Double) { self.lat = lat; self.lon = lon }
}

/// Sunrise and sunset from coordinates, with NOAA's solar formula (spec §4.1): no network, good to about a minute.
public enum SunTimes {
    /// Today's sunrise for `date`'s calendar day in `timeZone`; nil on a polar day or night.
    public static func rise(for date: Date, at c: Coord, timeZone: TimeZone = .current) -> Date? { event(date, c, timeZone, rising: true) }
    public static func set(for date: Date, at c: Coord, timeZone: TimeZone = .current) -> Date? { event(date, c, timeZone, rising: false) }

    /// Both as local hours (4.77 = 4:46), what the living scene's clock takes.
    public static func hours(for date: Date, at c: Coord, timeZone: TimeZone = .current) -> (rise: Float, set: Float)? {
        guard let r = rise(for: date, at: c, timeZone: timeZone), let s = set(for: date, at: c, timeZone: timeZone) else { return nil }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
        let start = cal.startOfDay(for: date)
        return (Float(r.timeIntervalSince(start) / 3600), Float(s.timeIntervalSince(start) / 3600))
    }

    private static func event(_ date: Date, _ c: Coord, _ tz: TimeZone, rising: Bool) -> Date? {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        let start = cal.startOfDay(for: date)
        // Julian day at local noon, then the solar position (NOAA spreadsheet equations).
        let noonUTC = start.addingTimeInterval(12 * 3600)
        let jd = noonUTC.timeIntervalSince1970 / 86400 + 2440587.5
        let t = (jd - 2451545) / 36525
        let l0 = (280.46646 + t * (36000.76983 + t * 0.0003032)).truncatingRemainder(dividingBy: 360)
        let m = 357.52911 + t * (35999.05029 - 0.0001537 * t)
        let e = 0.016708634 - t * (0.000042037 + 0.0000001267 * t)
        let mr = m * .pi / 180
        let center = sin(mr) * (1.914602 - t * (0.004817 + 0.000014 * t)) + sin(2 * mr) * (0.019993 - 0.000101 * t) + sin(3 * mr) * 0.000289
        let trueLong = l0 + center
        let omega = 125.04 - 1934.136 * t
        let lambda = trueLong - 0.00569 - 0.00478 * sin(omega * .pi / 180)
        let eps0 = 23 + (26 + (21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))) / 60) / 60
        let eps = eps0 + 0.00256 * cos(omega * .pi / 180)
        let decl = asin(sin(eps * .pi / 180) * sin(lambda * .pi / 180))
        let y = pow(tan(eps * .pi / 360), 2)
        let l0r = l0 * .pi / 180
        let eqTime = 4 * (y * sin(2 * l0r) - 2 * e * sin(mr) + 4 * e * y * sin(mr) * cos(2 * l0r)
                          - 0.5 * y * y * sin(4 * l0r) - 1.25 * e * e * sin(2 * mr)) * 180 / .pi
        let lat = c.lat * .pi / 180
        let cosH = (cos(90.833 * .pi / 180) - sin(lat) * sin(decl)) / (cos(lat) * cos(decl))
        guard cosH >= -1, cosH <= 1 else { return nil }
        let ha = acos(cosH) * 180 / .pi
        let noonMinUTC = 720 - 4 * c.lon - eqTime
        let minutesUTC = rising ? noonMinUTC - 4 * ha : noonMinUTC + 4 * ha
        // Minutes from UTC midnight of the local calendar day.
        var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(identifier: "UTC")!
        let ymd = cal.dateComponents([.year, .month, .day], from: date)
        guard let utcMidnight = utc.date(from: ymd) else { return nil }
        return utcMidnight.addingTimeInterval(minutesUTC * 60)
    }
}
