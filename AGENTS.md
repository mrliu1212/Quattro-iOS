# Lingora contributor handoff

The app is a native iPhone project. Start with [the current handoff](Docs/Handoff.md), [the README](README.md), [the architecture guide](Docs/Development.md) and [the current changes](CHANGELOG.md). The public upstream is https://github.com/mrliu1212/Lingora-iOS. Run commands from the directory containing `Quattro.xcodeproj`.

Read [Chat agent design](Docs/ChatAgent.md) for the current model pipeline, prompt controls, archive privacy and future Wiki decisions.

## Quick orientation

- UI is SwiftUI. The app deploys on iOS 18 and uses iOS 26 APIs behind availability checks. Build with Xcode 26 or newer. The shared scheme is `Quattro`.
- Search starts in `Quattro/App/QuattroApp.swift`. Shared state and migrations are in `App/Library.swift`. Feature folders under `Quattro/` are Dictionary, Verbs, Journal, Practice, Daily and Device.
- App strings use Chinese keys and an array ordered English, Italian, Spanish and optionally German in `Quattro/Interface.json`. Preserve the language order.
- Read [the data guide](Data/README.md) before touching dictionaries. A normal build unpacks `Data/*.sqlite.gz*` and verifies checksums. Direct edits to local `Quattro/*.sqlite` do not change a release. Preserve data notices.
- Auto prefers an enabled Groq account, uses OpenRouter if only that provider is enabled, and otherwise uses Apple’s local model. Cloud sends share selected turns and summaries from the same thread, including device replies. Keep provider credentials separate in Keychain. UI fixtures use a separate Keychain service. News uses public RSS and must remain optional. Test both offline fallback and same-day filtering.

## Maintain user data

Keep `Entry.id` stable. Bookmarks and visits use the searched form, even when the visible title is its lemma. Verb conversations can share a lemma thread. Preserve old saved senses, labels, undated entries and folded turns on migration. Topic deletion must leave bookmarks intact. Use test defaults and a temporary activity database for fixtures.

## Make and verify a change

1. Inspect `git status -sb`. Preserve other work. Start a focused branch from the desired base. The project synchronizes source folders automatically.
2. Run `bash Scripts/check.sh` for offline checks. Run `bash Scripts/test-ui.sh` for the focused UI tests. To select cases, use `bash Scripts/test-ui.sh Verb CategoryRemoval`. Override `SIMULATOR` if needed.
3. For device testing, see [Install.md](Docs/Install.md). Reuse the local team and ID for an in-place update. Do not uninstall a learner’s app to test a migration. Device-only model behavior requires a supported phone.
4. Before release, update both configurations, documentation and tests. Verify public screenshots use demo content. Check the staged diff for signing details, logs, personal data and build products.
5. [Publish changes](Docs/Development.md#release-and-publish) from the reviewed branch when the owner requests publication. Do not commit `Config/Local.xcconfig` or substitute a real developer identity in shared settings.
