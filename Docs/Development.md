# Working on Lingora

[Home](../README.md) · [Device setup](Install.md) · [Data pipeline](../Data/README.md) · [Change log](../CHANGELOG.md)

## Local workflow

The build unpacks four compressed SQLite databases. The fifth, [Frequency.db](../Quattro/Frequency.db), is tracked directly. See the [frequency data notes](../Data/README.md) before regenerating it.

Start with the complete repository. Xcode 26 or newer provides the SDKs for the Apple frameworks. The deployment target is iOS 18. The project has one app target and one UI test target. The build uses no remote Swift packages.

```sh
git clone https://github.com/mrliu1212/Lingora-iOS.git
cd Lingora-iOS
git switch -c codex/your-change
open Quattro.xcodeproj
```

Use the shared **Quattro** scheme. Keep signing private in `Config/Local.xcconfig`, using the sample below. The optional file is imported by `Config/Project.xcconfig`. The sample project ID is enough for the simulator.

### Optional signing for contributors

For repeated builds on your own iPhone, follow the [device setup](Install.md) and keep signing values in a local file instead of changing the tracked Xcode project.

```sh
cp -n Config/Local.xcconfig.example Config/Local.xcconfig
open -e Config/Local.xcconfig
```

Set `QUATTRO_APP_ID` to your unique bundle ID. Uncomment `DEVELOPMENT_TEAM[sdk=iphoneos*]` and replace the example with your team ID. The project imports this file when present. Keep the same two values for each update.

## Where a change belongs

| Directory | Entry points and responsibility |
| --- | --- |
| [App](../Quattro/App) | `QuattroApp.swift` owns tabs, search, history and settings. `Library.swift` owns shared state, storage, migrations and pronunciation. `Design.swift` contains reusable controls. |
| [Dictionary](../Quattro/Dictionary) | `Lexicon.swift` defines languages, entries, sense matching and topic inference. `ResultView.swift` owns source overrides, translation tabs and examples. |
| [Verbs](../Quattro/Verbs) | `VerbData.swift` looks up a spelling in the reverse index and matches tense rows. `VerbView.swift` renders tables, highlighted changes, examples and chat links. |
| [Journal](../Quattro/Journal) | `Journal.swift` holds saved entries, visit and chat persistence, calendar calculations and recommendations. `JournalView.swift` links the visible row and date. `TopicEditor.swift` stages bookmark changes. |
| [Daily](../Quattro/Daily) | `Interests.swift` selects the daily exercise. `NewsFeed.swift` validates feeds. `DailyNews.swift` coordinates updates. `ReadingMaterial.swift` prepares translations and learning notes. `ShortRead.swift` and `ReadingText.swift` handle layout and text selection. |
| [Practice](../Quattro/Practice) | `Conversation.swift` displays chat. `Practice.swift` chooses the question language and builds bounded context. `Tutor.swift` invokes Apple Foundation Models and validates answers. |
| [Device](../Quattro/Device) | `OfflineView.swift` reports availability. `Dictation.swift` and `OfflineSpeech.swift` handle permission and local speech recognition. |
| [Data](../Data), [Tools](../Tools) | Compressed databases, attribution and optional Python rebuild utilities. The app reads the databases without running these utilities. |
| [Tests](../Tests), [UITests](../UITests) | Command-line checks and XCUITest flows. Screenshots are test attachments. |

The app folder is an Xcode synchronized group. Add Swift files in the relevant subdirectory. Keep app resources under `Quattro/` and development-only files outside it. Update `Scripts/check.sh` if a command-line test starts depending on another Swift file.

## Data flow and invariants

### Lookup and learning

1. Search cleans the query and calls `Lexicon.lookup`. The app ranks a direct curated match, senses from the supplement and verb candidates. An explicit source language takes precedence.
2. `ResultView` records an entry once per source. Changing a translation tab does not count as another lookup. `SenseList` preserves an explicitly selected sense. A validated verb form can change the displayed title without rewriting the entry ID. Keep non-verb homonyms such as `cita` intact.
3. The active target selects the translation of examples. The source language owns example sentences. A separate study language controls the tutor. Current prompts default to the page language, with a fallback if it is the study language.
4. Word, example and verb discussions share a thread per source and lemma when available. Daily phrases have their own threads. Recent turns are bounded for the model. PracticePlan.foldedIDs counts explicit lines and estimates tokens from newest to oldest. It keeps the latest visible, honors explicit overrides and only affects display. Confirmed deletion removes the scoped SQLite row (including its summary and topic) and the in-memory turn before the next request. Other turns and previously sent requests are unchanged.

