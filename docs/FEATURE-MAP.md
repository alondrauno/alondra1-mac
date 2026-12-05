# Feature map and parity matrix: Hey Genda for Mac and iPhone

One table for both Apple clients, because they share `HeyGendaKit` (core and SwiftUI). The Mac follows the
**Windows** app, the iPhone follows the **Android** app. IDs match the Windows and Android maps (`TODO-…`, `NOTE-…`).
The same file is kept in heygenda-ios.

**Status:** **Done**: implemented and covered by the named tests. **Partial**: works with the stated limit.
**Gap**: not implemented. **Blocked**: needs something outside these repositories (see
[DELIVERY-NOTES.md](DELIVERY-NOTES.md#blockers-and-owner-decisions)). Nothing is marked Done without a test or a
recorded manual check.

**Tests:** `K` = HeyGendaKit unit tests (Swift Testing, `swift test`), `E2E` = two-device test against the real
backend devserver (`DevServerIntegrationTests`), `UI-i` = iPhone XCUITest (CI), `S` = shown in the committed
screenshots (Mac: generated locally; iPhone: generated in CI). Code paths are relative to `HeyGendaKit/Sources/`.

## Shell and navigation

| ID | Feature | Reference | Apple implementation | Tests | Mac | iPhone |
| --- | --- | --- | --- | --- | --- | --- |
| SHELL-NAV-01 | iPhone: My Day, Planned, Lists tabs (no standalone Notes or Mail: Todo-first desktop spec §8); calendar is Planned's Calendar view | Android `AppNavigation.kt` | iPhone `App/PhoneRoot.swift` | UI-i `testTodoTabsAndModuleSwitcherWithoutNotesOrMail`, `testANoteIsNeverOpenedOrFound`, S | n/a | Done |
| SHELL-NAV-02 | Mac: header with rounded module tabs (To-do, Calendar, Contacts, plus Notes and Mail when turned on), sidebar · content · details panels, resizable | Windows `MainWindow.xaml`, UI-DESIGN | Mac `Sources/HeyGendaMac/MacShell.swift` (HSplitView) | S | Done | n/a |
| SHELL-NAV-03 | Deep links `alondra1://task|note|event/{id}` | Android | `App.swift` / `HeyGendaApp.swift` (`AppDelegate.open`) | manual | Done | Done |
| SHELL-MOD-01 | iPhone module switcher for Mail, Calendar, Contacts (accessible menu) | spec | `PhoneRoot.toolbar` | UI-i | n/a | Done |
| SHELL-KEY-01 | Menu bar commands and shortcuts (⌘N task, ⇧⌘N note, ⌘1–5 modules, ⌘E search, ⌘R sync, ⌘↩ complete, Delete) | Windows shortcuts | `AppCommands` | manual | Done | n/a |
| SHELL-DND-01 | Drag a task onto a list in the sidebar | Windows | `TodoModule.listRow` (`dropDestination`) | manual | Done | n/a |
| SHELL-CTX-01 | Context menus on tasks, lists, notes, events | Windows | `TaskMenu`, `ListContextMenu`, `NoteMenu` | manual | Done | Done (long-press) |
| SHELL-ONB-01 | First run: welcome, start with examples or empty; on the Mac also choose Notes and Mail (both off by default) | Android `WelcomeScreen`, Todo-first desktop spec §5 | `HeyGendaUI/Fixtures.swift` (`WelcomeView`) | manual | Done | Done |
| SHELL-FEAT-01 | Mac optional modules: To-do always on; Notes and Mail off until chosen; Settings → Features; an existing install with notes keeps Notes; a damaged saved choice falls back to To-do only and says so; a turned-off module shows no tab, menu command, search results, links or picture downloads | Todo-first desktop spec §4–§7 | `HeyGendaKit/Core/Features.swift`, `AppModel.setModule`, `FeaturesSettings`, `MacShell` | K `FeatureTests`, S `todo-only-my-day`, `settings-features` | Done | n/a (no Features page: spec §8) |
| SHELL-SRCH-01 | One search across tasks, notes (full text, only while Notes is on: Mac), events, #tags; module-scoped on Mac | Android `SearchRepository`, Windows | `Workspace.search` (SQLite FTS5), `SearchView` | K, UI-i `testSearchFindsTasks`, S | Done | Done |
| SHELL-UNDO-01 | Undo for complete, delete, trash | Android | `AppModel.offerUndo`, `UndoBar` | UI-i `testQuickAddCompleteAndUndo` | Done | Done |
| SHELL-WIN-01 | Native window controls, multiple monitors, resizable panels | Windows | AppKit window, `WindowConfigurator` | manual | Done | n/a |

## To-do

| ID | Feature | Reference | Apple implementation | Tests | Mac | iPhone |
| --- | --- | --- | --- | --- | --- | --- |
| TODO-TASK-01/02 | Create, edit, delete, complete, reopen; title 1–500, notes, important | Windows `TaskBoard`, Android | `Workspace` tasks, `TaskDetailView` | K, UI-i, E2E | Done | Done |
| TODO-TASK-03 | Steps: add, check, reorder, remove; unknown keys kept | Android `TaskJson` | `TodoTask.subtasks` over contract JSON | K `typedViewsReadTheFixture`, E2E | Done | Done |
| TODO-TASK-06 | File attachments: private copy by SHA-256, upload before the task, download on demand with hash check, risky types share-only | Android `TaskFiles` | `Workspace.attach`, `SyncEngine.uploadTaskFiles/downloadTaskFile`, `AttachmentRow` | K `picturesAreCheckedFromTheirBytes`, S | Done | Done |
| TODO-TASK-06b | Attachment three-way merge on conflict | backend fixture `merge-attachments.json` | `AttachmentMerge` | K (shared cases) | Done | Done |
| TODO-TASK-08 | Move a task to another list (menu, detail, drag on Mac) | Android | `TaskMenu`, `TaskDetailView.listRow` | manual | Done | Done |
| TODO-TASK-10 | Task remembers the note it came from (`sourceNoteId`) | Android | `Workspace.taskFromChecklist` | manual | Done | Done |
| TODO-DATE-01…05 | Due date and time, My Day (explicit), repeats with series anchor, completion moves to next occurrence, start date | Windows `Recurrence` (normative) | `Rules/TaskRules.swift` | K `RecurrenceTests`, E2E | Done | Done |
| TODO-HIST-01 | Completion history, one record per occurrence, sent as `append_completion` | Android | `TaskCompletion`, `SyncEngine.mutation(for:)` | K, E2E | Done | Done |
| TODO-REM-01 | Several reminders per task; delivery state device-local | Android | `TaskReminder`, `Wire.outgoing/incoming`, `NotificationScheduler` | K `deviceLocalStateNeverTravels` | Done | Done |
| TODO-LIST-01…03 | Lists: create, rename, reorder, color, delete (asks: move tasks or delete); groups, collapse (device-local) | Android, Windows | `Workspace` lists/groups, `ListsManager`, `ListContextMenu` | K | Done | Done |
| TODO-VIEW-01 | My Day, Important, Planned, Upcoming, Overdue, All, Completed, Unscheduled | Windows `TaskQueries` | `TaskRules.matches` | K `viewsFollowTheSharedRules`, S | Done | Done |
| TODO-VIEW-02/03/06 | Sort (my order, due date, importance, created, title), status filter, counts from the same rules | Windows | `TaskRules.sort/counts`, `TaskListView.header` | K | Done | Done |
| TODO-ADD-03 | Quick add in context (My Day, Important, list) | Android | `AppModel.addTask(_:in:)`, `Composer` | UI-i | Done | Done |
| TODO-ADD-01 | Natural-language quick add | Windows | — | — | Gap | Gap |
| TODO-DATA-01 | Export and import the `alondra1-todo` document | Windows | `TodoTransfer`, Settings → Privacy & data | K golden fixture | Done | Done |
| TODO-MAGIC-01 | Magic Lists | spec name; in this codebase "Plan for me" (backend `/v1/planning`) | `Cloud/Planning.swift`, `PlanForMeView` | manual (needs signed-in DEV account) | Partial | Partial |

## Notes

Standalone Notes are an optional module of the Mac app (off until chosen; Settings → Features) and are not shown on the
iPhone (Todo-first desktop spec). The rows below describe the Mac.

| ID | Feature | Reference | Apple implementation | Tests | Mac | iPhone |
| --- | --- | --- | --- | --- | --- | --- |
| NOTE-EDIT-01 | Same rich editor as Windows and Android (shared Tiptap bundle): headings, font size and color, lists, checklists, tables, pictures, links, find | backend `contract/notes-editor` | `NoteEditor.swift` (WKWebView, host bridge, private schemes) | S | Done | n/a |
| NOTE-EDIT-08 | Unknown content kept; newer schema read-only | note-document-v1 | `NoteDocument.isReadOnly`, JSON store | K, E2E (unknown node round trip) | Done | n/a |
| NOTE-ORG-02…10 | All notes, Favorites, folders, Archive, Trash with counts; favorite, pin, archive, move; folders new/rename/delete (notes kept); Trash 30 days, empty (asks); sort; previews and thumbnails | Android | `NotesViews.swift`, `Workspace` notes | K, S | Done | n/a |
| NOTE-ORG-07 | Nested folders UI | Windows | parent ids kept, flat UI | — | Gap | Gap |
| NOTE-PIC-01/02/05 | Pictures from the picker (photo picker on iPhone, file picker on Mac) or paste; PNG/JPEG/GIF/WebP checked from bytes; 20 MB each | Android | `Workspace.storePicture`, `EditorController` | K | Done | n/a |
| NOTE-PIC-06 | Loading pasted web pictures | Windows | refused with a message (no outgoing requests from notes) | — | Gap | Gap |
| NOTE-SAVE-01/02/04 | Autosave after typing stops; save on leave/background; 2 MB limit | Android | `EditorController.flush`, `saveFromEditor` | manual | Done | n/a |
| NOTE-SRCH-01 | Full-text search | Android FTS4 | FTS5 `search` table | K | Done | n/a |
| NOTE-LINK-01/02/04 | Link a task or event; chips open it; meeting notes from an event | Android | `LinkPicker`, `NoteScreen.linkChip`, `Workspace.meetingNote` | K `meetingNotesTemplate` | Done | n/a |
| NOTE-LIST-03 | Checklist item → task, linked | Android | `checklistToTask` bridge message | manual | Done | n/a |
| NOTE-SHARE-02 | Share a note as text | Android | `NoteMenu` ShareLink | manual | Done | n/a |
| NOTE-SHARE-01 | Share text/pictures from other apps into a new note | Android | needs a Share extension target | — | n/a | Gap |
| NOTE-SYNC-01…05 | Notes, folders, pictures sync; conflict keeps both; banner and Compare; keep either, combine, keep both | Android `NoteMerge` | `SyncEngine.keepBoth`, `NoteMerge`, `NoteConflictView` | K `conflictKeepsBothVersionsAndReportsAnIssue`, `mergeKeepsEveryLine`, E2E | Done | Data synced, not shown |

## Calendar

| ID | Feature | Reference | Apple implementation | Tests | Mac | iPhone |
| --- | --- | --- | --- | --- | --- | --- |
| CAL-VIEW-01/04/05/06 | Month grid with day panel, 60-day agenda, filter Events/Tasks/Both, add task or event from a day | Android | `CalendarViews.swift` | S | Done | Done |
| CAL-EDIT-01…04 | Create, edit, delete (Undo): title, description, all day, start, end, reminder; timed = UTC + zone, all-day = dates; end ≥ start; moving keeps duration | Android `EventRules` | `CalendarEvent`, `EventRules`, `EventEditor` | K `EventTests` (DST, all-day across zones) | Done | Done |
| CAL-MEET-01 | Meeting notes from an event | Windows template | `Workspace.meetingNote` | K | Done | Done |
| CAL-REP-01 | Repeating events | — (Android Gap; calendar-v1 has no recurrence) | — | — | Gap | Gap |
| CAL-ATT-01 | Attendees, provider calendars (Microsoft 365, Google) | Windows providers | needs provider OAuth for Apple bundle ids | — | Blocked | Blocked |

## Tags

| ID | Feature | Reference | Apple implementation | Tests | Mac | iPhone |
| --- | --- | --- | --- | --- | --- | --- |
| TAG-01…06 | One tag across tasks, notes, events; unique by case-folded name; link ids identical to other clients; picker; filters; Settings → Tags with usage; show items; sync with offline duplicate merge | Android `TagRules`, backend | `EventTagRules.swift`, `Workspace` tags, `TagViews.swift`, `SyncEngine.mergeDuplicateTags` | K `TagTests` (shared vectors), `duplicateTagsMadeOfflineMerge`, E2E | Done | Done |

## Mail and contacts

| ID | Feature | Reference | Apple implementation | Tests | Mac | iPhone |
| --- | --- | --- | --- | --- | --- | --- |
| MAIL-* | Accounts (Microsoft 365, Google, IMAP/POP/SMTP), folders, unified views, reading (HTML sanitized), compose/reply/forward/drafts, flags, archive, spam, delete, signatures, tags, archive search; ten accounts | Windows only | Mail module shows an explicit "not available yet" state | S | Blocked | Blocked |
| RULE-*, BLOCK-* | Incoming/outgoing rules, blocked senders | Windows only (single rule processor by design) | — | — | Blocked | Blocked |
| CONT-LIST-01/02 | Contacts list and search | Windows (provider contacts) | Apple Contacts (permission-based) | S (fixture source) | Partial | Partial |
| CONT-EDIT-01 | Create, edit, delete; pictures, several phones and emails, groups | Windows Gap | `AppleContacts.save/delete`, `ContactEditor` | manual | Done (device contacts) | Done (device contacts) |
| CONT-SYNC-01 | Provider contact sync | Windows | needs provider OAuth | — | Blocked | Blocked |

## Account, cloud and sync

| ID | Feature | Reference | Apple implementation | Tests | Mac | iPhone |
| --- | --- | --- | --- | --- | --- | --- |
| CLOUD-AUTH-01/02 | Passwordless email code, unified sign-up/sign-in, refresh rotation, logout; refresh token in Keychain only | Android | `APIClient`, `KeychainSecrets`, `AccountSettings` | K `signInStoresTheRefreshTokenOnlyInTheSecretStore`, E2E | Done | Done |
| CLOUD-DISC-01…03 | Signed discovery (Ed25519), primary/mirror/cache, failover only on transport and 502/503/504 | infra `discovery/README.md` | `Discovery`, `EndpointResolver`, `APIClient.send` | K all 32 shared cases, `failsOverOnGatewayErrorsButNotOnClientErrors` | Done | Done |
| CLOUD-ENV-01 | DEV only: dev discovery and keys, no production endpoints | Android flavors | `BuildEnvironment`, `scripts/check-environment.sh` | CI | Done | Done |
| CLOUD-PLAN-01 | Plans and entitlements from the server; no purchases | backend billing | `UsageSettings` | manual | Done | Done |
| CLOUD-ISO-01 | Account isolation: one database per partition; another account never sees it; sign-out keeps or removes it | spec §11 | `Partitions`, `AppModel.verify/signOut` | K `accountsNeverShareALocalDatabase` | Done | Done |
| CLOUD-SPACE-01 | Choose among several spaces | Android Gap | Personal space | — | Gap | Gap |
| SYNC-* | Outbox in the same transaction, push then pull, patch with removed fields as null, pull never overwrites unsent edits, conflicts keep both, expired cursor re-bootstrap, lost access stops sync and keeps data, pictures and files before their object | ADR 0005, Android `SyncEngine` | `SyncEngine`, `Store` | K `SyncTests` (fake cloud), E2E (real backend) | Done | Done |
| SYNC-BG-01 | Background sync | Android WorkManager | iPhone `BGAppRefreshTask` (best effort); Mac while running | manual | Partial | Partial |

## Settings, privacy, accessibility

| ID | Feature | Reference | Apple implementation | Tests | Mac | iPhone |
| --- | --- | --- | --- | --- | --- | --- |
| SET-GEN-01/02 | Theme (dark default, light, system), first day of week, 24-hour time, default list | Android | `AppearanceSettings`, `GeneralSettings` | S | Done | Done |
| SET-PRIV-01/02/03 | Delete local data with typed DELETE; no OS cloud backup of data; no analytics | Android | `PrivacySettings`, `Store` (`isExcludedFromBackup`) | manual | Done | Done |
| SET-ABOUT-01 | Version, environment, Copy diagnostics (no email, ids, contents), Send feedback | Android | `AboutSettings`, `AppModel.diagnostics` | manual | Done | Done |
| REM-* | Reminder notifications, permission asked when a reminder is set, lock-screen privacy on by default, all-day at 09:00 | Android | `NotificationScheduler` | K `EventTests` | Done | Done |
| SET-ACC-01 | Accessible labels, Dynamic Type, keyboard on Mac | Android | labels throughout | UI-i `testAccessibilityLargeText` (accessibility audit) | Partial | Partial |
| SET-BG-01 | Background picture | Windows | built-in Misty mountains, on/off | S | Partial | Partial |
