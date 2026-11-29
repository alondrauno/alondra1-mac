import Foundation
import Testing
@testable import Alondra1Kit

func fixture(_ path: String) throws -> Data {
    let url = Bundle.module.url(forResource: "Fixtures", withExtension: nil)!.appendingPathComponent(path)
    return try Data(contentsOf: url)
}

func memoryWorkspace(now: Date = Instant.parse("2026-11-21T10:00:00Z")!, zone: TimeZone = TimeZone(identifier: "Europe/Berlin")!) throws -> Workspace {
    let store = try Store(directory: nil)
    store.postsChanges = false
    return Workspace(store: store, now: { now }, zone: zone)
}

@Suite("Contract: todo-v1 golden fixture")
struct GoldenFixtureTests {
    @Test func readsAndWritesTheGoldenDocumentUnchanged() throws {
        let original = try JSONValue.parse(fixture("todo-v1/full-document.json"))
        let ws = try memoryWorkspace()
        try TodoTransfer.import(original.object!, into: ws)
        let exported = TodoTransfer.export(ws, exportedAt: Instant.parse("2026-11-21T12:00:00+00:00")!)
        // exportedUtc is written in this client's UTC form; everything else must be identical.
        var a = original.object!, b = exported
        a.removeValue(forKey: "exportedUtc"); b.removeValue(forKey: "exportedUtc")
        #expect(JSONValue.object(a) == JSONValue.object(b))
    }

    @Test func typedViewsReadTheFixture() throws {
        let doc = try JSONValue.parse(fixture("todo-v1/full-document.json")).object!
        let tasks = doc.array("tasks")!.compactMap(\.object).map(TodoTask.init(json:))
        let monthEnd = tasks[0]
        #expect(monthEnd.recurrence == RecurrenceRule(frequency: .monthly, interval: 1, until: CalendarDate("2026-12-31"), anchor: CalendarDate("2026-01-31")))
        #expect(monthEnd.dueTime == LocalTime(hour: 16, minute: 0))
        #expect(monthEnd.reminders.first?.at == LocalDateTime("2026-03-29T02:30:00"))
        #expect(monthEnd.subtasks.map(\.title) == ["Export statements", "Reconcile", "Send summary"])
        #expect(monthEnd.stepProgress.done == 1)
        #expect(tasks[1].recurrence?.daysOfWeek == [.monday, .thursday])
        let lists = doc.array("lists")!.compactMap(\.object).map(TaskList.init(json:))
        #expect(lists[1].name == "\u{1F680} Launch")
        #expect(lists[1].color == "#6C6DB0")
    }

    @Test func deviceLocalStateNeverTravels() throws {
        let doc = try JSONValue.parse(fixture("todo-v1/full-document.json")).object!
        let task = doc.array("tasks")![0].object!
        let wire = Wire.outgoing(.task, task)
        for r in wire.array("reminders")!.compactMap(\.object) {
            #expect(r.keys.sorted() == ["at", "id"])
        }
        let group = doc.array("groups")![0].object!
        #expect(Wire.outgoing(.group, group)["collapsed"] == nil)
        // and an incoming copy keeps this device's delivery state for an unchanged reminder
        let back = Wire.incoming(.task, remote: wire, local: task)
        #expect(back.array("reminders")![0].object!["deliveredFor"] == "2026-03-29T02:30:00")
    }

    @Test func attachmentMergeMatchesTheSharedCases() throws {
        let doc = try JSONValue.parse(fixture("todo-v1/merge-attachments.json")).object!
        let cases = doc.array("cases")!.compactMap(\.object)
        #expect(!cases.isEmpty)
        for c in cases {
            let merged = AttachmentMerge.merge(base: c.array("base"), local: c.array("local"), remote: c.array("remote"))
            let ids = merged.compactMap { $0.object?.string("id") }
            #expect(ids == c.array("expected")!.compactMap(\.string), "\(c.string("name") ?? "")")
        }
    }
}

@Suite("Contract: discovery-v1 shared cases")
struct DiscoveryTests {
    @Test func everySharedCaseGivesTheSameResult() throws {
        let cases = try JSONValue.parse(fixture("discovery-v1/cases.json")).object!
        let trust = try JSONValue.parse(fixture("discovery-v1/trust.json")).object!.array("keys")!.compactMap(\.object).map {
            Discovery.TrustedKey(keyId: $0.string("key_id")!, environment: $0.string("environment")!, publicKeyBase64: $0.string("public_key")!)
        }
        let all = cases.array("cases")!.compactMap(\.object)
        #expect(all.count == 32)
        for c in all {
            let name = c.string("name")!
            let result = Discovery.verify(
                manifest: try fixture("discovery-v1/" + c.string("manifest")!),
                signature: try fixture("discovery-v1/" + c.string("signature")!),
                environment: c.string("environment")!, trust: trust, now: Instant.parse(c.string("now"))!,
                cached: try c.string("cached").map { try fixture("discovery-v1/" + $0) })
            let expect = c.object("expect")!
            switch result {
            case .success(let m):
                #expect(expect.bool("ok") == true, "\(name) should fail")
                #expect(m.endpoints.map(\.id) == expect.array("endpoint_ids")!.compactMap(\.string), "\(name)")
            case .failure(let f):
                #expect(f.rawValue == expect.string("error"), "\(name): got \(f.rawValue)")
            }
        }
    }
}

@Suite("Tags")
struct TagTests {
    @Test func linkIdsAndNameKeysMatchTheOtherClients() {
        #expect(TagRules.linkId(tagId: "travel", objectType: "mail", objectRef: "acct-1|INBOX|42") == "tl__JvvuZgM8P4jKZwUvr_viMw3QiHi74LQF5fzj6XE")
        #expect(TagRules.linkId(tagId: "t1", objectType: "note", objectRef: "itinerary") == "tl_Y8jUgutivQVAStEgDYiFl-mZ8FENm3IBSoS6-vCD")
        #expect(TagRules.nameKey("  Straße ") == "strasse")
        #expect(TagRules.nameKey("Café") == TagRules.nameKey("CAFÉ"))
    }

    @Test func namesAreCheckedAndUnique() throws {
        let ws = try memoryWorkspace()
        #expect(throws: TagError.self) { try TagRules.cleanName("   ") }
        #expect(throws: TagError.self) { try TagRules.cleanName(String(repeating: "x", count: 65)) }
        let a = try ws.createTag(name: "Travel")
        let b = try ws.createTag(name: "  TRAVEL ")
        #expect(a.id == b.id)
        let t = try ws.addTask(title: "Book flights")
        try ws.assign(tagId: a.id, objectType: "task", ref: t.id)
        #expect(ws.tags(on: "task", t.id).map(\.name) == ["Travel"])
        ws.unassign(tagId: a.id, objectType: "task", ref: t.id)
        #expect(ws.tags(on: "task", t.id).isEmpty)
        // the link is kept as removed and comes back with the same id
        let id = TagRules.linkId(tagId: a.id, objectType: "task", objectRef: t.id)
        #expect(ws.store.record(.tagLink, id)?.json.bool("removed") == true)
        try ws.assign(tagId: a.id, objectType: "task", ref: t.id)
        #expect(ws.store.record(.tagLink, id)?.json.bool("removed") == false)
        #expect(TagRules.describeUsage(ws.usage(of: a.id)) == "1 task")
        ws.deleteTag(a.id)
        #expect(ws.task(t.id) != nil) // deleting a tag keeps the items
        #expect(ws.tags().isEmpty)
    }
}