### Storage

| Location | Contents |
| --- | --- |
| App bundle | The build verifies `Lexicon.sqlite`, `Atlas.sqlite`, `Labels.sqlite` and `Verbs.sqlite`. The target also bundles `Frequency.db` directly. |
| UserDefaults | `journal` with saved sense IDs and timestamps, `journal-folders`, `journal-removed-topics`, search history, language preferences and daily selection. |
| Application Support | `activity.sqlite` stores visit timestamps and chat turns. `local-cache.json` stores reusable translations and study material. |

Preserve existing saved timestamps and IDs across upgrades. Unknown dates remain unknown. In `JournalWord`, `chosenTopics == nil` means automatic classification and an empty array means the last manual label was removed. Use `Library.topicIDs` to apply the built-in topic exclusions. Deleting a custom folder removes its UUID from manual memberships. Deleting a built-in topic filters it from lists and suggestions until restored. Neither operation should delete words or activity.

### Chat and recent searches

`LookupText` in `Daily/ReadingText.swift` distinguishes daily reading, full chat replies and chat explanations. Chat anchors lookup, speech, quote and dismiss actions below the selected text. Keep search actions conditional on selection and route chat bookmarks through `ResultView`. A partial selection should never inherit a full-sentence explanation. Run `bash Scripts/test-ui.sh Chat24 CollapseEnglish ReadAndLookUp` after changing those interactions.

The general conversation uses the thread ID `chat|general`. A model change does not change thread IDs. All three windows use `selectedHistory` to fit prior turns, excerpts or summaries into the estimated token budget. There is no fixed turn count. See [Chat Agent](ChatAgent.md). It includes local, folded and previous-provider replies. If the language or mode changes, or the learner asks about a previous message, replay the notes once inside the current prompt. Keep instructions for explicit translation requests separate from ordinary follow-ups. The device and cloud paths share the plan. Topic, word and lesson boundaries remain independent.

`ChatModel.swift` defines the five choices, Auto and the per-model usage ledger. `ModelPicker.swift` manages default and next-reply choices. Window overrides persist across replies without changing the Settings defaults. `ChatSettings.swift` stores each secret under a separate Keychain account. Key activation explicitly covers shared history. Never auto-activate the old OpenRouter credential. `ChatAPI.swift` binds model IDs to provider endpoints and validates typed replies. Chat requests require Send or confirmed archive organization. Separately, Auto card completion can send an eligible uncached word and offline senses automatically when a provider is enabled. Review `Dictionary/CardBatch.swift` before changing that path. A failed cloud request falls back to local AI, never to another cloud endpoint.

Use `usage.total_tokens` or the sum of input and completion tokens. Groq's remaining-token header refers to one minute. Keep its day-request snapshot separate. Estimates use device-local days and published free-plan limits. Recheck the values and model IDs against [Groq](https://console.groq.com/docs/rate-limits) and [OpenRouter](https://openrouter.ai/pricing) before release. Missing usage must disable token estimates. Removing or replacing a key clears the corresponding provider's ledger. The simulator isolates credentials and never calls a live cloud endpoint during tests. Run `bash Scripts/test-ui.sh Models25 APISettings24 Quota24 Chat24` for the model picker, key management, fallback and chat flow.

At launch, foregrounding, significant time changes and new lookups, `Library.refreshHistory` prunes the SQLite log to 30 local calendar days and 100 distinct entries, then recalculates visit counts. Saved words and chat remain independent. The defaults list preserves original capitalization. Unknown old search dates cannot establish recency and drop out of search history. Undated bookmarks stay in the Journal.

### Daily reading and privacy

`DailyPlan` chooses one of nine enabled interests per local day. With news enabled, it tries that interest first and can check other selected interests for a same-day story. The RSS reader filters publication dates, domains and invalid summaries. It uses a same-day candidate or falls back to local exercises. News requests reveal normal connection information to publishers. Search text, bookmarks and chat messages are not parameters in those requests. Following an article link opens the publisher’s site.

Translate the original independently into study and help languages using downloaded system resources. Keep whole paragraphs together when sentence counts cannot align. On a translation toggle, apply the new selection and layout without animating two copies of the selectable text. Keep UIKit text selection reset separate from navigation.

### Typical changes

