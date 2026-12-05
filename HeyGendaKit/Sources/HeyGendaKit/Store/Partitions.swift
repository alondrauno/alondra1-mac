import Foundation

/// Account isolation: one database per partition. The local-only partition is used without an account; once Cloud
/// Sync binds it to an account and space, a different account never sees it. Signing out offers to keep or remove it.
public final class Partitions: @unchecked Sendable {
    public let root: URL
    private let registryURL: URL

    public struct Entry: Codable, Sendable, Equatable {
        public var name: String
        public var userId: String?
        public var tenantId: String?
    }

    struct Registry: Codable { var active: String; var entries: [Entry] }

    public init(root: URL) {
        self.root = root
        registryURL = root.appendingPathComponent("partitions.json")
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    private func load() -> Registry {
        (try? JSONDecoder().decode(Registry.self, from: Data(contentsOf: registryURL))) ?? Registry(active: "local", entries: [Entry(name: "local")])
    }

    private func save(_ r: Registry) { try? JSONEncoder().encode(r).write(to: registryURL, options: .atomic) }

    public var active: Entry { let r = load(); return r.entries.first { $0.name == r.active } ?? Entry(name: r.active) }

    public func directory(_ name: String) -> URL { root.appendingPathComponent("accounts").appendingPathComponent(name) }

    /// The partition to use after `userId` signed in: theirs if it exists; the current one if it is still unbound
    /// (local data joins the account after the merge preview); otherwise a new empty one.
    @discardableResult
    public func select(forUser userId: String) -> Entry {
        var r = load()
        if let mine = r.entries.first(where: { $0.userId == userId }) {
            r.active = mine.name
        } else if let current = r.entries.first(where: { $0.name == r.active }), current.userId == nil {
            r.entries = r.entries.map { $0.name == current.name ? Entry(name: $0.name, userId: userId, tenantId: nil) : $0 }
        } else {
            let entry = Entry(name: "u-" + String(userId.prefix(36)).replacingOccurrences(of: "/", with: ""), userId: userId)
            r.entries.append(entry)
            r.active = entry.name
        }
        save(r)
        return active
    }

    public func bind(tenantId: String) {
        var r = load()
        r.entries = r.entries.map { $0.name == r.active ? Entry(name: $0.name, userId: $0.userId, tenantId: tenantId) : $0 }
        save(r)
    }

    /// After sign-out: removes the account's local copy when asked, and switches to a fresh local-only partition.
    /// Kept data stays bound to its account and comes back only when that account signs in again.
    public func signedOut(removeData: Bool) {
        var r = load()
        let current = r.active
        if removeData {
            try? FileManager.default.removeItem(at: directory(current))
            r.entries.removeAll { $0.name == current }
        }
        if let free = r.entries.first(where: { $0.userId == nil }) {
            r.active = free.name
        } else {
            let name = "local-" + Ids.newId().prefix(8)
            r.entries.append(Entry(name: name))
            r.active = name
        }
        save(r)
    }

    /// Deletes one partition's files (Settings → Delete local data) and starts it empty.
    public func wipe(_ name: String) {
        try? FileManager.default.removeItem(at: directory(name))
    }
}
