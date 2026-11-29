import Foundation

/// Repeats with the Windows semantics (Core/Tasks/Recurrence, normative), ported like Android's `Recurrence`.
public enum Recurrence {
    /// The first occurrence strictly after `current`, or nil when the series has ended. Deterministic.
    public static func next(_ rule: RecurrenceRule, after current: CalendarDate) -> CalendarDate? {
        let interval = max(1, rule.interval)
        let anchor = rule.anchor ?? current
        let next: CalendarDate
        switch rule.frequency {
        case .daily: next = current.adding(days: interval)
        case .weekly: next = rule.daysOfWeek.isEmpty ? current.adding(days: 7 * interval) : nextWeekly(rule.daysOfWeek, interval, anchor, current)
        case .monthly: next = nextByMonths(anchor, current, interval)
        case .yearly: next = nextByMonths(anchor, current, interval * 12)
        }
        if let until = rule.until, next > until { return nil }
        return next
    }

    /// Monday of the date's ISO week.
    public static func weekStart(_ d: CalendarDate) -> CalendarDate {
        let isoDay = (d.weekday + 5) % 7 + 1 // Monday = 1 … Sunday = 7
        return d.adding(days: -(isoDay - 1))
    }

    private static func nextWeekly(_ days: Set<Weekday>, _ interval: Int, _ anchor: CalendarDate, _ current: CalendarDate) -> CalendarDate {
        let anchorWeek = weekStart(anchor)
        for offset in 1...(7 * interval + 7) {
            let candidate = current.adding(days: offset)
            guard days.contains(Weekday(number: candidate.weekday)) else { continue }
            let weeks = anchorWeek.days(until: weekStart(candidate)) / 7
            if weeks % interval == 0 { return candidate }
        }
        return current.adding(days: 7 * interval)
    }

    private static func nextByMonths(_ anchor: CalendarDate, _ current: CalendarDate, _ step: Int) -> CalendarDate {
        let months = (current.year - anchor.year) * 12 + current.month - anchor.month
        var k = max(0, months - months % step)
        for _ in 0..<4 {
            let candidate = anchor.adding(months: k) // clamps to the month's last day, like the Windows app
            if candidate > current { return candidate }
            k += step
        }
        return current.adding(months: step)
    }

    public static func describe(_ rule: RecurrenceRule?) -> String {
        guard let rule else { return "" }
        let every = max(1, rule.interval)
        var text: String
        switch rule.frequency {
        case .daily: text = every == 1 ? "Daily" : "Every \(every) days"
        case .weekly: text = every == 1 ? "Weekly" : "Every \(every) weeks"
        case .monthly: text = every == 1 ? "Monthly" : "Every \(every) months"
        case .yearly: text = every == 1 ? "Yearly" : "Every \(every) years"
        }
        if rule.frequency == .weekly, !rule.daysOfWeek.isEmpty {
            let isoOrder: (Weekday) -> Int = { ($0.number + 5) % 7 }
            text += " on " + rule.daysOfWeek.sorted { isoOrder($0) < isoOrder($1) }.map(\.short).joined(separator: ", ")
        }
        if let until = rule.until { text += " until " + Format.mediumDate(until) }
        return text
    }

    /// Presets offered in the editor (same as Android): daily, weekdays, weekly, monthly, yearly.
    public static func preset(_ name: String, from date: CalendarDate) -> RecurrenceRule? {
        switch name {
        case "Daily": return RecurrenceRule(frequency: .daily, anchor: date)
        case "Weekdays": return RecurrenceRule(frequency: .weekly, daysOfWeek: [.monday, .tuesday, .wednesday, .thursday, .friday], anchor: date)
        case "Weekly": return RecurrenceRule(frequency: .weekly, daysOfWeek: [Weekday(number: date.weekday)], anchor: date)
        case "Monthly": return RecurrenceRule(frequency: .monthly, anchor: date)
        case "Yearly": return RecurrenceRule(frequency: .yearly, anchor: date)
        default: return nil
        }
    }
}

