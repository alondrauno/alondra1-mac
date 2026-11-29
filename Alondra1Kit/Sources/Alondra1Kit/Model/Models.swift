import Foundation

/// Synced object kinds, named as on the wire (`resource_type` in /v1/sync). The order is the push order:
/// parents first, tags after everything they can label, links last (same as Android and Windows).
public enum Kind: String, CaseIterable, Sendable, Codable {
    case group, list, task
    case noteFolder = "note_folder"
    case note, event, tag
    case tagLink = "tag_link"

    /// Key of the object inside a record envelope (`{id, version, …, task: {...}}`).
    public var envelopeKey: String { rawValue }

    public var pushOrder: Int { Kind.allCases.firstIndex(of: self)! }
}

public enum Ids {
    /// 32 lowercase hex characters, like the Windows app (Guid "n").
    public static func newId() -> String { UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased() }
}

/// Common shape of every stored object: its contract JSON, edited in place so unknown keys survive.
public protocol ContractObject: Identifiable, Hashable, Sendable {
    static var kind: Kind { get }
    var json: JSONObject { get set }
    init(json: JSONObject)
}

public extension ContractObject {
    var id: String { json.string("id") ?? "" }
}

// MARK: - To-do (todo-v1)

public struct ListGroup: ContractObject {
    public static let kind = Kind.group
    public var json: JSONObject
    public init(json: JSONObject) { self.json = json }
    public init(id: String = Ids.newId(), name: String, position: Double) {
        json = ["id": .string(id), "name": .string(name), "position": .double(position), "collapsed": false]
    }
    public var name: String { get { json.string("name") ?? "" } set { json["name"] = .string(newValue) } }
    public var position: Double { get { json.double("position") ?? 0 } set { json["position"] = .double(newValue) } }
    /// Presentation preference; device-local in cloud sync.
    public var collapsed: Bool { get { json.bool("collapsed") ?? false } set { json["collapsed"] = .bool(newValue) } }
}

public struct TaskList: ContractObject {
    public static let kind = Kind.list
    public var json: JSONObject
    public init(json: JSONObject) { self.json = json }
    public init(id: String = Ids.newId(), name: String, position: Double, isDefault: Bool = false, now: Date = Date()) {
        json = ["id": .string(id), "name": .string(name), "tintBackground": false, "position": .double(position),
                "isDefault": .bool(isDefault), "createdUtc": Instant.json(now)]
    }
    public var name: String { get { json.string("name") ?? "" } set { json["name"] = .string(newValue) } }
    public var groupId: String? { get { json.string("groupId") } set { json.put("groupId", newValue) } }
    public var color: String? { get { json.string("color") } set { json.put("color", newValue) } }
    public var tintBackground: Bool { get { json.bool("tintBackground") ?? false } set { json["tintBackground"] = .bool(newValue) } }
    public var position: Double { get { json.double("position") ?? 0 } set { json["position"] = .double(newValue) } }
    public var isDefault: Bool { get { json.bool("isDefault") ?? false } set { json["isDefault"] = .bool(newValue) } }
}

public enum Weekday: String, CaseIterable, Sendable, Codable {
    case sunday = "Sunday", monday = "Monday", tuesday = "Tuesday", wednesday = "Wednesday", thursday = "Thursday", friday = "Friday", saturday = "Saturday"
    /// 1 = Sunday … 7 = Saturday.
    public var number: Int { Weekday.allCases.firstIndex(of: self)! + 1 }
    public init(number: Int) { self = Weekday.allCases[(number - 1 + 7) % 7] }
    public var short: String { String(rawValue.prefix(3)) }
}

public enum Frequency: String, CaseIterable, Sendable, Codable { case daily = "Daily", weekly = "Weekly", monthly = "Monthly", yearly = "Yearly" }

public struct RecurrenceRule: Hashable, Sendable {
    public var frequency: Frequency
    public var interval: Int
    public var daysOfWeek: Set<Weekday>
    public var until: CalendarDate?
    /// First date of the series: monthly and yearly repeats count from it, so Jan 31 -> Feb 28 -> Mar 31.
    public var anchor: CalendarDate?

    public init(frequency: Frequency, interval: Int = 1, daysOfWeek: Set<Weekday> = [], until: CalendarDate? = nil, anchor: CalendarDate? = nil) {
        self.frequency = frequency; self.interval = interval; self.daysOfWeek = daysOfWeek; self.until = until; self.anchor = anchor
    }

