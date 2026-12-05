import Foundation
import Testing
@testable import HeyGendaKit

/// Todo-first desktop (desktop optional modules spec §11): To-do always on; Mail and Notes off until chosen; a damaged
/// value never turns a module on; a saved choice is never reset.
struct FeatureTests {
    func prefs() -> UserDefaults {
        let name = "heygenda.features.tests.\(UUID().uuidString)"
        return UserDefaults(suiteName: name)!
    }

    @Test func aNewInstallationIsTodoOnlyAndAsksInTheFirstRunSetup() {
        let store = FeatureStore(prefs: prefs())
        let state = FeatureBootstrap.resolve(store: store, existingInstall: false, noteCount: { 7 })
        #expect(state == .todoOnly(.default))
        #expect(state.moduleList == "todo")
        #expect(store.load().state == .todoOnly(.default))
    }

    @Test func anEarlierInstallationKeepsNotesOnlyWhenItHasNotes() {
        let used = FeatureBootstrap.resolve(store: FeatureStore(prefs: prefs()), existingInstall: true, noteCount: { 2 })
        #expect(used == FeatureState(mail: false, notes: true, origin: .migration))
        let unused = FeatureBootstrap.resolve(store: FeatureStore(prefs: prefs()), existingInstall: true, noteCount: { 0 })
        #expect(unused == FeatureState(mail: false, notes: false, origin: .migration))
    }

    @Test func aSavedChoiceWinsAndMigrationRunsOnce() {
        let store = FeatureStore(prefs: prefs())
        store.save(FeatureState(mail: true, notes: false, origin: .settings))
        let state = FeatureBootstrap.resolve(store: store, existingInstall: true, noteCount: { 9 })
        #expect(state == FeatureState(mail: true, notes: false, origin: .settings))
        let migrated = FeatureStore(prefs: prefs())
        _ = FeatureBootstrap.resolve(store: migrated, existingInstall: true, noteCount: { 0 })
        #expect(FeatureBootstrap.resolve(store: migrated, existingInstall: true, noteCount: { 5 }).notes == false)
    }

    @Test(arguments: ["", "not json", "[]", #"{"schemaVersion":1}"#, #"{"schemaVersion":0,"modules":{"mail":true}}"#,
                      #"{"schemaVersion":1,"modules":{"mail":"true","notes":false}}"#, #"{"schemaVersion":1,"modules":{"mail":1,"notes":false}}"#,
                      #"{"schemaVersion":1,"modules":{"mail":true,"notes":null}}"#, #"{"schemaVersion":true,"modules":{"mail":true}}"#])
    func aDamagedChoiceNeverTurnsAModuleOn(_ text: String) {
        let p = prefs()
        p.set(text, forKey: FeatureStore.key)
        let state = FeatureBootstrap.resolve(store: FeatureStore(prefs: p), existingInstall: true, noteCount: { 3 })
        #expect(state == .todoOnly(.recovered))
        #expect(p.string(forKey: FeatureStore.invalidKey) == text)
    }

    @Test func theStoredFormIsTheWindowsFormat() {
        let text = FeatureFile.serialize(FeatureState(mail: false, notes: true, origin: .setup), updated: Date(timeIntervalSince1970: 0))
        #expect(text == #"{"schemaVersion":1,"modules":{"todo":true,"mail":false,"notes":true},"origin":"setup","updatedUtc":"1970-01-01T00:00:00Z"}"#)
        #expect(FeatureFile.parse(text) == FeatureState(mail: false, notes: true, origin: .setup))
        // A later version is read for the same keys; To-do cannot be turned off.
        let later = FeatureFile.parse(#"{"schemaVersion":3,"modules":{"todo":false,"mail":true,"calendar":true}}"#)
        #expect(later == FeatureState(mail: true, notes: false, origin: .settings))
        #expect(later?.moduleList == "todo,mail")
    }

    @Test func moduleListsForScreenshotRuns() {
        #expect(FeatureFile.parseModuleList("mail, Notes", origin: .session) == FeatureState(mail: true, notes: true, origin: .session))
        #expect(FeatureFile.parseModuleList("", origin: .session) == .todoOnly(.session))
        #expect(FeatureFile.parseModuleList("chat", origin: .session) == nil)
    }
}
