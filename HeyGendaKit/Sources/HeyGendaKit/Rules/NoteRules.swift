import Foundation

public enum NoteRules {
    static let derivedMax = 80
    public static let trashRetentionDays = 30
    /// Limits shared with Android and Windows.
    public static let maxDocumentBytes = 2 * 1024 * 1024
    public static let maxPictureBytes = 20 * 1024 * 1024
    public static let maxPicturesPerNoteBytes = 100 * 1024 * 1024

    /// The title, or the first non-empty line of the body, or "Untitled note".
    public static func displayTitle(title: String, body: String) -> String {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { return t }
        guard let line = body.split(whereSeparator: \.isNewline).map({ $0.trimmingCharacters(in: .whitespaces) }).first(where: { !$0.isEmpty }) else {
            return "Untitled note"
        }
        return line.count <= derivedMax ? line : String(line.prefix(derivedMax - 1)).trimmingCharacters(in: .whitespaces) + "…"
    }

    /// Preview line under the title: the first body line that is not the derived title.
    public static func preview(_ note: Note) -> String {
        let lines = note.body.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let title = note.title.trimmingCharacters(in: .whitespaces)
        // The first body line repeats the title when the title is derived, or when a rich note starts with its heading.
        let rest = title.isEmpty || lines.first == title ? Array(lines.dropFirst()) : lines
        return String((rest.first ?? "").prefix(120))
    }
}

/// The rich-text note document (note-document-v1): a ProseMirror/Tiptap node tree.
public enum NoteDocument {
    public static let schemaVersion: Int64 = 1

    public static func paragraph(_ text: String, italic: Bool = false) -> JSONValue {
        var p: JSONObject = ["type": "paragraph"]
        if !text.isEmpty {
            var t: JSONObject = ["type": "text", "text": .string(text)]
            if italic { t["marks"] = [["type": "italic"]] }
            p["content"] = [.object(t)]
        }
        return .object(p)
    }

    public static func paragraphs(_ text: String) -> JSONObject {
        let lines = text.isEmpty ? [] : text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        return ["schemaVersion": .int(schemaVersion), "type": "doc", "content": .array(lines.map { paragraph($0) })]
    }

    /// Plain text of a document, one line per block (for search, previews and older clients).
    public static func text(_ doc: JSONObject?) -> String {
        guard let doc else { return "" }
        var lines: [String] = []
        func inline(_ node: JSONObject) -> String {
            if node.string("type") == "text" { return node.string("text") ?? "" }
            if node.string("type") == "hardBreak" { return "\n" }
            if node.string("type") == "image" { return "" }
            return (node.array("content") ?? []).compactMap(\.object).map(inline).joined()
        }
        func block(_ node: JSONObject) {
            let type = node.string("type") ?? ""
            let children = (node.array("content") ?? []).compactMap(\.object)
            switch type {
            case "paragraph", "heading", "codeBlock":
                lines.append(inline(node))
            case "tableRow":
                lines.append(children.map { cell in (cell.array("content") ?? []).compactMap(\.object).map(inline).joined(separator: " ") }.joined(separator: "\t"))
            case "horizontalRule", "image":
                break
            default:
                children.forEach(block)
            }
        }
        (doc.array("content") ?? []).compactMap(\.object).forEach(block)
        return lines.joined(separator: "\n")
    }

    /// SHA-256 ids of the pictures the document references.
    public static func assetIds(_ doc: JSONObject?) -> [String] {
        var out: [String] = []
        func walk(_ node: JSONObject) {
            if node.string("type") == "image", let id = node.object("attrs")?.string("assetId") { out.append(id) }
            (node.array("content") ?? []).compactMap(\.object).forEach(walk)
        }
        if let doc { walk(doc) }
        return Array(NSOrderedSet(array: out)) as? [String] ?? out
    }

    /// A document with a higher schema version than this client supports is shown read-only and never rewritten.
    public static func isReadOnly(_ doc: JSONObject?) -> Bool { (doc?.int("schemaVersion") ?? 1) > schemaVersion }
}

/// How the user resolves a note conflict (same choices as Windows and Android).
public enum NoteConflictChoice: CaseIterable, Sendable {
    case keepOther, keepMine, combine, keepBoth
}

public enum DiffSide: Sendable { case both, onlyOther, onlyMine }

public struct DiffLine: Hashable, Sendable {
    public let text: String
    public let side: DiffSide
}

/// Comparing and combining two versions of a note (Windows NoteMerge.cs, Android NoteMerge.kt): blocks and text lines
/// are aligned by their longest common subsequence; shared parts appear once; differing parts keep the other device's
/// part first, then this device's. Nothing is dropped.
public enum NoteMerge {
    public static let conflictSuffix = " (conflict copy)"
    static let maxCells = 4_000_000

