# Release notes

## 2.10.0 · Build 27

- Remember the last Study Language selection, including Auto, across chat windows and launches.
- Show pulsing placeholders for missing meanings and their filters through cloud and on-device lookup.
- Reduce the Thinking glyph by another 10% without changing its hit area.

## 2.10.0 · Build 26

- Reduce the Thinking icon by 10% while keeping its tap area and layout unchanged.

## 2.10.0 · Build 25

- Complete a dictionary card across enabled targets with one structured cloud request. Auto prefers Groq GPT-OSS 20B. Existing explicit model preferences, including device-only, stay in effect.
- Reuse in-flight lookups and cached results. Keep offline definitions visible while missing fields pulse. Use local resources when cloud service fails.
- Filter Journal topics, folders, calendar and search by the saved source language. Manage shared categories in All languages.

## 2.9.0 · Build 24

- Keep Source in the Daily header and open the publisher directly when available. Check other opted-in interests for same-day coverage before falling back to offline practice.
- Bundle five offline FrequencyWords indexes. Use Spain by default, with a Latin America option. Review eligible ambiguous senses in the existing AI request.
- Remove back-translated source candidates. Validate literal search forms and equivalents in dictionary chat as well as examples.

## 2.8.2 · Build 23

- Show the publisher and linked headline on the Daily card. Keep today’s news accessible after rotating to offline practice, with an explicit return or retry action.
- Show the original RSS excerpt alongside translated news on demand. The full article opens on the publisher’s site.

## 2.8.1 · Build 22

- Search chat questions and replies across all days. Simplify Markdown for display and size outgoing bubbles to their text.
- Drag either end of a selection and triple-tap a block to select it. Actions follow the selection.
- Distinguish the question, explanation, primary and study languages in templates. Existing {help} placeholders still work.
- Check examples for the original expression and displayed equivalent. Prioritize reviewed everyday senses and selected Spanish equivalents used in Spain. Compact translation tabs show up to 12 characters.
- Pull down for search without starting a refresh.

## 2.8.0 · Build 21

- Left-align chat controls and space the Topics header. Show the original article headline and shareable publisher URL in Daily Phrase.

- Auto study language uses the question, current material and follow-up context. Templates resolve the target and explanation languages separately.
- Shared defaults and per-window model controls across Chat, dictionary and Daily Phrase. Added expandable token usage, budget-based history badges, quotes and untemplated Free Chat.
- Added a three-column topic grid and compact controls for saving templates. Tap Search again to focus the keyboard.
- Select text before looking it up. Read or quote selections from the inline toolbar. Daily vocabulary and patterns support selection.
- Compare the offline inventory before adding missing meanings. Optional cloud review requires a separate dictionary setting.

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
