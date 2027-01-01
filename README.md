<p align="center"><img src="Docs/Images/LingoraIcon.png" width="82" alt="Lingora app icon"></p>
<h1 align="center">Lingora</h1>
<p align="center"><strong>Turn AI conversations into a personal language journal on iPhone</strong><br>
Español · Italiano · English · 简体中文 · Deutsch (starter)</p>
<p align="center"><a href="https://github.com/mrliu1212/Quattro-iOS/archive/refs/heads/main.zip">Download source (ZIP)</a> · <a href="Docs/Install.md">Install on iPhone</a> · <a href="Docs/Guide.zh-Hans.md">中文使用指南</a> · <a href="Docs/Development.md">Develop</a> · <a href="CHANGELOG.md">2.10.0 · Build 27</a></p>

## What happens after AI answers?

I often ask AI how to say something because I can describe the situation in my own words. Then I spot a verb I want to understand. I want to see a few examples without writing three more prompts, and I want to find that verb again next week.

I built Lingora around that moment. **Chat is the starting point.** The dictionary opens from the conversation, and the Journal keeps the words you choose to revisit.

## Try one conversation

1. **Ask naturally.** “How do I say ‘I want to learn Italian’ in Spanish?” A possible answer is *Quiero aprender italiano.*
2. **Select anything in the reply.** Tap *quiero*, or select a longer phrase, then choose **Search**. The word card shows meanings and available bilingual examples. Open the conjugation table to see *querer → yo quiero* in the present tense.
3. **Go deeper when you want to.** Ask “Why does the e change to ie here?” from the card. The word and its study material are already in context. Your original chat stays separate.
4. **Save what matters.** Bookmark the word, review the suggested topics or add your own folder. Find it again by language, date or topic in **Journal**. You can also search past chats by the words in a question or answer.

<p align="center">
  <a href="Docs/Images/Chat.png"><img src="Docs/Images/Chat.png" width="31%" alt="Language tutor with a Spanish study setting and suggested questions"></a>
  <a href="Docs/Images/VerbCard.png"><img src="Docs/Images/VerbCard.png" width="31%" alt="The original form quiero and English translation I want"></a>
  <a href="Docs/Images/Conjugation.png"><img src="Docs/Images/Conjugation.png" width="31%" alt="The present tense of querer with yo quiero highlighted"></a>
</p>

## Learn across languages

One lookup lets you compare Spanish *quiero*, English *I want*, Italian *voglio* and Chinese *我想要*. Choose the languages you want and put their tabs in your preferred order. You can ask in Chinese, practise Spanish and check an Italian equivalent without retyping the query. German has a smaller starter vocabulary.

## Choose where AI runs

The bundled dictionary works offline, even without an AI model. On compatible iPhones with Apple Intelligence ready, you can also ask questions locally. Add your own API key in Settings to use open-weight models such as GPT-OSS via Groq, or choose OpenRouter’s free route. You can switch models within a conversation and keep the relevant context. See [connectivity and privacy](#connectivity-and-privacy) for what gets sent, including automatic card completion.

## Learn from what you read

Open a short Spanish news brief, select a phrase to look it up, then save it to your Journal. Follow **Source** to read the publisher’s original article when a link is available. Revisit saved words by date, language or topic. A word can belong to several folders.

<p align="center">
  <a href="Docs/Images/News.png"><img src="Docs/Images/News.png" width="31%" alt="Daily Phrase with a link to the original story"></a>
  <a href="Docs/Images/Article.png"><img src="Docs/Images/Article.png" width="31%" alt="A Spanish sports brief with the publisher link and original excerpt"></a>
  <a href="Docs/Images/Topics.png"><img src="Docs/Images/Topics.png" width="31%" alt="Journal topic counts filtered by Spanish"></a>
</p>

*Captured in the iPhone simulator with sample data. Chat replies, usage and news in these previews are demonstrations. Select any screenshot to view it full size.*

## Run it locally

Start with the [source ZIP](https://github.com/mrliu1212/Quattro-iOS/archive/refs/heads/main.zip) or clone below. The ZIP contains an Xcode project, so you need a Mac with Xcode 26 or newer to install it. The deployment target is iOS 18. The project and scheme still use the original name **Quattro**.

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