    public static func originalTitle(_ copyTitle: String) -> String {
        copyTitle.hasSuffix(conflictSuffix) ? String(copyTitle.dropLast(conflictSuffix.count)) : copyTitle
    }

    static func lines(_ text: String) -> [String] {
        text.isEmpty ? [] : text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
    }

    public static func diffLines(other: String, mine: String) -> [DiffLine] {
        align(lines(other), lines(mine)).map { DiffLine(text: $0.0, side: $0.1) }
    }

    public static func combineText(other: String, mine: String) -> String {
        diffLines(other: other, mine: mine).map(\.text).joined(separator: "\n")
    }

    public static func combineDocuments(other: JSONObject?, otherText: String, mine: JSONObject?, mineText: String) -> JSONObject {
        func blocks(_ doc: JSONObject?, _ text: String) -> [JSONValue] { doc?.array("content") ?? lines(text).map { NoteDocument.paragraph($0) } }
        let merged = align(blocks(other, otherText), blocks(mine, mineText)).map(\.0)
        var base = other ?? mine ?? [:]
        base["schemaVersion"] = .int(max(other?.int("schemaVersion") ?? 1, mine?.int("schemaVersion") ?? 1))
        base["type"] = "doc"
        base["content"] = .array(merged)
        return base
    }

    /// Longest-common-subsequence alignment (common prefix and suffix are matched first).
    public static func align<T: Equatable>(_ a: [T], _ b: [T]) -> [(T, DiffSide)] {
        var start = 0
        while start < a.count, start < b.count, a[start] == b[start] { start += 1 }
        var endA = a.count, endB = b.count
        while endA > start, endB > start, a[endA - 1] == b[endB - 1] { endA -= 1; endB -= 1 }
        var result: [(T, DiffSide)] = (0..<start).map { (a[$0], .both) }
        let n = endA - start, m = endB - start
        if n * m > maxCells {
            result += (start..<endA).map { (a[$0], .onlyOther) }
            result += (start..<endB).map { (b[$0], .onlyMine) }
        } else {
            var lcs = Array(repeating: Array(repeating: 0, count: m + 1), count: n + 1)
            if n > 0 && m > 0 {
                for i in stride(from: n - 1, through: 0, by: -1) {
                    for j in stride(from: m - 1, through: 0, by: -1) {
                        lcs[i][j] = a[start + i] == b[start + j] ? lcs[i + 1][j + 1] + 1 : max(lcs[i + 1][j], lcs[i][j + 1])
                    }
                }
            }
            var pendingA: [T] = [], pendingB: [T] = []
            func flush() {
                result += pendingA.map { ($0, .onlyOther) }
                result += pendingB.map { ($0, .onlyMine) }
                pendingA.removeAll(); pendingB.removeAll()
            }
            var x = 0, y = 0
            while x < n && y < m {
                if a[start + x] == b[start + y] {
                    flush(); result.append((a[start + x], .both)); x += 1; y += 1
                } else if lcs[x + 1][y] >= lcs[x][y + 1] {
                    pendingA.append(a[start + x]); x += 1
                } else {
                    pendingB.append(b[start + y]); y += 1
                }
            }
            while x < n { pendingA.append(a[start + x]); x += 1 }
            while y < m { pendingB.append(b[start + y]); y += 1 }
            flush()
        }
        result += (endA..<a.count).map { (a[$0], .both) }
        return result
    }
}

/// The note "Meeting notes" creates for a calendar event. Same template as Windows and Android.
public enum MeetingNotes {
    public static func title(_ subject: String) -> String {
        let s = subject.trimmingCharacters(in: .whitespaces)
        return (s.isEmpty ? "Meeting" : s) + " – meeting notes"
    }

    /// `when` is the event's date and time, already formatted for the user. Returns the document and its text.
    public static func document(when: String, description: String? = nil) -> (JSONObject, String) {
        var text = [when]
        var content: [JSONValue] = [NoteDocument.paragraph(when, italic: true)]
        for line in (description ?? "").replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
            .filter({ !$0.trimmingCharacters(in: .whitespaces).isEmpty }).prefix(200) {
            content.append(NoteDocument.paragraph(line)); text.append(line)
        }
        func heading(_ t: String) -> JSONValue {
            ["type": "heading", "attrs": ["level": 2], "content": [["type": "text", "text": .string(t)]]]
        }
        let empty: JSONValue = ["type": "paragraph"]
        content.append(heading("Agenda"))
        content.append(["type": "bulletList", "content": [["type": "listItem", "content": [empty]]]])
        content.append(heading("Notes"))
        content.append(empty)
        content.append(heading("Action items"))
        content.append(["type": "taskList", "content": [["type": "taskItem", "attrs": ["checked": false], "content": [empty]]]])
        text += ["Agenda", "", "Notes", "", "Action items", ""]
        return (["schemaVersion": 1, "type": "doc", "content": .array(content)], text.joined(separator: "\n"))
    }
}
