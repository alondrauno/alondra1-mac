import Foundation
import Testing
@testable import HeyGendaKit

private func d(_ s: String) -> CalendarDate { CalendarDate(s)! }

@Suite("Recurrence and completion (Windows semantics)")
struct RecurrenceTests {
    @Test func monthEndAnchorDoesNotDrift() {
        let rule = RecurrenceRule(frequency: .monthly, anchor: d("2026-01-31"))
        #expect(Recurrence.next(rule, after: d("2026-01-31")) == d("2026-02-28"))
        #expect(Recurrence.next(rule, after: d("2026-02-28")) == d("2026-03-31"))
        #expect(Recurrence.next(rule, after: d("2026-03-31")) == d("2026-04-30"))
    }

    @Test func leapYearlyAndUntil() {
        let yearly = RecurrenceRule(frequency: .yearly, anchor: d("2024-02-29"))
        #expect(Recurrence.next(yearly, after: d("2024-02-29")) == d("2025-02-28"))
        #expect(Recurrence.next(yearly, after: d("2027-02-28")) == d("2028-02-29"))
        let ending = RecurrenceRule(frequency: .daily, interval: 3, until: d("2026-01-05"))
        #expect(Recurrence.next(ending, after: d("2026-01-01")) == d("2026-01-04"))
        #expect(Recurrence.next(ending, after: d("2026-01-04")) == nil)
    }

    @Test func everyOtherWeekOnMondayAndThursday() {
        let rule = RecurrenceRule(frequency: .weekly, interval: 2, daysOfWeek: [.monday, .thursday], anchor: d("2026-11-02"))
        #expect(Recurrence.next(rule, after: d("2026-11-02")) == d("2026-11-05")) // Thu, same week
        #expect(Recurrence.next(rule, after: d("2026-11-05")) == d("2026-11-16")) // skips the odd week
        #expect(Recurrence.next(rule, after: d("2026-11-16")) == d("2026-11-19"))
        #expect(Recurrence.describe(rule) == "Every 2 weeks on Mon, Thu")
    }

    @Test func completingARepeatingTaskMovesItToTheNextOccurrence() throws {
        var task = TodoTask(listId: "l", title: "Close the books", position: 1)
        task.dueDate = d("2026-01-31")
        task.startDate = d("2026-01-29")
        task.myDayDate = d("2026-01-31")
        task.recurrence = RecurrenceRule(frequency: .monthly, anchor: d("2026-01-31"))
        task.reminders = [TaskReminder(id: "r", at: LocalDateTime("2026-01-31T09:00:00")!)]
        var step = Subtask(title: "Export"); step.completed = true
        task.subtasks = [step]
        let now = Instant.parse("2026-01-31T16:00:00Z")!
        let (next, record) = TaskCompletion.complete(task, now: now, today: d("2026-01-31"), newId: { "c1" })
        #expect(next.completed == false)
        #expect(next.dueDate == d("2026-02-28"))
        #expect(next.startDate == d("2026-02-26"))
        #expect(next.reminders[0].at == LocalDateTime("2026-02-28T09:00:00"))
        #expect(next.subtasks[0].completed == false)
        #expect(next.myDayDate == nil)
        #expect(record.json.string("occurrenceDate") == "2026-01-31")
        #expect(record.id == "c1")
    }

    @Test func completingTheLastOccurrenceCompletesTheTask() {
        var task = TodoTask(listId: "l", title: "Last", position: 1)
        task.dueDate = d("2026-12-31")
        task.recurrence = RecurrenceRule(frequency: .monthly, until: d("2026-12-31"), anchor: d("2026-01-31"))
        let (done, _) = TaskCompletion.complete(task, now: Date(), today: d("2026-12-31"))
        #expect(done.completed)
        #expect(done.dueDate == d("2026-12-31"))
    }
}

@Suite("Smart views")
struct SmartViewTests {
    let zone = TimeZone(identifier: "Europe/Berlin")!
    let now = Instant.parse("2026-11-21T14:00:00Z")! // 15:00 in Berlin

    func task(_ title: String, due: String? = nil, time: String? = nil, myDay: String? = nil, important: Bool = false, done: Bool = false) -> TodoTask {
        var t = TodoTask(listId: "l", title: title, position: 1)
        t.dueDate = due.flatMap(CalendarDate.init); t.dueTime = time.flatMap(LocalTime.init)
        t.myDayDate = myDay.flatMap(CalendarDate.init); t.important = important; t.completed = done
        return t
    }

