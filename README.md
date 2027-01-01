<p align="center"><img src="Docs/Images/LingoraIcon.png" width="82" alt="Lingora app icon"></p>
<h1 align="center">Lingora</h1>
<p align="center"><strong>Learn languages with AI. Tap any word to explore it.</strong><br>
Español · Italiano · English · 简体中文 · Deutsch (starter)</p>
<p align="center"><strong><a href="https://github.com/mrliu1212/Lingora-iOS/archive/refs/heads/main.zip">Download Lingora for Xcode (.zip, ~112 MB)</a></strong> · <a href="Docs/Install.md">iPhone setup</a> · <a href="Docs/Guide.zh-Hans.md">中文安装与使用</a></p>

## Quick start

**You need a Mac with [Xcode 26 or newer](https://apps.apple.com/app/xcode/id497799835).** This download is the full source project. You can’t install the ZIP directly on an iPhone.

1. **Install Xcode** on your Mac. Open it once and install iOS support if prompted.
2. **[Download the ZIP](https://github.com/mrliu1212/Lingora-iOS/archive/refs/heads/main.zip)** and unzip it in Finder. Open **`Quattro.xcodeproj`** inside `Lingora-iOS-main`. Keep the whole folder together.
3. **Choose where to run Lingora** in the Xcode toolbar with the **Quattro** scheme.

   - **Try it on your Mac** — Select an iPhone simulator and press **⌘R**. No signing setup needed.
   - **Install on your iPhone** — Use iOS 18 or later. [Connect your phone and set up signing](Docs/Install.md), select your iPhone and press **⌘R**. Free Personal Team signing lasts seven days.

The dictionary comes with the app. No Terminal, Git, Python, server or API key is required for basic lookup. For English, choose **设置 → 界面语言 → English**. Try searching for *quiero* to see *querer*.

## Why I built Lingora

When I’m learning a language, I rarely open a dictionary first anymore. I usually ask AI how to say something. I can describe who I’m talking to, what I mean and how formal I want to sound.

What I miss about a dictionary is how easy it is to follow my curiosity. If a verb catches my eye, I want to tap it, check its conjugations and see it in a few more sentences. In a typical chat, each of those small questions takes another prompt. And a week later, I’m scrolling through old conversations trying to find one word.

I built **Lingora** to put a multilingual dictionary inside an AI chat on iPhone. You can look up a word or phrase directly in a reply, compare it across languages and ask a follow-up from the word card. Recent searches are recorded automatically. Save the expressions you want to keep in your **Journal**, organized by language, date and topic.

You can practise offline with Apple’s on-device model on supported iPhones, or bring your own API key to use cloud models with free-tier options. The core dictionary and verb tables work offline on every supported device.

## From a question to a word worth keeping

1. **Ask naturally.** “How do I say ‘I want to learn Italian’ in Spanish?” A possible answer is *Quiero aprender italiano.*
2. **Select anything in the reply.** Tap *quiero*, or select a longer phrase, then choose **Search**. The word card shows meanings and available bilingual examples. Open the conjugation table to see *querer → yo quiero* in the present tense.
3. **Go deeper when you want to.** Ask “Why does the e change to ie here?” from the card. The word and its study material are already in context. Your original chat stays separate.
4. **Save what matters.** Bookmark the word, review the suggested topics or add your own folder. Find it again by language, date or topic in **Journal**. You can also search past chats by the words in a question or answer.

<p align="center">
  <a href="Docs/Images/Chat.png"><img src="Docs/Images/Chat.png" width="31%" alt="Language tutor with a Spanish study setting and suggested questions"></a>
  <a href="Docs/Images/VerbCard.png"><img src="Docs/Images/VerbCard.png" width="31%" alt="The original form quiero and English translation I want"></a>
  <a href="Docs/Images/Conjugation.png"><img src="Docs/Images/Conjugation.png" width="31%" alt="The present tense of querer with yo quiero highlighted"></a>
</p>

## Compare languages in one lookup

What does *quiero* mean here? Switch tabs to compare **我想要**, **voglio** and **I want**. Each tab pairs Spanish examples with translations in the selected language. Choose which languages to show and set their order in Settings. German has a smaller starter vocabulary.

<p align="center">
  <a href="Docs/Images/Chinese.png"><img src="Docs/Images/Chinese.png" width="31%" alt="Spanish quiero with a Chinese translation and bilingual examples"></a>
  <a href="Docs/Images/Italian.png"><img src="Docs/Images/Italian.png" width="31%" alt="The same Spanish entry with Italian voglio selected"></a>
  <a href="Docs/Images/English.png"><img src="Docs/Images/English.png" width="31%" alt="English I want selected on the same word card"></a>
</p>

## Choose where AI runs

**On your iPhone.** Choose **On-device AI** in the chat model picker to generate replies locally. Set the context budget and output limit for this chat, or keep the defaults. This requires a compatible iPhone with Apple Intelligence ready. The bundled dictionary and verb tables work offline even without a model.

**In the cloud.** Add your own API key to use open-weight models such as GPT-OSS via Groq, or choose OpenRouter’s free route. Switch models in the same conversation and the next reply can use relevant earlier turns. Dictionary card completion has its own setting. See [connectivity and privacy](#connectivity-and-privacy).

<p align="center">
  <a href="Docs/Images/LocalChat.png"><img src="Docs/Images/LocalChat.png" width="31%" alt="Chat with the on-device model selected"></a>
  <a href="Docs/Images/Options.png"><img src="Docs/Images/Options.png" width="31%" alt="On-device AI selected with separate context and output budgets for local and cloud models"></a>
  <a href="Docs/Images/Groq.png"><img src="Docs/Images/Groq.png" width="31%" alt="Groq models and OpenRouter in the model picker with sample usage"></a>
</p>

## Find the word again

Pick a day on the calendar to see what you saved and how often you looked it up. Switch to **Topics** to browse all five food words in this sample Journal. Filter by Spanish to narrow the list to *pan* and *agua*. A word can belong to several topics, including folders you create.

<p align="center">
  <a href="Docs/Images/Calendar.png"><img src="Docs/Images/Calendar.png" width="31%" alt="Journal calendar with saved words and lookup counts"></a>
  <a href="Docs/Images/Folders.png"><img src="Docs/Images/Folders.png" width="31%" alt="Journal topic folders across all languages"></a>
  <a href="Docs/Images/Topics.png"><img src="Docs/Images/Topics.png" width="31%" alt="Journal topic counts filtered by Spanish"></a>
</p>

## Turn today’s news into a short lesson

Choose interests such as sports or music. Lingora looks for a story published today and uses the publisher’s headline and available summary to build a short reading. Reveal a translation sentence by sentence or tap **Source** to read the original.

In this basketball story, *último cuarto* means “final quarter.” The sample dialogue puts *tres partidos seguidos* to work in *Hemos ganado tres partidos seguidos* (“We’ve won three games in a row”). On supported devices, local AI can pick out expressions from the text, explain their use and suggest a short practice exchange. Lingora also uses built-in lessons and matched bilingual examples when available.

<p align="center">
  <a href="Docs/Images/Brief.png"><img src="Docs/Images/Brief.png" width="31%" alt="Spanish basketball brief with sentence-by-sentence English translation and source link"></a>
  <a href="Docs/Images/Vocabulary.png"><img src="Docs/Images/Vocabulary.png" width="31%" alt="Key vocabulary from the basketball story with English meanings"></a>
  <a href="Docs/Images/Pattern.png"><img src="Docs/Images/Pattern.png" width="31%" alt="Spanish usage tip and bilingual sample conversation about three wins in a row"></a>
</p>

*Tap a screenshot to enlarge it. These iPhone simulator previews use sample data. Model and quota screens illustrate configuration with simulated data. Journal controls vary slightly by version.*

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

[Version history](CHANGELOG.md) · [Clone and build](Docs/Development.md)

Start with the [development guide](Docs/Development.md) and [chat architecture](Docs/ChatAgent.md). Run `bash Scripts/check.sh` for the data and logic checks. See the [工程交接](Docs/Handoff.md) and [维护指南](Docs/Maintenance.zh-Hans.md) for implementation notes and open design questions.

Original code and documentation are [MIT licensed](LICENSE). The dictionary and frequency data retain their own licenses, including CC BY-SA 4.0. See [sources and rebuild steps](Data/README.md) and [attribution](Quattro/Credits.txt).
