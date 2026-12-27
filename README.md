<p align="center">
  <img src="Docs/Images/LingoraIcon.png" width="82" alt="Lingora app icon">
</p>
<h1 align="center">Lingora</h1>
<p align="center"><b>A pocket dictionary and AI practice app for iPhone.</b><br>
Español · Italiano · English · 简体中文 · Deutsch (starter)</p>
<p align="center">
  <a href="Docs/Guide.zh-Hans.md">中文使用指南</a> ·
  <a href="Docs/Install.md">Run on an iPhone</a> ·
  <a href="Docs/Development.md">Developer guide</a> ·
  <a href="CHANGELOG.md">What’s new</a>
</p>

Search for **quiero**. Lingora finds **querer**, identifies the first-person singular present, and opens the conjugation table on the matching row. Switch the explanation to Italian, read the Spanish examples, then save the word to revisit later. This whole sequence works offline with the bundled data.

| Look up a word | See it in context | Review your journal |
|:---:|:---:|:---:|
| <img src="Docs/Images/VerbCard.png" width="255" alt="The Spanish word quiero traced to querer"> | <img src="Docs/Images/Bilingual.png" width="255" alt="A Spanish sports brief with translations under each sentence"> | <img src="Docs/Images/Journal.png" width="255" alt="Journal timeline linked to a calendar"> |

[Development handoff / 开发交接](Docs/Handoff.md) · [Version history](CHANGELOG.md)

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

## Things to try

| Start with | What to explore |
| --- | --- |
| `cita` | Compare a date and an appointment. Select a sense to filter examples, then tap a translation to reverse the lookup. |
| `fui` or `sono` | Inspect multiple possible verbs or persons. Scroll through tense tabs and see which letters diverge from the regular form. |
| `fork` | Accept **Tableware**, or add a custom folder. Revisit saved words by date, time or topic. |
| Daily phrase | Pick interests such as football and music. Open **Explore**, expand the translation and tap a word or select a phrase to look it up. |
| Chat | Select Spanish and ask “How do you say ‘What’s the weather like today?’” Tap a word or hold to select a phrase. Hold a word and choose **Look up sentence** for the full sentence. Save from the word card. |
| Search history | Open the clock in Search. Filter by 3, 7 or 30 days, find a term or swipe left to remove its visits. |

<details>
<summary><b>More screens</b> · conjugation, bookmarks and practice</summary>

| Conjugation | Multiple folders | Guided practice |
|:---:|:---:|:---:|
| <img src="Docs/Images/Verb.png" width="245" alt="Conjugation table and a bilingual example"> | <img src="Docs/Images/NewFolder.png" width="245" alt="Suggested topics and a personal folder"> | <img src="Docs/Images/GuidedPractice.png" width="245" alt="A prepared offline Spanish dialogue with Italian help"> |

| Check today’s usage | Collect an expression | Review recent searches |
|:---:|:---:|:---:|
| <img src="Docs/Images/DailyUsage.png" width="245" alt="Model menu with simulated daily tokens and remaining requests"> | <img src="Docs/Images/ChatAnswer.png" width="245" alt="Simulated Spanish weather reply and a Chinese explanation"> | <img src="Docs/Images/RecentSearch.png" width="245" alt="A sample history with dates and search counts"> |

Simulator previews use sample bookmarks, simulated replies and usage, a demo news item and a prepared offline practice turn. The app does not ship a user history.
</details>

## How it works

- **SwiftUI with UIKit text selection.** A word, a selected phrase or an example can lead to the same lookup and practice flow. The UI language, study language and translation order are independent.
- **Four read-only SQLite databases.** A sense-based dictionary and a Wiktionary supplement support lookup in four directions. The verb index maps 1,142,236 form–lemma pairs to 49,164 verb tables across Spanish, Italian and English. Ambiguous forms keep their alternatives. The label index adds English IPA and Italian and Spanish gender and number where available.
- **Device storage.** Journal tags and preferences live in UserDefaults. Lookup timestamps and conversation turns live in a separate writable SQLite database. Folding a turn preserves its context.
- **Optional Apple frameworks.** System Translation needs installed language packs. Open-ended tutoring uses Foundation Models on compatible iOS 26+ devices with Apple Intelligence enabled. Simulator or model availability can limit these features. Dictionary coverage and example counts vary by word.

### Chat in 2.7

Chat opens first. Use the calendar to revisit an exchange by date or topic. Choose a teaching template, edit a copy and tune response length independently of reasoning effort. Word and reading practice have separate histories. All three chats share defaults with per-window overrides. Free Chat sends no teaching template. Expand Token Usage on a reply for details. [Agent design and Wiki roadmap](Docs/ChatAgent.md) · [中文使用说明](Docs/Guide.zh-Hans.md). Screenshots from earlier versions may differ.

| Main Chat · simulator | Archive · empty calendar |
|:---:|:---:|
| <img src="Docs/Images/ChatHome27.png" width="230" alt="Chat home with separate model and reasoning controls"> | <img src="Docs/Images/ChatCalendar27.png" width="230" alt="Chat history calendar and topic switch"> |

### Optional online chat

**Auto** uses Groq GPT-OSS 120B when enabled (20B for Instant), then OpenRouter Free when only that service is enabled, and otherwise Apple’s on-device model. Choose defaults in **Settings → Chat & Ask AI → Default model**. The model button above the keyboard applies to that window only. Dictionary enrichment defaults to on-device. Switching that separate setting to Auto or a cloud model shares the term and offline meanings with an enabled provider. Choose a chat template there as well. You can also pick Groq Qwen 3.8 27B (preview) or GPT-OSS 20B. If the chosen service fails or runs out of quota, Lingora tries the on-device model.

For cloud access, open the provider in Settings and save your own [Groq Free key](https://console.groq.com/keys) or [OpenRouter key](https://openrouter.ai/settings/keys). Paid Groq accounts may incur charges. Lingora cannot check the billing plan. The two credentials stay separate in this device’s Keychain. Existing 2.4 keys require confirmation of the new sharing behavior.

Swipe left on an exchange to fold or delete it. Confirmed deletion removes that exchange and its summary from future requests. It cannot retract earlier requests or remove quotes in other messages.

**Shared history** stays within each conversation. Cloud sends include the current question, study material and a bounded selection of exchanges and summaries, including on-device, other-provider and folded turns. Organizing older chats with a cloud model sends excerpts after confirmation. OpenRouter forwards the request to its selected provider. Local answers, automatic dictionary enrichment and the Journal do not initiate cloud AI requests.

The meter counts reported token usage on this device. Remaining amounts are estimates against [Groq free-plan limits](https://console.groq.com/docs/rate-limits) or [OpenRouter’s free request cap](https://openrouter.ai/pricing). Provider reset times and use elsewhere may differ. Apple’s local model has no cloud token balance.

Google Images is off by default. Enabling it sends the lookup term to Google when a word card loads. WebKit displays up to five available thumbnails. Swipe again at the end or tap the heading to open the full results. The separate Google Web button only opens a page on tap.

Fresh news requires a network connection. When enabled, the app requests public RSS feeds for the selected interest, filters by the local day and can load a story image from the publisher or its image CDN. Tap Source to open the original article. Disable news in settings for offline exercises. Lingora has no hosted AI backend, advertising SDK or app account. [Architecture, storage and testing](Docs/Development.md)

## Code and data

Original source code and documentation are available under the [MIT License](LICENSE). Dictionary datasets retain their separate licenses, including CC BY-SA 4.0 for the adapted Wiktionary databases. See [data provenance and rebuild steps](Data/README.md) and [full credits](Quattro/Credits.txt).
