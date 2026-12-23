<p align="center">
  <img src="Quattro/Assets.xcassets/AppIcon.appiconset/Icon.png" width="82" alt="Quattro app icon">
</p>
<h1 align="center">Quattro</h1>
<p align="center"><b>A pocket dictionary for moving between four languages.</b><br>
Español · Italiano · English · 简体中文</p>
<p align="center">
  <a href="Docs/Guide.zh-Hans.md">中文使用指南</a> ·
  <a href="Docs/Install.md">Run on an iPhone</a> ·
  <a href="Docs/Development.md">Developer guide</a> ·
  <a href="CHANGELOG.md">What’s new</a>
</p>

Search for **quiero**. Quattro finds **querer**, identifies the first-person singular present, and opens the conjugation table on the matching row. Switch the explanation to Italian, read the Spanish examples, then save the word to revisit later. This whole sequence works offline with the bundled data.

| Look up a word | See it in context | Review your journal |
|:---:|:---:|:---:|
| <img src="Docs/Images/VerbCard.png" width="255" alt="The Spanish word quiero traced to querer"> | <img src="Docs/Images/Bilingual.png" width="255" alt="A Spanish sports brief with translations under each sentence"> | <img src="Docs/Images/Journal.png" width="255" alt="Journal timeline linked to a calendar"> |

## Try it on your Mac

1. [Download the project ZIP](https://github.com/mrliu1212/Quattro-iOS/archive/refs/heads/main.zip) and unzip it, or use the commands below.
2. Open **Quattro.xcodeproj** in Xcode 26 or newer. Select the **Quattro** scheme and an installed iPhone simulator running iOS 18 or later.
3. Press **⌘R**. The first build unpacks and checks the bundled databases. No API key, account in the app, package manager or data preparation is needed.
4. The interface starts in Chinese. To switch, tap **设置 → 界面语言 → English**. For a physical device, [configure signing once](Docs/Install.md).

```sh
git clone https://github.com/mrliu1212/Quattro-iOS.git
cd Quattro-iOS
open Quattro.xcodeproj
```

## Five things to try

| Start with | What to explore |
| --- | --- |
| `cita` | Compare a date and an appointment. Select a sense to filter examples, then tap a translation to reverse the lookup. |
| `fui` or `sono` | Inspect multiple possible verbs or persons. Scroll through tense tabs and see which letters diverge from the regular form. |
| `fork` | Accept **Tableware**, or add a custom folder. Revisit saved words by date, time or topic. |
| Daily phrase | Pick interests such as football and music. Open **Explore**, expand the translation and tap a word or select a phrase to look it up. |
| A question in your own language | Set the study language to Spanish and ask in Italian. On supported devices the tutor practises in Spanish and explains in Italian. |

<details>
<summary><b>More screens</b> · conjugation, bookmarks and practice</summary>

| Conjugation | Multiple folders | Guided practice |
|:---:|:---:|:---:|
| <img src="Docs/Images/Verb.png" width="245" alt="Conjugation table and a bilingual example"> | <img src="Docs/Images/NewFolder.png" width="245" alt="Suggested topics and a personal folder"> | <img src="Docs/Images/GuidedPractice.png" width="245" alt="A prepared offline Spanish dialogue with Italian help"> |

Simulator previews use sample bookmarks, a demo news item and a prepared offline practice turn. The app does not ship a user history.
</details>

## How it works

- **SwiftUI with UIKit text selection.** A word, a selected phrase or an example can lead to the same lookup and practice flow. The UI language, study language and translation order are independent.
- **Three read-only SQLite databases.** A sense-based dictionary and a Wiktionary supplement support lookup in four directions. The verb index maps 1,142,236 form–lemma pairs to 49,164 verb tables across Spanish, Italian and English. Ambiguous forms keep their alternatives.
- **Device storage.** Journal tags and preferences live in UserDefaults. Lookup timestamps and conversation turns live in a separate writable SQLite database. Folding a turn preserves its context.
- **Optional Apple frameworks.** System Translation needs installed language packs. Open-ended tutoring uses Foundation Models on compatible iOS 26+ devices with Apple Intelligence enabled. Simulator or model availability can limit these features. Dictionary coverage and example counts vary by word.

Fresh news requires a network connection. When enabled, the app requests public RSS feeds for the selected interest and filters by the local day. Disable news in settings for offline exercises. Quattro has no hosted AI backend, advertising SDK or app account. [Architecture, storage and testing](Docs/Development.md)

## Code and data

Original source code and documentation are available under the [MIT License](LICENSE). Dictionary datasets retain their separate licenses, including CC BY-SA 4.0 for the adapted Wiktionary databases. See [data provenance and rebuild steps](Data/README.md) and [full credits](Quattro/Credits.txt).