    public init?(json: JSONObject?) {
        guard let json, let f = json.string("frequency").flatMap(Frequency.init(rawValue:)) else { return nil }
        frequency = f
        interval = Int(json.int("interval") ?? 1)
        daysOfWeek = Set((json.array("daysOfWeek") ?? []).compactMap { $0.string.flatMap(Weekday.init(rawValue:)) })
        until = json.string("until").flatMap(CalendarDate.init)
        anchor = json.string("anchor").flatMap(CalendarDate.init)
    }

    /// Contract JSON, keeping keys of the previous rule this app does not know.
    public func json(previous: JSONObject? = nil) -> JSONObject {
        var o = previous ?? [:]
        o["frequency"] = .string(frequency.rawValue)
        o["interval"] = .int(Int64(max(1, interval)))
        o["daysOfWeek"] = .array(daysOfWeek.sorted { $0.number < $1.number }.map { .string($0.rawValue) })
        o.put("until", until?.json)
        o.put("anchor", anchor?.json)
        return o
    }
}

public struct Subtask: Hashable, Sendable, Identifiable {
    public var json: JSONObject
    public init(json: JSONObject) { self.json = json }
    public init(id: String = Ids.newId(), title: String) { json = ["id": .string(id), "title": .string(title), "completed": false] }
    public var id: String { json.string("id") ?? "" }
    public var title: String { get { json.string("title") ?? "" } set { json["title"] = .string(newValue) } }
    public var completed: Bool { get { json.bool("completed") ?? false } set { json["completed"] = .bool(newValue) } }
    public var completedUtc: Date? { get { Instant.parse(json.string("completedUtc")) } set { json.put("completedUtc", newValue.map(Instant.json)) } }
}

public struct TaskReminder: Hashable, Sendable, Identifiable {
    public var json: JSONObject
    public init(json: JSONObject) { self.json = json }
    public init(id: String = Ids.newId(), at: LocalDateTime) { json = ["id": .string(id), "at": .string(at.description)] }
    public var id: String { json.string("id") ?? "" }
    public var at: LocalDateTime? { get { json.string("at").flatMap(LocalDateTime.init) } set { json.put("at", newValue?.description) } }
    /// Device-local delivery state (never part of the shared definition).
    public static let deviceLocalKeys = ["deliveredFor", "dismissed", "snoozedUntilUtc"]
}

public struct TaskAttachment: Hashable, Sendable, Identifiable {
    public var json: JSONObject
    public init(json: JSONObject) { self.json = json }
    public var id: String { json.string("id") ?? "" }
    public var fileName: String { json.string("fileName") ?? "file" }
    public var size: Int64? { json.int("size") }
    public var sha256: String? { json.string("sha256") }
    public var mediaType: String? { json.string("mediaType") }
    public var relativePath: String? { json.string("relativePath") }
}

public struct TodoTask: ContractObject {
    public static let kind = Kind.task
    public static let titleMax = 500
    public var json: JSONObject
    public init(json: JSONObject) { self.json = json }
    public init(id: String = Ids.newId(), listId: String, title: String, position: Double, now: Date = Date()) {
        json = ["id": .string(id), "listId": .string(listId), "title": .string(title), "notes": "", "completed": false,
                "important": false, "position": .double(position), "createdUtc": Instant.json(now), "modifiedUtc": Instant.json(now),
                "reminders": [], "subtasks": [], "attachments": []]
    }

