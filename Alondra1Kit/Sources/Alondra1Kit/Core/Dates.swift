import Foundation

/// A calendar date without time or zone (todo-v1 `calendarDate`, e.g. 2026-11-21). Never derived from a UTC instant.
public struct CalendarDate: Hashable, Comparable, Sendable, CustomStringConvertible, Codable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year; self.month = month; self.day = day
    }

    /// Strict `yyyy-MM-dd`.
    public init?(_ text: String) {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]),
              (1...12).contains(m), d >= 1, d <= CalendarDate.daysIn(year: y, month: m) else { return nil }
        self.init(year: y, month: m, day: d)
    }

    /// The local date of an instant in a time zone (the device zone by default).
    public init(_ date: Date, in zone: TimeZone = .current) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let c = cal.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    public static func today(_ now: Date = Date(), zone: TimeZone = .current) -> CalendarDate { CalendarDate(now, in: zone) }

    public var description: String { String(format: "%04d-%02d-%02d", year, month, day) }
    public var json: JSONValue { .string(description) }

    public static func < (a: CalendarDate, b: CalendarDate) -> Bool {
        (a.year, a.month, a.day) < (b.year, b.month, b.day)
    }

    static func daysIn(year: Int, month: Int) -> Int {
        switch month {
        case 2: return (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    private static var utc: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }

    /// Midnight UTC of this date; used only for date arithmetic, never stored.
    var utcMidnight: Date { CalendarDate.utc.date(from: DateComponents(year: year, month: month, day: day))! }

    public func adding(days: Int) -> CalendarDate {
        CalendarDate(CalendarDate.utc.date(byAdding: .day, value: days, to: utcMidnight)!, in: TimeZone(identifier: "UTC")!)
    }

    /// Adds months, clamping to the last day of the month (Jan 31 + 1 month = Feb 28), like .NET and java.time.
    public func adding(months: Int) -> CalendarDate {
        let total = year * 12 + (month - 1) + months
        let y = total / 12, m = total % 12 + 1
        return CalendarDate(year: y, month: m, day: min(day, CalendarDate.daysIn(year: y, month: m)))
    }

    public func days(until other: CalendarDate) -> Int {
        Int((other.utcMidnight.timeIntervalSince(utcMidnight) / 86_400).rounded())
    }

    /// 1 = Sunday … 7 = Saturday (Foundation weekday).
    public var weekday: Int { CalendarDate.utc.component(.weekday, from: utcMidnight) }

    /// The start of the local day in a zone (for event overlap checks).
    public func startOfDay(in zone: TimeZone) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return cal.date(from: DateComponents(year: year, month: month, day: day))!
    }

    public func at(_ time: LocalTime) -> LocalDateTime { LocalDateTime(date: self, time: time) }
}

/// A local wall-clock time of day (todo-v1 `localTime`, e.g. 16:00:00).
public struct LocalTime: Hashable, Comparable, Sendable, CustomStringConvertible {
    public let hour: Int
    public let minute: Int
    public let second: Int

    public init(hour: Int, minute: Int, second: Int = 0) {
        self.hour = hour; self.minute = minute; self.second = second
    }

    public init?(_ text: String) {
        let main = text.split(separator: ".").first.map(String.init) ?? text
        let p = main.split(separator: ":").map { Int($0) }
        guard (2...3).contains(p.count), p.allSatisfy({ $0 != nil }) else { return nil }
        let h = p[0]!, m = p[1]!, s = p.count == 3 ? p[2]! : 0
        guard (0...23).contains(h), (0...59).contains(m), (0...59).contains(s) else { return nil }
        self.init(hour: h, minute: m, second: s)
    }

    public init(_ date: Date, in zone: TimeZone = .current) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let c = cal.dateComponents([.hour, .minute, .second], from: date)
        self.init(hour: c.hour!, minute: c.minute!, second: c.second!)
    }

    public var description: String { String(format: "%02d:%02d:%02d", hour, minute, second) }
    public var short: String { String(format: "%02d:%02d", hour, minute) }
    public var secondsOfDay: Int { hour * 3600 + minute * 60 + second }

    public static func < (a: LocalTime, b: LocalTime) -> Bool { a.secondsOfDay < b.secondsOfDay }
}

/// A local wall-clock date and time without offset (todo-v1 `localDateTime`). Follows the device zone and DST.
public struct LocalDateTime: Hashable, Comparable, Sendable, CustomStringConvertible {
    public let date: CalendarDate
    public let time: LocalTime

    public init(date: CalendarDate, time: LocalTime) { self.date = date; self.time = time }

    public init?(_ text: String) {
        let parts = text.split(separator: "T")
        guard parts.count == 2, let d = CalendarDate(String(parts[0])), let t = LocalTime(String(parts[1])),
              String(parts[1]).filter({ $0 == ":" }).count == 2 else { return nil }
        self.init(date: d, time: t)
    }

    public init(_ date: Date, in zone: TimeZone = .current) {
        self.init(date: CalendarDate(date, in: zone), time: LocalTime(date, in: zone))
    }

    public var description: String { "\(date)T\(time)" }

    public static func < (a: LocalDateTime, b: LocalDateTime) -> Bool { (a.date, a.time) < (b.date, b.time) }

    public func adding(days: Int) -> LocalDateTime { LocalDateTime(date: date.adding(days: days), time: time) }

    public func adding(minutes: Int) -> LocalDateTime {
        var total = time.secondsOfDay + minutes * 60
        var d = date
        while total < 0 { total += 86_400; d = d.adding(days: -1) }
        while total >= 86_400 { total -= 86_400; d = d.adding(days: 1) }
        return LocalDateTime(date: d, time: LocalTime(hour: total / 3600, minute: total % 3600 / 60, second: total % 60))
    }

    /// The instant in a zone. A wall-clock time skipped by DST resolves to the next valid time, as the OS scheduler does.
    public func instant(in zone: TimeZone = .current) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let comps = DateComponents(year: date.year, month: date.month, day: date.day, hour: time.hour, minute: time.minute, second: time.second)
        return cal.date(from: comps) ?? date.startOfDay(in: zone)
    }
}

/// UTC instants with an explicit offset (todo-v1 `utcInstant`).
public enum Instant {
    private static let fractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let plain: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    public static func parse(_ text: String?) -> Date? {
        guard let text, !text.isEmpty else { return nil }
        if let d = plain.date(from: text) ?? fractional.date(from: text) { return d }
        // .NET writes up to 7 fractional digits; ISO8601DateFormatter accepts at most 3.
        if let dot = text.firstIndex(of: "."), let end = text[dot...].firstIndex(where: { $0 == "Z" || $0 == "+" || $0 == "-" }) {
            let digits = text[text.index(after: dot)..<end].prefix(3)
            return fractional.date(from: String(text[..<dot]) + "." + digits + String(text[end...]))
        }
        return nil
    }

    /// `2026-11-21T09:54:00Z` (seconds precision, UTC).
    public static func format(_ date: Date) -> String { plain.string(from: date) }

    public static func json(_ date: Date) -> JSONValue { .string(format(date)) }
}
