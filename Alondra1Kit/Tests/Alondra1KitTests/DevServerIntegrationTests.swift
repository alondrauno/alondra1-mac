import Foundation
import Testing
@testable import Alondra1Kit

/// End-to-end against the real backend (alondra1-backend `cmd/devserver`), two devices of one disposable account.
/// Runs only when ALONDRA1_DEVSERVER_URL and ALONDRA1_DEVSERVER_DIR are set (see docs/TESTING.md); skipped otherwise.
@Suite("Integration: real backend devserver", .serialized,
       .enabled(if: ProcessInfo.processInfo.environment["ALONDRA1_DEVSERVER_URL"] != nil))
struct DevServerIntegrationTests {
    let base = URL(string: ProcessInfo.processInfo.environment["ALONDRA1_DEVSERVER_URL"] ?? "http://127.0.0.1:18080")!
    let dir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["ALONDRA1_DEVSERVER_DIR"] ?? ".dev")

    func code(for email: String) throws -> String {
        let codes = try JSONValue.parse(Data(contentsOf: dir.appendingPathComponent("codes.json"))).object!
        return try #require(codes.object(email)?.string("code"))
    }

    func device(_ email: String, platform: String) async throws -> (Workspace, SyncEngine, APIClient) {
        let store = try Store(directory: nil)
        store.postsChanges = false
        let ws = Workspace(store: store)
        let api = APIClient(baseURLs: [base], secrets: MemorySecrets(), platform: platform)
        let challenge = try await api.startSignIn(email: email)
        try await api.verify(email: email, code: try code(for: email), challengeId: challenge.id, deviceName: "Integration \(platform)")
        let space = try await api.personalSpace()
        try await Task.sleep(nanoseconds: 2_500_000_000) // the devserver grants the paid plan once a second
        let sync = SyncEngine(workspace: ws, api: api)
        let status = await sync.enable(tenantId: space.id)
        #expect(status.state == .synced, "\(status.message ?? "")")
        return (ws, sync, api)
    }

    @Test func twoDevicesConvergeWithConflictsKeptAndCompletionHistory() async throws {
        let email = "apple-it-\(UUID().uuidString.prefix(8).lowercased())@example.invalid"
        let (phone, phoneSync, _) = try await device(email, platform: "ios")
        // a fresh sign-in code for the second device (the server allows one request per 60 s per address)
        try await Task.sleep(nanoseconds: 61_000_000_000)
        let (mac, macSync, macApi) = try await device(email, platform: "macos")

        // To-do with steps, repeat and reminders; a rich note with a table; an event; a tag on the task
        var task = try phone.addTask(title: "Renew passport", due: CalendarDate("2026-12-01"))
        task.subtasks = [Subtask(title: "Photos"), Subtask(title: "Form")]
        task.recurrence = RecurrenceRule(frequency: .yearly, anchor: CalendarDate("2026-12-01"))
        task.reminders = [TaskReminder(at: LocalDateTime("2026-11-30T09:00:00")!)]
        phone.save(task)
        let doc: JSONObject = ["type": "doc", "schemaVersion": 1, "content": [
            ["type": "heading", "attrs": ["level": 2], "content": [["type": "text", "text": "Packing"]]],
            ["type": "table", "content": [["type": "tableRow", "content": [["type": "tableCell", "attrs": ["colspan": 1, "rowspan": 1], "content": [["type": "paragraph"]]]]]]],
            ["type": "someFutureNode", "attrs": ["kept": true]],
        ]]
        let note = phone.addNote(title: "Trip", doc: doc, body: "Packing")
        let start = Date().addingTimeInterval(86_400)
        let event = CalendarEvent.timed(title: "Flight", start: start, end: start.addingTimeInterval(7200))
        try phone.save(event)
        let tag = try phone.createTag(name: "Travel")
        try phone.assign(tagId: tag.id, objectType: "task", ref: task.id)
        #expect(await phoneSync.syncNow().state == .synced)

        #expect(await macSync.syncNow().state == .synced)
        let macTask = try #require(mac.task(task.id))
        #expect(macTask.subtasks.map(\.title) == ["Photos", "Form"])
        #expect(macTask.recurrence?.frequency == .yearly)
        #expect(mac.note(note.id)?.doc.map(JSONValue.object) == .object(doc)) // unknown nodes kept, unchanged
        #expect(mac.event(event.id)?.title == "Flight")
        #expect(mac.tags(on: "task", task.id).map(\.name) == ["Travel"])

        // both edit the same note offline: the server copy wins the id, the other is a conflict copy
        var a = phone.note(note.id)!; a.body = "Packing\nsocks"; phone.save(a)
        var b = mac.note(note.id)!; b.body = "Packing\ncharger"; mac.save(b)
        #expect(await phoneSync.syncNow().state == .synced)
        #expect(await macSync.syncNow().state == .synced)
        #expect(mac.note(note.id)?.body == "Packing\nsocks")
        #expect(mac.notes().contains { $0.title.hasSuffix("(conflict copy)") && $0.body == "Packing\ncharger" })
        #expect(!mac.store.syncIssues().isEmpty)

        // completing a repeating task moves it on both devices and records history once
        mac.setCompleted(task.id, true)
        #expect(await macSync.syncNow().state == .synced)
        #expect(await phoneSync.syncNow().state == .synced)
        #expect(phone.task(task.id)?.dueDate == CalendarDate("2027-12-01"))
        #expect(phone.store.completions(taskId: task.id).count == 1)

        // deletes travel
        phone.deleteEvent(event.id)
        #expect(await phoneSync.syncNow().state == .synced)
        #expect(await macSync.syncNow().state == .synced)
        #expect(mac.event(event.id) == nil)

        // sign-out ends the session on the server
        await macApi.signOut()
        #expect(!macApi.signedIn)
    }
}