    public var listId: String { get { json.string("listId") ?? "" } set { json["listId"] = .string(newValue) } }
    public var title: String { get { json.string("title") ?? "" } set { json["title"] = .string(newValue) } }
    public var notes: String { get { json.string("notes") ?? "" } set { json["notes"] = .string(newValue) } }
    public var completed: Bool { get { json.bool("completed") ?? false } set { json["completed"] = .bool(newValue) } }
    public var important: Bool { get { json.bool("important") ?? false } set { json["important"] = .bool(newValue) } }
    public var position: Double { get { json.double("position") ?? 0 } set { json["position"] = .double(newValue) } }
    public var createdUtc: Date? { Instant.parse(json.string("createdUtc")) }
    public var modifiedUtc: Date? { get { Instant.parse(json.string("modifiedUtc")) } set { json.put("modifiedUtc", newValue.map(Instant.json)) } }
    public var completedUtc: Date? { get { Instant.parse(json.string("completedUtc")) } set { json.put("completedUtc", newValue.map(Instant.json)) } }
    public var startDate: CalendarDate? { get { json.string("startDate").flatMap(CalendarDate.init) } set { json.put("startDate", newValue?.json) } }
    public var dueDate: CalendarDate? { get { json.string("dueDate").flatMap(CalendarDate.init) } set { json.put("dueDate", newValue?.json) } }
    public var dueTime: LocalTime? { get { json.string("dueTime").flatMap(LocalTime.init) } set { json.put("dueTime", newValue?.description) } }
    public var myDayDate: CalendarDate? { get { json.string("myDayDate").flatMap(CalendarDate.init) } set { json.put("myDayDate", newValue?.json) } }
    public var sourceNoteId: String? { get { json.string("sourceNoteId") } set { json.put("sourceNoteId", newValue) } }

    public var recurrence: RecurrenceRule? {
        get { RecurrenceRule(json: json.object("recurrence")) }
        set { json.put("recurrence", newValue.map { .object($0.json(previous: json.object("recurrence"))) }) }
    }

    public var subtasks: [Subtask] {
        get { (json.array("subtasks") ?? []).compactMap { $0.object.map(Subtask.init(json:)) } }
        set { json["subtasks"] = .array(newValue.map { .object($0.json) }) }
    }

    public var reminders: [TaskReminder] {
        get { (json.array("reminders") ?? []).compactMap { $0.object.map(TaskReminder.init(json:)) } }
        set { json["reminders"] = .array(newValue.map { .object($0.json) }) }
    }

    public var attachments: [TaskAttachment] {
        get { (json.array("attachments") ?? []).compactMap { $0.object.map(TaskAttachment.init(json:)) } }
        set { json["attachments"] = .array(newValue.map { .object($0.json) }) }
    }

    /// Steps done / total, for the progress bar on task cards.
    public var stepProgress: (done: Int, total: Int) {
        let s = subtasks
        return (s.filter(\.completed).count, s.count)
    }
}

public struct CompletionRecord: Hashable, Sendable, Identifiable {
    public var json: JSONObject
    public init(json: JSONObject) { self.json = json }
    public init(id: String = Ids.newId(), task: TodoTask, completedUtc: Date) {
        json = ["id": .string(id), "taskId": .string(task.id), "title": .string(task.title), "listId": .string(task.listId),
                "completedUtc": Instant.json(completedUtc)]
        json.put("occurrenceDate", task.dueDate?.json)
    }
    public var id: String { json.string("id") ?? "" }
    public var taskId: String { json.string("taskId") ?? "" }
    public var completedUtc: Date? { Instant.parse(json.string("completedUtc")) }
}

// MARK: - Notes (notes-v1, note-folders-v1)

public struct NoteLink: Hashable, Sendable {
    public var type: String
    public var id: String
    public var label: String?
    public init(type: String, id: String, label: String? = nil) { self.type = type; self.id = id; self.label = label }
    var json: JSONValue {
        var o: JSONObject = ["type": .string(type), "id": .string(id)]
        o.put("label", label)
        return .object(o)
    }
}

