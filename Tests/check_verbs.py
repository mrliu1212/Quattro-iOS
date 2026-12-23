"""Integrity checks for the packaged offline verb database. No network access."""
from pathlib import Path
import json
import re
import sqlite3
import sys

path = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1] / "Quattro" / "Verbs.sqlite"
db = sqlite3.connect(path.resolve().as_uri() + "?mode=ro", uri=True)
assert db.execute("PRAGMA quick_check").fetchone()[0] == "ok"

languages = {"es", "it", "en", "zh"}
total = rows = examples = 0
for lang, lemma, data, lessons in db.execute("SELECT lang,lemma,forms,lessons FROM verbs"):
    forms = json.loads(data)
    expected = {lemma}
    for tense, group in forms.items():
        assert len(group) == (1 if tense in ("gerund", "participle") else 6), (lang, lemma, tense)
        assert any(group)
        for word in group:
            assert word.count("[") == word.count("]") and "[]" not in word, (lang, lemma, tense, word)
            if not word:
                continue
            parts = word.replace("[", "").replace("]", "").split("/")
            assert 1 <= len(parts) <= 2
            expected.add(parts[0])
            if len(parts) == 2:
                expected.add(parts[0][:-1] + parts[1])
    rows += len(expected)
    total += 1
    for tense, sentence in json.loads(lessons).items():
        assert set(sentence) == languages and all(sentence.values()), (lang, lemma, tense)
        words = [x.replace("[", "").replace("]", "").split("/")[0]
                 for x in forms[tense.rstrip("1234")] if x]
        assert any(re.search(r"(?<!\w)" + re.escape(w) + r"(?!\w)", sentence[lang].lower().replace("’", "'"))
                   for w in words), (lang, lemma, tense, sentence[lang])
        examples += 1
assert rows == db.execute("SELECT count(*) FROM surface").fetchone()[0]
assert not db.execute("SELECT 1 FROM surface LEFT JOIN verbs USING(lang,lemma) WHERE forms IS NULL LIMIT 1").fetchone()
print(f"PASS {total:,} verb tables, {rows:,} reverse index entries, {examples:,} aligned examples")