    @Test func viewsFollowTheSharedRules() {
        let tasks = [
            task("today, passed", due: "2026-11-21", time: "14:30:00"),
            task("today, later", due: "2026-11-21", time: "18:00:00", myDay: "2026-11-21"),
            task("yesterday", due: "2026-11-20"),
            task("tomorrow", due: "2026-11-22", important: true),
            task("no date", myDay: "2026-11-20"),
            task("done", due: "2026-11-01", done: true),
        ]
        func titles(_ v: SmartView) -> Set<String> { Set(tasks.filter { TaskRules.matches(v, $0, now: now, zone: zone) }.map(\.title)) }
        #expect(titles(.overdue) == ["today, passed", "yesterday"])
        #expect(titles(.myDay) == ["today, later"]) // explicit, starts empty each day
        #expect(titles(.upcoming) == ["tomorrow"])
        #expect(titles(.important) == ["tomorrow"])
        #expect(titles(.unscheduled) == ["no date"])
        #expect(titles(.completed) == ["done"])
        #expect(titles(.planned).count == 4)
        #expect(TaskRules.counts(tasks, now: now, zone: zone)[.all] == 5)
    }

    @Test func sortKeepsOpenFirstAndOrdersByDueDate() {
        let sorted = TaskRules.sort([task("b", due: "2026-12-01"), task("x", done: true), task("a", due: "2026-11-25"), task("c")], by: .dueDate)
        #expect(sorted.map(\.title) == ["a", "b", "c", "x"])
        #expect(TaskRules.cleanTitle("   ") == nil)
        #expect(TaskRules.cleanTitle(String(repeating: "a", count: 501)) == nil)
    }
}

@Suite("Calendar rules")
struct EventTests {
    @Test func allDayEventsNeverShiftAcrossZones() {
        let e = CalendarEvent.allDay(title: "Holiday", start: d("2026-12-24"), end: d("2026-12-26"))
        for z in ["Pacific/Kiritimati", "Pacific/Pago_Pago", "UTC"] {
            let zone = TimeZone(identifier: z)!
            #expect(EventRules.occurs(e, on: d("2026-12-24"), zone: zone))
            #expect(EventRules.occurs(e, on: d("2026-12-26"), zone: zone))
            #expect(!EventRules.occurs(e, on: d("2026-12-27"), zone: zone))
        }
    }

    @Test func timedEventsAcrossDaylightSavingChange() {
        let berlin = TimeZone(identifier: "Europe/Berlin")!
        // 2026-03-29: clocks jump from 02:00 to 03:00 in Berlin.
        let start = LocalDateTime("2026-03-29T01:30:00")!.instant(in: berlin)
        let end = LocalDateTime("2026-03-29T03:30:00")!.instant(in: berlin)
        #expect(end.timeIntervalSince(start) == 3600) // one real hour
        let e = CalendarEvent.timed(title: "Night shift", start: start, end: end, zone: berlin)
        #expect(EventRules.occurs(e, on: d("2026-03-29"), zone: berlin))
        #expect(!EventRules.occurs(e, on: d("2026-03-28"), zone: berlin))
        // a reminder at a wall-clock time that does not exist resolves to the next valid time
        let skipped = LocalDateTime("2026-03-29T02:30:00")!.instant(in: berlin)
        #expect(LocalTime(skipped, in: berlin).hour == 3)
        // all-day reminders count from 09:00 on the start day
        var allDay = CalendarEvent.allDay(title: "Trip", start: d("2026-03-29"), end: d("2026-03-29"))
        allDay.reminderMinutes = 60
        #expect(EventRules.reminderTime(allDay, zone: berlin) == LocalDateTime("2026-03-29T08:00:00"))
    }