public struct Note: ContractObject {
    public static let kind = Kind.note
    public var json: JSONObject
    public init(json: JSONObject) { self.json = json }
    public init(id: String = Ids.newId(), title: String = "", folderId: String? = nil, doc: JSONObject? = nil, body: String = "", now: Date = Date()) {
        json = ["id": .string(id), "title": .string(title), "body": .string(body), "pinned": false, "favorite": false,
                "assets": [], "links": [], "createdUtc": Instant.json(now), "modifiedUtc": Instant.json(now)]
        json.put("folderId", folderId)
        json.put("doc", doc.map(JSONValue.object) ?? .object(NoteDocument.paragraphs(body)))
    }
    public var title: String { get { json.string("title") ?? "" } set { json["title"] = .string(newValue) } }
    public var body: String { get { json.string("body") ?? "" } set { json["body"] = .string(newValue) } }
    public var doc: JSONObject? { get { json.object("doc") } set { json.put("doc", newValue.map(JSONValue.object)) } }
    public var folderId: String? { get { json.string("folderId") } set { json.put("folderId", newValue) } }
    public var pinned: Bool { get { json.bool("pinned") ?? false } set { json["pinned"] = .bool(newValue) } }
    public var favorite: Bool { get { json.bool("favorite") ?? false } set { json["favorite"] = .bool(newValue) } }
    public var archivedUtc: Date? { get { Instant.parse(json.string("archivedUtc")) } set { json.put("archivedUtc", newValue.map(Instant.json)) } }
    public var trashedUtc: Date? { get { Instant.parse(json.string("trashedUtc")) } set { json.put("trashedUtc", newValue.map(Instant.json)) } }
    public var createdUtc: Date? { Instant.parse(json.string("createdUtc")) }
    public var modifiedUtc: Date? { get { Instant.parse(json.string("modifiedUtc")) } set { json.put("modifiedUtc", newValue.map(Instant.json)) } }
    public var assets: [String] {
        get { (json.array("assets") ?? []).compactMap(\.string) }
        set { json["assets"] = .array(Array(NSOrderedSet(array: newValue)).compactMap { ($0 as? String).map(JSONValue.string) }) }
    }
    public var links: [NoteLink] {
        get {
            (json.array("links") ?? []).compactMap { v in
                guard let o = v.object, let t = o.string("type"), let i = o.string("id") else { return nil }
                return NoteLink(type: t, id: i, label: o.string("label"))
            }
        }
        set { json["links"] = .array(newValue.map(\.json)) }
    }
    public var displayTitle: String { NoteRules.displayTitle(title: title, body: body) }
    public var isRich: Bool { doc != nil }
}

public struct NoteFolder: ContractObject {
    public static let kind = Kind.noteFolder
    public var json: JSONObject
    public init(json: JSONObject) { self.json = json }
    public init(id: String = Ids.newId(), name: String, parentId: String? = nil, position: Double = 0, now: Date = Date()) {
        json = ["id": .string(id), "name": .string(name), "position": .double(position), "createdUtc": Instant.json(now), "modifiedUtc": Instant.json(now)]
        json.put("parentId", parentId)
    }
    public var name: String { get { json.string("name") ?? "" } set { json["name"] = .string(newValue) } }
    public var parentId: String? { json.string("parentId") }
    public var position: Double { json.double("position") ?? 0 }
}

// MARK: - Calendar (calendar-v1)

public struct CalendarEvent: ContractObject {
    public static let kind = Kind.event
    public var json: JSONObject
    public init(json: JSONObject) { self.json = json }

    public static func timed(id: String = Ids.newId(), title: String, start: Date, end: Date, zone: TimeZone = .current, now: Date = Date()) -> CalendarEvent {
        CalendarEvent(json: ["id": .string(id), "title": .string(title), "allDay": false, "startUtc": Instant.json(start),
                             "endUtc": Instant.json(end), "timeZone": .string(zone.identifier), "createdUtc": Instant.json(now), "modifiedUtc": Instant.json(now)])
    }

    public static func allDay(id: String = Ids.newId(), title: String, start: CalendarDate, end: CalendarDate, zone: TimeZone = .current, now: Date = Date()) -> CalendarEvent {
        CalendarEvent(json: ["id": .string(id), "title": .string(title), "allDay": true, "startDate": start.json, "endDate": end.json,
                             "timeZone": .string(zone.identifier), "createdUtc": Instant.json(now), "modifiedUtc": Instant.json(now)])
    }

    public var title: String { get { json.string("title") ?? "" } set { json["title"] = .string(newValue) } }
    public var description: String { get { json.string("description") ?? "" } set { json.put("description", newValue.isEmpty ? nil : newValue) } }
    public var allDay: Bool { json.bool("allDay") ?? false }
    public var startUtc: Date? { Instant.parse(json.string("startUtc")) }
    public var endUtc: Date? { Instant.parse(json.string("endUtc")) }
    public var startDate: CalendarDate? { json.string("startDate").flatMap(CalendarDate.init) }
    public var endDate: CalendarDate? { json.string("endDate").flatMap(CalendarDate.init) }
    public var timeZone: String { json.string("timeZone") ?? TimeZone.current.identifier }
    public var reminderMinutes: Int? {
        get { json.int("reminderMinutes").map(Int.init) }
        set { json.put("reminderMinutes", newValue.map { .int(Int64($0)) }) }
    }

