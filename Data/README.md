# Offline data

Four compressed databases live here. A fifth database, `Quattro/Frequency.db`, ships uncompressed in the app target. All five use ordinary Git files. Atlas is split into three consecutive segments. The build joins them in order before decompression. The app can be built from a clone or GitHub’s source ZIP. There is no separate download service or Git LFS step. [The build script](../Scripts/restore-data.sh) unpacks the four compressed databases into the app bundle, then checks the uncompressed bytes against [SHA256SUMS](SHA256SUMS).

| File | Role | Attribution |
| --- | --- | --- |
| `Lexicon.sqlite.gz` | Core senses, translations, examples and topic labels | Princeton WordNet, Open Multilingual WordNet, selected language modules and original additions |
| `Atlas.sqlite.gz.a` through `.c` | Additional multilingual lookup keys and meanings | English Wiktionary contributors, extracted via Wiktextract and Kaikki |
| `Labels.sqlite.gz` | English IPA and Italian/Spanish gender and inflected forms | English Wiktionary contributors via Kaikki, CC BY-SA 4.0, same attribution as Atlas |
| `Verbs.sqlite.gz` | Verb tables, reverse lookup, marked changes and multilingual examples | English Wiktionary contributors via Kaikki, WordNet equivalents and original examples |
| `../Quattro/Frequency.db` | Subtitle word counts for ranking alternatives within a sense | FrequencyWords, OpenSubtitles 2018 via OPUS, CC BY-SA 4.0 |

## Distribution

The MIT license for the original app code and documentation does not replace third-party database terms. Keep [Credits.txt](../Quattro/Credits.txt) with redistributed data. It includes notices, contributor history links, source details and modifications.

- The adapted **Atlas** and **Verbs** databases are provided separately under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). Quattro filters, normalizes and indexes selected data. Atlas groups senses and converts selected Chinese strings. Verbs adds generated forms, change markers and a reverse index. See [Wiktionary terms](https://en.wiktionary.org/wiki/Wiktionary:Copyrights) and [Kaikki data](https://kaikki.org/dictionary/rawdata.html).
- **Lexicon** combines data from [Princeton WordNet](https://wordnet.princeton.edu/license-and-commercial-use) and [Open Multilingual WordNet](https://omwn.org/omw1.html). The source modules carry different terms, including WordNet and Chinese Open Wordnet notices, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) and [ODC Attribution](https://opendatacommons.org/licenses/by/1-0/). Refer to the detailed notices for each component.
- Live RSS items belong to their publishers. The repository includes scripted demo material for tests, not a downloaded news archive. No user's activity database is part of this directory.

## Inspect without rebuilding

From the repository root, run the commands below. The destination is disposable and must be separate from any database being edited.

```sh
sh Scripts/restore-data.sh .build/inspect
sqlite3 -readonly .build/inspect/Verbs.sqlite 'SELECT lang, count(*) FROM verbs GROUP BY lang'
sqlite3 -readonly .build/inspect/Verbs.sqlite "SELECT lang, lemma FROM surface WHERE word='fui'"
python3 -B Tests/check_verbs.py .build/inspect/Verbs.sqlite
```

The count of reverse index records includes multiple interpretations of a spelling. It is not a count of unique words. Coverage differs across terms and languages.

## Optional rebuild from upstream

For data maintainers only. Use macOS with Python 3 and system ICU. Start on a dedicated branch with enough space for full upstream dumps. These commands write local SQLite files in `Quattro/` and can update `Credits.txt`. Run them in a separate checkout if you have local data edits. Ordinary app builds use the packed copies in `Data/`.

```sh
mkdir -p .build/upstream
python3 -B Tools/build_dictionary.py .build/upstream
python3 -B Tools/extract_verbs.py .build/upstream
python3 -B Tools/build_verbs.py .build/upstream
python3 -B Tests/check_verbs.py
python3 -B Tools/build_offline.py .build/upstream
python3 -B Tools/index_offline.py .build/upstream
```

The upstream files can change. If a pinned hash fails, review the new source, license and schema before updating the hash. Preserve curated sense identifiers and the order of `Tools/common.txt`. Append new entries instead of renumbering existing ones. Table and example generation lives in `Tools/build_verbs.py`, `Tools/verb_examples.py` and `Tools/verb_practice.py`.

After inspecting the local databases, repackage them and run the offline suite.

```sh
bash Scripts/pack-data.sh
bash Scripts/check.sh
git diff --stat -- Data Quattro/Credits.txt
```

The script checks database integrity and stages compressed files in a temporary directory before replacing the packaged copies. Review the data diff and notices before committing.

Rebuild Labels with `python3 Tools/build_labels.py /path/to/exports` using English.jsonl.gz, Spanish.jsonl.gz and Italian.jsonl.gz from the Kaikki exports. Use a scratch directory. The script replaces Labels.sqlite there, then updates the compressed file and checksum.

## Frequency index

[FrequencyWords by Hermit Dave](https://github.com/hermitdave/FrequencyWords/tree/master/content/2018) uses [OpenSubtitles 2018 via OPUS](https://opus.nlpl.eu/OpenSubtitles-v2018.php). Lingora normalizes and indexes five 50k lists (zh_cn, en, it, es, de) under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). The Spanish counts cover multiple regions. Region preferences are separate editorial rules.

From the repository root, run `python3 Tools/build_frequency.py` to download the five inputs and verify their checksums before indexing. To use local inputs, pass a directory containing en.txt, es.txt, de.txt, it.txt and zh_cn.txt.
