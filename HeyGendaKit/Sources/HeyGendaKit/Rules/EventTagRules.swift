import CryptoKit
import Foundation

public enum EventError: String, Error, Sendable {
    case emptyTitle = "Add a title"
    case endBeforeStart = "The end must be after the start"
    case missingTime = "Choose a start and end"
}

public enum CalendarFilter: String, CaseIterable, Sendable, Identifiable {
    case both = "Both", events = "Events", tasks = "Tasks"
    public var id: String { rawValue }
}

public enum EventRules {
    /// All-day reminders count from 09:00 local on the start date.
    public static let allDayReminderBase = LocalTime(hour: 9, minute: 0)

    public static func validate(_ e: CalendarEvent) -> EventError? {
        if e.title.trimmingCharacters(in: .whitespaces).isEmpty { return .emptyTitle }
        if e.allDay {
            guard let s = e.startDate, let end = e.endDate else { return .missingTime }
            return end < s ? .endBeforeStart : nil
        }
        guard let s = e.startUtc, let end = e.endUtc else { return .missingTime }
        return end < s ? .endBeforeStart : nil
    }

    /// Whether the event is visible on `date` in the device zone. All-day events use dates only and never shift.
    public static func occurs(_ e: CalendarEvent, on date: CalendarDate, zone: TimeZone = .current) -> Bool {
        if e.allDay {
            guard let s = e.startDate else { return false }
            let end = e.endDate ?? s
            return date >= s && date <= end
        }
        guard let s = e.startUtc else { return false }
        let end = e.endUtc ?? s
        let dayStart = date.startOfDay(in: zone), dayEnd = date.adding(days: 1).startOfDay(in: zone)
        if s == end { return s >= dayStart && s < dayEnd }
        return s < dayEnd && end > dayStart
    }

    /// Local wall-clock moment the reminder fires, or nil without a reminder.
    public static func reminderTime(_ e: CalendarEvent, zone: TimeZone = .current) -> LocalDateTime? {
        guard let minutes = e.reminderMinutes else { return nil }
        let base: LocalDateTime
        if e.allDay {
            guard let s = e.startDate else { return nil }
            base = s.at(allDayReminderBase)
        } else {
            guard let s = e.startUtc else { return nil }
            base = LocalDateTime(s, in: zone)
        }
        return base.adding(minutes: -minutes)
    }

    public static func sortKey(_ e: CalendarEvent, zone: TimeZone = .current) -> Date {
        e.allDay ? (e.startDate?.startOfDay(in: zone) ?? .distantPast) : (e.startUtc ?? .distantPast)
    }

    /// Moving the start keeps the duration (CAL-EDIT-04).
    public static func movingStart(of e: CalendarEvent, to newStart: Date) -> CalendarEvent {
        var out = e
        guard let s = e.startUtc, let end = e.endUtc else { return e }
        out.setTimed(start: newStart, end: newStart.addingTimeInterval(end.timeIntervalSince(s)), zone: TimeZone(identifier: e.timeZone) ?? .current)
        return out
    }
}

public struct TagError: Error, LocalizedError, Sendable {
    public let message: String
    public var errorDescription: String? { message }
}

/// Tags: the same rules as the cloud (internal/tasks/tags.go), Windows, Android and the Web app.
public enum TagRules {
    public static let maxName = 64
    public static let maxTags = 500
    public static let maxPerItem = 50
    public static let colors = ["gray", "red", "orange", "yellow", "green", "teal", "blue", "purple", "pink"]

    /// The name as stored: trimmed and NFC.
    public static func cleanName(_ raw: String) throws -> String {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping
        if name.isEmpty { throw TagError(message: "Enter a name for the tag.") }
        if name.unicodeScalars.count > maxName { throw TagError(message: "Tag names can be at most \(maxName) characters.") }
        if name.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }) { throw TagError(message: "Tag names can't contain control characters.") }
        return name
    }

    /// The uniqueness key: NFC and case-folded (with the full folds the cloud applies, such as ß → ss).
    public static func nameKey(_ name: String) -> String {
        let lower = name.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping.lowercased()
        return lower.replacingOccurrences(of: "ß", with: "ss").replacingOccurrences(of: "ẞ", with: "ss")
            .replacingOccurrences(of: "ς", with: "σ").precomposedStringWithCanonicalMapping
    }

    /// 'tl_' + the first 40 characters of base64url(SHA-256(tagId U+001F objectType U+001F objectRef)).
    public static func linkId(tagId: String, objectType: String, objectRef: String) -> String {
        let digest = SHA256.hash(data: Data("\(tagId)\u{1F}\(objectType)\u{1F}\(objectRef)".utf8))
        let b64 = Data(digest).base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return "tl_" + b64.prefix(40)
    }

    /// Usage in words for Settings and the delete prompt: "2 tasks, 1 note".
    public static func describeUsage(_ counts: [String: Int]) -> String {
        let words = [("task", "task", "tasks"), ("note", "note", "notes"), ("event", "event", "events"), ("mail", "message", "messages")]
        let parts = words.compactMap { type, one, many -> String? in
            guard let c = counts[type], c > 0 else { return nil }
            return "\(c) \(c == 1 ? one : many)"
        }
        return parts.isEmpty ? "Not used yet" : parts.joined(separator: ", ")
    }
}

/// Formatting shared by both apps (always in the user's locale and zone).
public enum Format {
    public static func mediumDate(_ d: CalendarDate) -> String {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMM d, yyyy")
        f.timeZone = TimeZone(identifier: "UTC")
        return f.string(from: d.utcMidnight)
    }

    /// "Today", "Tomorrow", "Yesterday", "Mon, Nov 23" or "Mon, Nov 23, 2027".
    public static func relativeDay(_ d: CalendarDate, today: CalendarDate) -> String {
        switch today.days(until: d) {
        case 0: return "Today"
        case 1: return "Tomorrow"
        case -1: return "Yesterday"
        default:
            let f = DateFormatter()
            f.setLocalizedDateFormatFromTemplate(d.year == today.year ? "EEE MMM d" : "EEE MMM d yyyy")
            f.timeZone = TimeZone(identifier: "UTC")
            return f.string(from: d.utcMidnight)
        }
    }

    public static func longDay(_ d: CalendarDate) -> String {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("EEEE MMMM d")
        f.timeZone = TimeZone(identifier: "UTC")
        return f.string(from: d.utcMidnight)
    }

    public static func monthTitle(_ d: CalendarDate) -> String {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMMM yyyy")
        f.timeZone = TimeZone(identifier: "UTC")
        return f.string(from: d.utcMidnight)
    }

    public static func time(_ t: LocalTime, use24h: Bool? = nil) -> String {
        let f = DateFormatter()
        if let use24h { f.dateFormat = use24h ? "HH:mm" : "h:mm a" } else { f.timeStyle = .short }
        f.timeZone = TimeZone(identifier: "UTC")
        return f.string(from: CalendarDate(year: 2000, month: 1, day: 1).utcMidnight.addingTimeInterval(TimeInterval(t.secondsOfDay)))
    }

    public static func time(_ d: Date, zone: TimeZone = .current) -> String {
        time(LocalTime(d, in: zone))
    }

    public static func bytes(_ n: Int64) -> String { ByteCountFormatter.string(fromByteCount: n, countStyle: .file) }
}