    /// Switches between timed (UTC + zone) and all-day (dates, end inclusive); the two shapes never mix (calendar-v1).
    public mutating func setTimed(start: Date, end: Date, zone: TimeZone = .current) {
        json["allDay"] = false
        json.removeValue(forKey: "startDate"); json.removeValue(forKey: "endDate")
        json["startUtc"] = Instant.json(start); json["endUtc"] = Instant.json(end)
        json["timeZone"] = .string(zone.identifier)
    }

    public mutating func setAllDay(start: CalendarDate, end: CalendarDate) {
        json["allDay"] = true
        json.removeValue(forKey: "startUtc"); json.removeValue(forKey: "endUtc")
        json["startDate"] = start.json; json["endDate"] = end.json
    }
}

// MARK: - Tags (tags-v1, tag-links-v1)

public struct Tag: ContractObject {
    public static let kind = Kind.tag
    public var json: JSONObject
    public init(json: JSONObject) { self.json = json }
    public init(id: String = Ids.newId(), name: String, color: String? = nil, now: Date = Date()) {
        json = ["id": .string(id), "name": .string(name), "createdUtc": Instant.json(now), "modifiedUtc": Instant.json(now)]
        json.put("color", color)
    }
    public var name: String { get { json.string("name") ?? "" } set { json["name"] = .string(newValue) } }
    public var color: String? { get { json.string("color") } set { json.put("color", newValue) } }
    public var nameKey: String { TagRules.nameKey(name) }
}

public struct TagLink: ContractObject {
    public static let kind = Kind.tagLink
    public var json: JSONObject
    public init(json: JSONObject) { self.json = json }
    public init(tagId: String, objectType: String, objectRef: String, now: Date = Date()) {
        json = ["id": .string(TagRules.linkId(tagId: tagId, objectType: objectType, objectRef: objectRef)), "tagId": .string(tagId),
                "objectType": .string(objectType), "objectRef": .string(objectRef), "removed": false,
                "createdUtc": Instant.json(now), "modifiedUtc": Instant.json(now)]
    }
    public var tagId: String { json.string("tagId") ?? "" }
    public var objectType: String { json.string("objectType") ?? "" }
    public var objectRef: String { json.string("objectRef") ?? "" }
    public var removed: Bool { get { json.bool("removed") ?? false } set { json["removed"] = .bool(newValue) } }
}

// MARK: - Wire form

public enum Wire {
    /// The object as sent to the cloud: device-local state removed (reminder delivery, group collapse).
    public static func outgoing(_ kind: Kind, _ json: JSONObject) -> JSONObject {
        var o = json
        switch kind {
        case .group:
            o.removeValue(forKey: "collapsed")
        case .task:
            if let reminders = o.array("reminders") {
                o["reminders"] = .array(reminders.map { r in
                    guard var ro = r.object else { return r }
                    TaskReminder.deviceLocalKeys.forEach { ro.removeValue(forKey: $0) }
                    return .object(ro)
                })
            }
        default: break
        }
        return o
    }

    /// The cloud copy applied locally, keeping this device's local-only state (matched by id).
    public static func incoming(_ kind: Kind, remote: JSONObject, local: JSONObject?) -> JSONObject {
        guard let local else { return remote }
        var o = remote
        switch kind {
        case .group:
            if let c = local["collapsed"] { o["collapsed"] = c }
        case .task:
            let old = Dictionary((local.array("reminders") ?? []).compactMap { $0.object }.map { ($0.string("id") ?? "", $0) }, uniquingKeysWith: { a, _ in a })
            if let reminders = o.array("reminders") {
                o["reminders"] = .array(reminders.map { r in
                    guard var ro = r.object, let id = ro.string("id"), let prev = old[id], prev.string("at") == ro.string("at") else { return r }
                    TaskReminder.deviceLocalKeys.forEach { k in if let v = prev[k] { ro[k] = v } }
                    return .object(ro)
                })
            }
        default: break
        }
        return o
    }

    /// Merge patch from the last server copy to the local object: changed keys, and removed keys as null.
    public static func diff(remote: JSONObject?, local: JSONObject) -> JSONObject {
        guard let remote else { return local }
        var out: JSONObject = [:]
        for (k, v) in local where !JSONValue.sameValue(remote[k], v) || remote[k] == nil { out[k] = v }
        for k in remote.keys where local[k] == nil { out[k] = .null }
        out["id"] = local["id"]
        return out
    }
}
