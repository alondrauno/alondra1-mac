import Foundation

// Todo-first desktop (HEYGenda desktop optional modules spec): To-do is always on. On the Mac, Mail and Notes are
// optional modules, off for a new installation or a new macOS user until chosen in the first-run setup or in
// Settings → Features. The choice is stored in this user's preferences on this Mac: never synced, never read from the
// cloud. iOS (like Web and Android) has no optional modules: standalone Notes and Mail are not shown there at all.

/// The optional modules. To-do is not one of them: nothing can turn it off.
public enum OptionalModule: String, CaseIterable, Sendable {
    case mail, notes
}

/// Which optional modules are on, and where that choice came from.
public struct FeatureState: Equatable, Sendable {
    public enum Origin: String, Sendable {
        /// Nothing chosen yet: To-do only.
        case `default`
        /// Chosen in the first-run setup (the Mac app has no installer; it is distributed as an app bundle).
        case setup
        /// Decided once for an installation of an earlier version, from what was in use there.
        case migration
        /// Changed in Settings → Features.
        case settings
        /// The saved choice could not be read; To-do only until the user chooses again.
        case recovered
        /// For this run only (screenshots and UI tests); never saved.
        case session
    }

    public var mail: Bool
    public var notes: Bool
    public var origin: Origin

    public init(mail: Bool, notes: Bool, origin: Origin) {
        self.mail = mail; self.notes = notes; self.origin = origin
    }

    public static func todoOnly(_ origin: Origin = .default) -> FeatureState { FeatureState(mail: false, notes: false, origin: origin) }

    public func isOn(_ module: OptionalModule) -> Bool { module == .mail ? mail : notes }

    public func with(_ module: OptionalModule, _ on: Bool, origin: Origin) -> FeatureState {
        var next = self
        if module == .mail { next.mail = on } else { next.notes = on }
        next.origin = origin
        return next
    }

    /// "todo", "todo,mail", "todo,notes", "todo,mail,notes".
    public var moduleList: String { (["todo"] + (mail ? ["mail"] : []) + (notes ? ["notes"] : [])).joined(separator: ",") }
}

/// The stored form: the same JSON as the Windows app's features.json. Reading is strict: anything that is not a clear
/// choice gives nil, so a damaged value never turns a module on.
public enum FeatureFile {
    public static let schemaVersion = 1
    public static let maxBytes = 4096

    public static func serialize(_ state: FeatureState, updated: Date) -> String {
        let stamp = ISO8601DateFormatter().string(from: updated)
        return #"{"schemaVersion":1,"modules":{"todo":true,"mail":\#(state.mail),"notes":\#(state.notes)},"origin":"\#(state.origin.rawValue)","updatedUtc":"\#(stamp)"}"#
    }

    public static func parse(_ text: String?, fallback: FeatureState.Origin = .settings) -> FeatureState? {
        guard let text, !text.isEmpty, text.utf8.count <= maxBytes, let data = text.data(using: .utf8),
              let root = (try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])) as? [String: Any],
              let version = root["schemaVersion"] as? NSNumber, !isBool(version), version.intValue >= 1,
              let modules = root["modules"] as? [String: Any] else { return nil }
        // A module that is not named is off; a named one needs true or false.
        func flag(_ key: String) -> Bool? {
            guard let value = modules[key] else { return false }
            guard let number = value as? NSNumber, isBool(number) else { return nil }
            return number.boolValue
        }
        guard let mail = flag("mail"), let notes = flag("notes"), flag("todo") != nil else { return nil }
        let origin = (root["origin"] as? String).flatMap(FeatureState.Origin.init(rawValue:)) ?? fallback
        return FeatureState(mail: mail, notes: notes, origin: origin)
    }

    /// "mail,notes" and the like (screenshots and UI tests); nil when a name is unknown.
    public static func parseModuleList(_ list: String, origin: FeatureState.Origin) -> FeatureState? {
        var state = FeatureState.todoOnly(origin)
        for part in list.split(separator: ",").map({ $0.trimmingCharacters(in: .whitespaces).lowercased() }) where !part.isEmpty {
            switch part {
            case "todo": break
            case "mail": state.mail = true
            case "notes": state.notes = true
            default: return nil
            }
        }
        return state
    }

    private static func isBool(_ n: NSNumber) -> Bool { CFGetTypeID(n) == CFBooleanGetTypeID() }
}

/// The choice in this macOS user's preferences (UserDefaults: per user, per installation, written atomically).
public struct FeatureStore {
    public static let key = "features"
    public static let invalidKey = "features.invalid"
    let prefs: UserDefaults

    public init(prefs: UserDefaults) { self.prefs = prefs }

    /// The saved choice; nil when there is none. A value that is not a valid choice is kept under features.invalid.
    public func load() -> (state: FeatureState?, unreadable: Bool) {
        guard let raw = prefs.object(forKey: Self.key) else { return (nil, false) }
        if let text = raw as? String, let state = FeatureFile.parse(text) { return (state, false) }
        prefs.set((raw as? String) ?? String(describing: raw), forKey: Self.invalidKey)
        return (nil, true)
    }

    public func save(_ state: FeatureState, now: Date = Date()) {
        prefs.set(FeatureFile.serialize(state, updated: now), forKey: Self.key)
    }
}

public enum FeatureBootstrap {
    /// 1. A saved choice wins (an update or reinstall with the preferences kept never resets it).
    /// 2. A damaged one: To-do only, kept for recovery, the user asked again in Settings → Features.
    /// 3. Otherwise, once: an installation of an earlier version keeps Notes when notes exist (Mail was never available
    ///    on the Mac, so it stays off); a new installation gets To-do only and the first-run setup asks.
    public static func resolve(store: FeatureStore, existingInstall: Bool, noteCount: () -> Int, now: Date = Date()) -> FeatureState {
        let saved = store.load()
        if let state = saved.state { return state }
        let chosen: FeatureState
        if saved.unreadable {
            chosen = .todoOnly(.recovered)
        } else if existingInstall {
            chosen = FeatureState(mail: false, notes: noteCount() > 0, origin: .migration)
        } else {
            chosen = .todoOnly(.default)
        }
        store.save(chosen, now: now)
        return chosen
    }
}