    @Test func validationAndMovingKeepsDuration() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        var e = CalendarEvent.timed(title: "", start: start, end: start.addingTimeInterval(3600))
        #expect(EventRules.validate(e) == .emptyTitle)
        e.title = "Standup"
        #expect(EventRules.validate(e) == nil)
        e.setTimed(start: start, end: start.addingTimeInterval(-60))
        #expect(EventRules.validate(e) == .endBeforeStart)
        e.setTimed(start: start, end: start.addingTimeInterval(1800))
        let moved = EventRules.movingStart(of: e, to: start.addingTimeInterval(7200))
        #expect(moved.endUtc!.timeIntervalSince(moved.startUtc!) == 1800)
        e.setAllDay(start: d("2026-01-01"), end: d("2026-01-01"))
        #expect(e.json["startUtc"] == nil && e.json["startDate"] != nil) // shapes never mix (calendar-v1)
    }
}

@Suite("Notes")
struct NoteTests {
    @Test func displayTitleAndPreview() {
        #expect(NoteRules.displayTitle(title: "", body: "\n  First line\nSecond") == "First line")
        #expect(NoteRules.displayTitle(title: "", body: "") == "Untitled note")
        #expect(NoteRules.displayTitle(title: "", body: String(repeating: "a", count: 100)).count == 80)
        let n = Note(title: "", body: "Shopping\nmilk\neggs")
        #expect(NoteRules.preview(n) == "milk")
    }

    @Test func documentTextAndAssets() {
        let sha = String(repeating: "ab", count: 32)
        let doc: JSONObject = ["type": "doc", "schemaVersion": 1, "content": [
            ["type": "heading", "attrs": ["level": 1], "content": [["type": "text", "text": "Trip"]]],
            ["type": "taskList", "content": [["type": "taskItem", "attrs": ["checked": true], "content": [["type": "paragraph", "content": [["type": "text", "text": "Passport"]]]]]]],
            ["type": "table", "content": [["type": "tableRow", "content": [
                ["type": "tableCell", "content": [["type": "paragraph", "content": [["type": "text", "text": "Day"]]]]],
                ["type": "tableCell", "content": [["type": "paragraph", "content": [["type": "text", "text": "City"]]]]]]]]],
            ["type": "image", "attrs": ["assetId": .string(sha), "width": 320]],
            ["type": "futureWidget", "attrs": ["x": 1]],
        ]]
        #expect(NoteDocument.text(doc) == "Trip\nPassport\nDay\tCity")
        #expect(NoteDocument.assetIds(doc) == [sha])
        #expect(!NoteDocument.isReadOnly(doc))
        #expect(NoteDocument.isReadOnly(["type": "doc", "schemaVersion": 2]))
    }

    @Test func mergeKeepsEveryLine() {
        let lines = NoteMerge.diffLines(other: "a\nb\nc", mine: "a\nx\nc")
        #expect(lines.map(\.text) == ["a", "b", "x", "c"])
        #expect(lines.map(\.side) == [.both, .onlyOther, .onlyMine, .both])
        let doc = NoteMerge.combineDocuments(other: NoteDocument.paragraphs("one\ntwo"), otherText: "", mine: nil, mineText: "one\nthree")
        #expect(NoteDocument.text(doc) == "one\ntwo\nthree")
        #expect(NoteMerge.originalTitle("Plan (conflict copy)") == "Plan")
    }

    @Test func meetingNotesTemplate() throws {
        let ws = try memoryWorkspace()
        let start = Instant.parse("2026-11-23T09:00:00Z")!
        let e = CalendarEvent.timed(title: "Design review", start: start, end: start.addingTimeInterval(3600))
        try ws.save(e)
        let note = try #require(ws.meetingNote(for: e.id))
        #expect(note.title == "Design review – meeting notes")
        #expect(note.body.contains("Agenda") && note.body.contains("Action items"))
        #expect(note.links == [NoteLink(type: "event", id: e.id, label: "Design review")])
        #expect(ws.meetingNote(for: e.id)?.id == note.id) // opened, not created twice
    }

    @Test func picturesAreCheckedFromTheirBytes() throws {
        let ws = try memoryWorkspace()
        #expect(throws: WorkspaceError.self) { try ws.storePicture(Data("not a picture".utf8)) }
        let png = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A] + [UInt8](repeating: 0, count: 16))
        let stored = try ws.storePicture(png)
        #expect(stored.mime == "image/png")
        #expect(stored.sha.count == 64)
        #expect(FileSniffer.isRisky("setup.pkg") && !FileSniffer.isRisky("plan.pdf"))
        #expect(FileSniffer.safeFileName("../../etc/passwd") == "passwd")
    }
}