public enum TaskCompletion {
    /// Completes a task (Windows semantics): one completion record per completion; a repeating task with a due date
    /// stays one record and moves to its next occurrence (start date and reminders move by the same number of days,
    /// steps reset, it leaves today's My Day); otherwise it is marked completed. Applied once, atomically, by the caller.
    public static func complete(_ task: TodoTask, now: Date, today: CalendarDate, newId: () -> String = Ids.newId) -> (TodoTask, CompletionRecord) {
        let record = CompletionRecord(id: newId(), task: task, completedUtc: now)
        var t = task
        if let rule = task.recurrence, let due = task.dueDate, let next = Recurrence.next(rule, after: due) {
            let shift = due.days(until: next)
            t.dueDate = next
            t.startDate = task.startDate?.adding(days: shift)
            t.reminders = task.reminders.map { r in
                var r2 = TaskReminder(json: r.json.filter { !TaskReminder.deviceLocalKeys.contains($0.key) })
                r2.at = r.at?.adding(days: shift)
                return r2
            }
            t.subtasks = task.subtasks.map { s in var s2 = s; s2.completed = false; s2.completedUtc = nil; return s2 }
            if task.myDayDate == today { t.myDayDate = nil }
            t.completed = false
            t.completedUtc = nil
        } else {
            t.completed = true
            t.completedUtc = now
        }
        t.modifiedUtc = now
        return (t, record)
    }
}

public enum SmartView: String, CaseIterable, Sendable, Identifiable {
    case myDay = "My Day", important = "Important", planned = "Planned", upcoming = "Upcoming", overdue = "Overdue"
    case all = "All Tasks", completed = "Completed", unscheduled = "Unscheduled"
    public var id: String { rawValue }
    public var title: String { rawValue }
    public var symbol: String {
        switch self {
        case .myDay: return "sun.max"
        case .important: return "star"
        case .planned: return "calendar"
        case .upcoming: return "clock"
        case .overdue: return "exclamationmark.triangle"
        case .all: return "checklist"
        case .completed: return "checkmark"
        case .unscheduled: return "calendar.badge.minus"
        }
    }
}

public enum TaskSort: String, CaseIterable, Sendable, Identifiable {
    case manual = "My order", dueDate = "Due date", importance = "Importance", created = "Created", title = "Title"
    public var id: String { rawValue }
}

public enum StatusFilter: String, CaseIterable, Sendable, Identifiable {
    case open = "Open", all = "All", completed = "Completed"
    public var id: String { rawValue }
}

/// Smart-view semantics, the same as Windows and Android:
/// My Day: open, My Day date is today (explicit only). Important: open, starred. Planned: open with a due date.
/// Upcoming: open, due after today. Overdue: open, due before today, or due today at a time that has passed.
/// Unscheduled: open, no due date. All Tasks: by status filter. Completed: completed, newest first.
public enum TaskRules {
    public static func isOverdue(_ t: TodoTask, now: Date, zone: TimeZone = .current) -> Bool {
        guard !t.completed, let due = t.dueDate else { return false }
        let today = CalendarDate(now, in: zone)
        if due < today { return true }
        if due == today, let time = t.dueTime { return time < LocalTime(now, in: zone) }
        return false
    }

    public static func matches(_ view: SmartView, _ t: TodoTask, now: Date, status: StatusFilter = .open, zone: TimeZone = .current) -> Bool {
        let today = CalendarDate(now, in: zone)
        switch view {
        case .myDay: return !t.completed && t.myDayDate == today
        case .important: return !t.completed && t.important
        case .planned: return !t.completed && t.dueDate != nil
        case .upcoming: return !t.completed && (t.dueDate.map { $0 > today } ?? false)
        case .overdue: return isOverdue(t, now: now, zone: zone)
        case .unscheduled: return !t.completed && t.dueDate == nil
        case .completed: return t.completed
        case .all: return statusMatches(t, status)
        }
    }