- **Add a UI label.** Add a Chinese key in [Interface.json](../Quattro/Interface.json) with English, Italian and Spanish values, then an optional German translation. Use `ui.t` for controls and the selected explanation language for learning content. Check all four interface languages.
- **Improve a word or topic.** Inspect the selected sense ID first. For reviewed examples, see `UsageNotes.txt` and `Tableware.txt`. For broader classification, inspect `Lexicon.topics` and `Tools/topics.py`. Test homonyms and legacy bookmarks. Changes to stored automatic labels need a versioned migration in `Library`.
- **Add a daily topic or exercise.** Update `Interests.swift` and the relevant feed list, `DailyTopics.txt`, `DailyFocus.txt`, `ShortReads.txt` and `ReadingExtras.txt`. Each translation must align across all four languages. Exercise IDs and file order matter. Update coverage expectations in `InterestChecks.swift`.
- **Change model prompts.** Review `PracticePlan` and `Tutor` together. Keep the availability and cancellation paths. Check a device with and without a ready model. Simulator demo answers do not measure model output.

## Verification

Run the offline checks on a Mac with Xcode and Python 3. The script expands the committed data into `.build/checks`, compiles eight Swift entry points and verifies the verb index. It does not replace local data rebuilds.

```sh
bash Scripts/check.sh
xcrun simctl list devices available
```

### Optional model check

On an iPhone with Apple Intelligence ready, set the build condition `QUATTRO_AI_CHECK` for a test build only, then launch it with `--test-tutor --test-model-context` in Xcode. A fixed conversation mimics a folded Groq exchange about Toledo. The local model has to recall the city in Spanish and include a Chinese explanation. Look for `TUTOR_STATUS passed` in the console. No key is required. Remove the test condition and launch arguments for distribution.

On an Apple silicon Mac with macOS 26, run the same check from the project directory after the offline checks.

```sh
xcrun swiftc -D QUATTRO_AI_CHECK -target arm64-apple-macos26.0 \
  -module-cache-path .build/checks/modules Quattro/Dictionary/Lexicon.swift \
  Quattro/Verbs/VerbData.swift Quattro/Journal/Journal.swift \
  Quattro/Practice/Practice.swift Quattro/Practice/Tutor.swift Quattro/Daily/Lesson.swift \
  Quattro/App/Localization.swift Tests/DeviceContext.swift -o .build/checks/DeviceContext
.build/checks/DeviceContext --test-tutor --test-model-context
```

### Interface and release checks

For the focused UI tests, choose an installed simulator name. The suite below covers reading, deletion, saving, the calendar, three verb languages and ambiguous lemmas.

```sh
SIMULATOR="iPhone 17" bash Scripts/test-ui.sh
```

For the complete UI test target, run **Product → Test** in Xcode. For a build that needs no personal signing setup, use the following command.

```sh
xcodebuild -project Quattro.xcodeproj -scheme Quattro \
  -configuration Release -destination 'generic/platform=iOS' \
  -derivedDataPath .build/unsigned CODE_SIGNING_ALLOWED=NO build
```

On device, turn news off and check airplane-mode lookup, examples, conjugation, the Journal and cold launch. Re-enable networking to check RSS freshness. Exercise the device model, microphone and downloaded translation packs separately.

## Release and publish

1. Keep changes on a branch. Review `git status --short` and `git diff`. Use the same team and bundle identifier to update your own device without uninstalling it.
2. Update both Debug and Release values of `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in the project for a new build. Update [the release notes](../CHANGELOG.md) and refresh any affected screenshots with demo data.
3. Run the tests above. Review staged paths and contents. Never commit signing settings, build output, chat logs, real bookmarks, credentials or raw provider downloads.

```sh
git add -p
# Stage any new files explicitly after reviewing them.
git diff --cached --stat
git diff --cached --check
git commit -m "Describe the user-visible change"
git push -u origin HEAD
```

4. Open a pull request against `main`. For a fork, push to your fork and select the upstream repo as the base. After merge, update your local branch with `git switch main` and `git pull --ff-only`.
5. For a release, tag the reviewed commit with a new version such as `v2.3.1`, push that tag and use **GitHub → Releases → Draft a new release**. Include user-facing changes, the minimum iOS version and device-only limitations. Verify a fresh download. Publish source only. Personal provisioning profiles are tied to the developer’s device.

### App icon

Edit the three vector layers in `Quattro/Lingora.icon` with Icon Composer. Both build configurations select Lingora. The white background and independent sky blue, blue and green glass layers are compiled by Xcode. Refresh `Docs/Images/LingoraIcon.png` after artwork changes.
