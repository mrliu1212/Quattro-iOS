# Release notes

## 2.7.0 · Build 19

- Open directly in Chat. Review exchanges by day, topic or text. Keep short guided practice separate.
- Added seven template choices, saved instructions, independent explanation and detail controls, adaptive context, Groq streaming and reasoning levels.
- Combined language visibility and ordering. Added optional search focus and a single Google Web action.
- Added an offline IPA and morphology index, source labels, collapsible meanings and selectable examples.
- Documented archive privacy, model routing and the proposed personal learning Wiki in [ChatAgent](Docs/ChatAgent.md).

## 2.6.0 · Lingora

- Renamed the app while preserving its bundle ID and saved data.
- Added German lookup with a bundled starter glossary, device translation fallback and German chat practice.
- Added local prefix suggestions and separate controls for translation tabs, Google Web and Google Images.
- Added Free chat, Immersion, Bilingual tutor and Custom templates. The model picker and Settings share a persistent default.
- Added selection lookup for multiword source and translated terms.

## 2.5.1 · Build 17

- Chat now shows sentence lookup only during text selection. Tap a word to open its card, or hold to select a phrase. Save from the card. Full-sentence cards preserve punctuation and the explanation for single-sentence replies.
- Chat uses a smaller Search label and an inline playback button. Collapse and Expand stay on one line. The timestamp can move below the controls when space is tight.
- The bilingual reply template and stored conversations are unchanged.

## 2.5 · Build 16

- Auto, three Groq models, OpenRouter Free and Apple on-device AI. Pick a default in Settings or override just the next answer from any composer.
- Each thread retains recent context when switching models. Cloud sends now include recent local replies and folded messages. Existing 2.4 keys require confirmation. Direct questions about past messages use a separate prompt from translation requests.
- The model sheet shows daily usage, free-plan estimates, reported Groq request balances and rate-limit cooldowns. Credentials and usage records stay separate by provider.
- Upgrading directly from 2.3 also applies the 2.4 search history retention limit below.

## 2.4 · Build 15

- Chat sits next to Search. Pick a study language, ask in your own language, select part of a reply or save a whole sentence.
- Chat and Ask AI share an optional OpenRouter free-model switch with on-device fallback. Earlier local messages stay local.
- Search history keeps up to 100 distinct entries over 30 calendar days. Counts follow the 3, 7 or 30 day filter. Swipe to remove an entry without losing bookmarks or chats. Upgrading removes older visit timestamps.

## 2.3 · Build 14

- **Bilingual reading** — Show and hide translation now replace the layout in one transaction. Repeated toggles no longer cross-fade a full paragraph over its selectable sentence views.
- **Journal** — Long-press a category or tap Manage. A confirmation shows the affected bookmark count. Deleting a personal folder detaches its links. Removing a built-in topic suppresses suggestions until restored. Words, timestamps and other categories are preserved.
- **Inflected words** — The active verb sense now leads with its lemma. A short annotation keeps the typed form, matching tenses and applicable grammatical persons. Alternate lemmas remain accessible. Pronunciation follows the displayed headword. Bookmarks and lookup counts retain the original query.
- **Distribution** — Xcode expands the three bundled data archives locally and verifies their checksums. Personal signing overrides are separate from the shared project.

## 2.2

Added bilingual daily reading, phrase selection and cancellation, vocabulary and pattern notes, a scrolling calendar timeline, suggested categories and multi-folder bookmarks.

## Earlier milestones

The dictionary grew from four-way lookup into a local learning journal with verb tables, topic-based reading and contextual practice. Existing activity logs and saved senses are migrated on device. Old bookmarks without a date remain undated.