    public static func statusMatches(_ t: TodoTask, _ status: StatusFilter) -> Bool {
        switch status {
        case .open: return !t.completed
        case .completed: return t.completed
        case .all: return true
        }
    }

    public static func select(_ view: SmartView, _ tasks: [TodoTask], now: Date, sort: TaskSort, status: StatusFilter = .open, zone: TimeZone = .current) -> [TodoTask] {
        let selected = tasks.filter { matches(view, $0, now: now, status: status, zone: zone) }
        if view == .completed { return selected.sorted { ($0.completedUtc ?? .distantPast) > ($1.completedUtc ?? .distantPast) } }
        return self.sort(selected, by: sort)
    }

    public static func sort(_ tasks: [TodoTask], by sort: TaskSort, descending: Bool = false) -> [TodoTask] {
        func nilsLast<T: Comparable>(_ a: T?, _ b: T?) -> Bool? {
            switch (a, b) {
            case let (x?, y?): return x == y ? nil : x < y
            case (nil, _?): return false
            case (_?, nil): return true
            default: return nil
            }
        }
        let sorted = tasks.sorted { a, b in
            if a.completed != b.completed { return !a.completed }
            var r: Bool?
            switch sort {
            case .manual: r = a.position == b.position ? nil : a.position < b.position
            case .dueDate: r = nilsLast(a.dueDate, b.dueDate) ?? nilsLast(a.dueTime, b.dueTime) ?? nilsLast(a.createdUtc, b.createdUtc)
            case .importance: r = a.important != b.important ? a.important : (nilsLast(a.dueDate, b.dueDate) ?? nilsLast(a.createdUtc, b.createdUtc))
            case .created: r = nilsLast(b.createdUtc, a.createdUtc)
            case .title:
                let c = a.title.localizedCaseInsensitiveCompare(b.title)
                r = c == .orderedSame ? nil : c == .orderedAscending
            }
            return r ?? (a.id < b.id)
        }
        return descending ? sorted.reversed() : sorted
    }

    /// Counts next to each destination, computed from the same rules as the lists so they always agree.
    public static func counts(_ tasks: [TodoTask], now: Date, zone: TimeZone = .current) -> [SmartView: Int] {
        var out: [SmartView: Int] = [:]
        for v in SmartView.allCases { out[v] = tasks.filter { matches(v, $0, now: now, zone: zone) }.count }
        return out
    }

    public static func listCounts(_ tasks: [TodoTask]) -> [String: Int] {
        tasks.filter { !$0.completed }.reduce(into: [:]) { $0[$1.listId, default: 0] += 1 }
    }

    /// Trimmed title, or nil when invalid (empty or longer than 500 characters).
    public static func cleanTitle(_ raw: String) -> String? {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty || t.count > TodoTask.titleMax ? nil : t
    }
}

/// Three-way merge of a task's attachments after a sync conflict (shared rule:
/// alondra1-backend contract/fixtures/todo-v1/merge-attachments.json).
public enum AttachmentMerge {
    public static func merge(base: [JSONValue]?, local: [JSONValue]?, remote: [JSONValue]?) -> [JSONValue] {
        func items(_ a: [JSONValue]?) -> [JSONObject] { (a ?? []).compactMap(\.object) }
        let baseIds = Set(items(base).compactMap { $0.string("id") })
        let localItems = items(local)
        let localIds = Set(localItems.compactMap { $0.string("id") })
        let removedHere = baseIds.subtracting(localIds)
        var result = items(remote).filter { r in r.string("id").map { !removedHere.contains($0) } ?? true }
        for added in localItems where added.string("id").map({ !baseIds.contains($0) }) == true {
            if result.contains(where: { r in r.string("id") == added.string("id") || (r.string("sha256") != nil && r.string("sha256") == added.string("sha256")) }) { continue }
            result.append(added)
        }
        return result.map(JSONValue.object)
    }

    public static func sameIds(_ a: [JSONValue]?, _ b: [JSONValue]?) -> Bool {
        (a ?? []).map { $0.object?.string("id") } == (b ?? []).map { $0.object?.string("id") }
    }
}
