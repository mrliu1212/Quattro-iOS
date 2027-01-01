<p align="center"><img src="Docs/Images/LingoraIcon.png" width="82" alt="Lingora app icon"></p>
<h1 align="center">Lingora</h1>
<p align="center"><strong>An offline dictionary and language practice app for iPhone</strong><br>
Español · Italiano · English · 简体中文 · Deutsch (starter)</p>
<p align="center"><a href="Docs/Install.md">Install on iPhone</a> · <a href="Docs/Guide.zh-Hans.md">中文使用指南</a> · <a href="Docs/Development.md">Develop</a> · <a href="CHANGELOG.md">2.10.0 · Build 27</a></p>

## From *quiero* to *querer*

Look up **quiero** and Lingora finds **querer**. Open the conjugation table and it takes you to the first-person singular of the present tense. Read *Quiero aprender italiano.* in context, switch the translation, or ask why the stem changes.

<p align="center">
  <a href="Docs/Images/VerbCard.png"><img src="Docs/Images/VerbCard.png" width="31%" alt="The original form quiero and English translation I want"></a>
  <a href="Docs/Images/Conjugation.png"><img src="Docs/Images/Conjugation.png" width="31%" alt="The present tense of querer with yo quiero highlighted"></a>
  <a href="Docs/Images/Chat.png"><img src="Docs/Images/Chat.png" width="31%" alt="Language tutor with a Spanish study setting and suggested questions"></a>
</p>

## Learn from what you read

Open a short Spanish news brief, select a phrase to look it up, then save it to your Journal. Follow **Source** to read the publisher’s original article when a link is available. Revisit saved words by date, language or topic. A word can belong to several folders.

<p align="center">
  <a href="Docs/Images/News.png"><img src="Docs/Images/News.png" width="31%" alt="Daily Phrase with a link to the original story"></a>
  <a href="Docs/Images/Article.png"><img src="Docs/Images/Article.png" width="31%" alt="A Spanish sports brief with the publisher link and original excerpt"></a>
  <a href="Docs/Images/Topics.png"><img src="Docs/Images/Topics.png" width="31%" alt="Journal topic counts filtered by Spanish"></a>
</p>

*Captured in the iPhone simulator with sample data. Chat replies, usage and news in these previews are demonstrations. Select any screenshot to view it full size.*

## Run it locally

Use Xcode 26 or newer on a Mac. The deployment target is iOS 18. The project and scheme still use the original name **Quattro**.

```sh
git clone https://github.com/mrliu1212/Quattro-iOS.git
cd Quattro-iOS
open Quattro.xcodeproj
```

Choose **Quattro** and an iPhone simulator, then press **⌘R**. The build unpacks and checks the bundled data. No API key or separate server is needed for dictionary lookup. To switch the interface to English, open **设置 → 界面语言 → English**. For a real device, follow the [signing and update instructions](Docs/Install.md).

## Inside the app

- **Offline lookup.** Five read-only SQLite databases provide meanings, supplementary entries, grammatical labels, conjugations and word frequencies. The verb index links 1,142,236 form–lemma pairs to 49,164 tables across Spanish, Italian and English. Try *fui* to see why a form can point to both *ir* and *ser*.
- **Translation ranking.** Subtitle frequency helps rank alternatives within a sense. It cannot tell which meaning you intended. Spanish defaults to Spain, with a Latin American preference available. Bilingual dictionary examples are checked for the searched form and the selected translation. This can exclude valid paraphrases.
- **Practice in context.** General chat, word cards and daily reading have separate histories. Each window can override the default model, reasoning effort where supported, context budget and output limit. Quote a passage, switch models or search previous replies by keyword, date or topic.
- **Device storage.** Journal tags and preferences live in UserDefaults. Lookup activity and chat turns live in a writable SQLite database. Folding a turn keeps it eligible for context. Deleting it removes it from future history selection.

## Connectivity and privacy

| Feature | What leaves the device |
| --- | --- |
| Bundled lookup, verb tables and Journal | These work offline. For fully local lookup, choose on-device card completion and keep image previews off. System translation requires downloaded language packs. |
| On-device chat | Apple Foundation Models runs locally on supported iOS 26+ devices with Apple Intelligence ready. Availability varies by device and language. |
| Optional cloud chat | The selected provider receives your question, relevant study material and a budgeted selection of prior turns or summaries, potentially including folded and previous-provider replies. Organizing old chats sends excerpts after confirmation. |
| Dictionary cards in Auto | With cloud access enabled, an eligible uncached lookup can automatically send the term, source and target languages, region and up to 18 offline senses in one request. Chat history and bookmarks are excluded. Results are cached. |
| News and search | Fresh stories use public feeds and may load publisher images. Google Images is off by default. Enabling previews sends the search term to Google when the card loads. Google Web opens on tap. |

Add your own [Groq](https://console.groq.com/keys) or [OpenRouter](https://openrouter.ai/settings/keys) key in Settings. Keys stay in the device Keychain. OpenRouter forwards requests to a model provider. Usage indicators are estimates and paid accounts may incur charges.

Auto chat prefers Groq GPT-OSS 120B when enabled and uses 20B for Instant. Auto card completion uses Groq GPT-OSS 20B. If only OpenRouter is enabled, Auto uses its free route. Without a cloud provider, or when cloud generation fails, the app can try local processing where available.

## Contribute

Start with the [development guide](Docs/Development.md) and [chat architecture](Docs/ChatAgent.md). Run `bash Scripts/check.sh` for the data and logic checks. See the [工程交接](Docs/Handoff.md) and [维护指南](Docs/Maintenance.zh-Hans.md) for implementation notes and open design questions.

Original code and documentation are [MIT licensed](LICENSE). The dictionary and frequency data retain their own licenses, including CC BY-SA 4.0. See [sources and rebuild steps](Data/README.md) and [attribution](Quattro/Credits.txt).
