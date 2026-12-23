"""Rebuild the bundled read-only lexicon from NLTK corpus archives."""
import collections
import hashlib
import re
import json
from pathlib import Path
import sqlite3
import sys
import urllib.request
import zipfile
from topics import Tagger

root = Path(__file__).resolve().parents[1] / 'Quattro'
cache = Path(sys.argv[1])
cache.mkdir(parents=True, exist_ok=True)
base = 'https://raw.githubusercontent.com/nltk/nltk_data/gh-pages/packages/corpora/'

def corpus(name, digest):
    path = cache / name
    if not path.exists():
        urllib.request.urlretrieve(base + name, path)
    if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
        raise ValueError(f'Unexpected checksum for {name}')
    return zipfile.ZipFile(path)

omw = corpus('omw-1.4.zip', '3b941e664852f3297b6040236626065796a2aaf7d7f9eec8779a3beaa1096c2d')
wn = corpus('wordnet.zip', 'cbda5ea6eef7f36a97a43d4a75f85e07fccbb4f23657d27b4ccbc93e2646ab59')
licenses = ['Open Multilingual WordNet 1.4 + Princeton WordNet 3.0\n'
            'https://omwn.org/omw1.html\n' + base + 'omw-1.4.zip\n' + base + 'wordnet.zip\n'
            'Quattro combines, filters, normalizes and indexes selected lemmas and synsets. '
            'CC BY 3.0 https://creativecommons.org/licenses/by/3.0/\n'
            'Contains information from ItalWordNet, made available under the ODC Attribution License '
            'https://opendatacommons.org/licenses/by/1-0/']
for archive, folder in [(wn, 'wordnet')] + [(omw, 'omw-1.4/' + f) for f in ('ita','iwn','cow','mcr')]:
    licenses.extend([folder, archive.read(folder+'/citation.bib').decode(), archive.read(folder+'/LICENSE').decode()])
licenses.insert(0, (Path(__file__).parent/'verb_credits.txt').read_text())
licenses.insert(0, (Path(__file__).parent/'atlas_credits.txt').read_text())
(root/'Credits.txt').write_text('\n\n'.join(licenses))
italian = {}
examples = collections.defaultdict(list)
groups = collections.defaultdict(lambda: collections.defaultdict(list))
for folder, iso, lang in [('cow','cmn','zh'),('mcr','spa','es'),('ita','ita','it'),('iwn','ita','it')]:
    for row in omw.read(f'omw-1.4/{folder}/wn-data-{iso}.tab').decode().splitlines():
        cols = row.split('\t')
        if len(cols) == 4 and cols[1].endswith(':def') and lang == 'it':
            italian.setdefault(cols[0], cols[3].strip())
        if len(cols) == 4 and cols[1].endswith(':exe'):
            examples[cols[0], lang].append(cols[3].strip())
        if len(cols) != 3 or not cols[1].endswith('lemma'): continue
        key, _, word = cols
        word = word.replace('_',' ').replace('+','' if lang == 'zh' else ' ').strip()
        if word and word not in groups[key][lang]:
            groups[key][lang].append(word)
scores = collections.Counter()
for row in wn.read('wordnet/index.sense').decode().splitlines():
    lemma, offset, number, count = row.split()
    key = offset+'-'+' nvara'[int(lemma.split('%')[-1][0])]
    scores[key] += int(count)
gloss = {}
lemmas = {}
links = {}
tagger = Tagger()
for part in ['noun','verb','adj','adv']:
    for row in wn.read('wordnet/data.'+part).decode().splitlines():
        if not row[0].isdigit(): continue
        info, definition = row.split('|',1)
        fields = info.split()
        key = fields[0]+'-'+fields[2].replace('s','a')
        end = 4+2*int(fields[3], 16)
        lemmas[key] = [w.split('(')[0].replace('_', ' ') for w in fields[4:end:2]]
        tagger.record(key, fields, end, lemmas[key])
        if key not in groups: continue
        groups[key]['en'] = lemmas[key]
        gloss[key] = definition.strip().split('; "')[0]
        examples[key,'en'].extend(re.findall(r'"([^"]+)"', definition))
        # WordNet ! points to a specific pair of lemmas, numbered from one.
        for n in range(int(fields[end])):
            j = end + 1 + n*4
            pointer, dest, pos, pair = fields[j:j+4]
            if pointer == '!' and int(pair[:2],16) == 1 and int(pair[2:],16):
                links[key] = (dest+'-'+pos, int(pair[2:],16)-1)
db = sqlite3.connect(':memory:')
db.executescript("""
CREATE TABLE sense(id INTEGER PRIMARY KEY, ref TEXT, score INTEGER, gloss TEXT,
                   zh TEXT, en TEXT, it TEXT, es TEXT);
CREATE TABLE topics(ref TEXT PRIMARY KEY, labels TEXT) WITHOUT ROWID;
CREATE TABLE item(word TEXT, lang TEXT, senseID INTEGER);
CREATE TABLE study(ref TEXT, lang TEXT, data TEXT, PRIMARY KEY(ref,lang)) WITHOUT ROWID;
""")
tools = Path(__file__).parent
languages = ['zh','en','it','es']
definitions = {}
for row in (tools/'definitions.txt').read_text().splitlines():
    head, *texts = row.split('|')
    definitions[head] = dict(zip(languages, texts, strict=True))
related = {}
for row in (tools/'related.txt').read_text().splitlines():
    head, *texts = row.split('|')
    related[head] = dict(zip(languages, texts, strict=True))
lessons = {}
opposites = {}
for row in (tools/'antonyms.txt').read_text().splitlines():
    if row and not row.startswith('#'):
        word, *translations = row.split('|')
        opposites[word] = dict(zip(languages,translations,strict=True))
for row in (tools/'usage.txt').read_text().splitlines():
    if not row or row.startswith('#'): continue
    if row.startswith('@'):
        word, label = row[1:].split('|')
        lessons[word] = {l:dict(label=label, note=note, examples=[])
                         for l,note in definitions[word].items()}
    elif row.startswith('>'):
        lang, tip = row[1:].split('|')
        lessons[word][lang]['tip'] = tip
    else:
        scene, *translations = row.split('|')
        lines = dict(zip(languages,translations,strict=True))
        for lang in languages:
            lessons[word][lang]['examples'].append(dict(scene=scene,lines=lines))
# Match common entries to dictionary senses only when three languages agree.
byEnglish = collections.defaultdict(list)
for key, words in groups.items():
    for head in words.get('en', []):
        byEnglish[head.lower(), key[-1]].append(key)

def aligned(terms, part):
    candidates = []
    for key in byEnglish[terms['en'][0].lower(),part]:
        count = sum(bool(set(words).intersection(groups[key].get(l,[]))) for l,words in terms.items())
        if count >= 3: candidates.append((count, scores[key], key))
    return max(candidates)[2] if candidates else None

def study(ref, terms, match):
    head = terms['en'][0]
    for lang, words in terms.items():
        data = {}
        if ref.startswith('q'):
            if match:
                if lang == 'it' and match in italian: data['note'] = italian[match]
                if lang == 'en': data['note'] = gloss[match]
            if head in related and related[head][lang]:
                data['related'] = related[head][lang].split('/')
            if head in lessons: data.update(lessons[head][lang])
            if head in opposites: data['opposite'] = opposites[head][lang]
        else:
            if lang == 'it' and ref in italian: data['note'] = italian[ref]
            if lang == 'en' and ref in links:
                dest, idx = links[ref]
                data['opposite'] = lemmas[dest][idx]
            # Only keep evidence for the actual headword, not other words in the synset.
            candidates = examples.get((ref,lang), [])
            if candidates:
                regex = re.compile(r'(?<!\w)'+re.escape(words[0])+r'(?!\w)', re.I)
                valid = [e for e in candidates if 3 <= len(e.split()) and len(e) <= 165 and regex.search(e)]
                if valid: data['quotes'] = list(dict.fromkeys(valid))[:5]
        if data:
            db.execute('INSERT INTO study VALUES (?,?,?)', (ref,lang,json.dumps(data,ensure_ascii=False)))
def add(ref, score, definition, terms):
    match = aligned(terms, ref[-1]) if ref.startswith('q') else None
    if match: definition = gloss[match]
    study(ref, terms, match)
    labels = tagger.labels(ref, match, terms["en"][0])
    db.execute("INSERT INTO topics VALUES (?,?)", (ref, ",".join(labels)))
    ident = db.execute('INSERT INTO sense VALUES (NULL,?,?,?,?,?,?,?)',
        (ref, score, definition, *(' · '.join(terms.get(l,[])) for l in ['zh','en','it','es']))).lastrowid
    db.executemany('INSERT INTO item VALUES (?,?,?)',
        [(t.lower(),lang,ident) for lang, words in terms.items() for t in words])
for index, row in enumerate((Path(__file__).parent/'common.txt').read_text().splitlines()):
    if not row or row.startswith('#'): continue
    part, zh, en, it, es = row.split('|')
    add('q'+str(index)+'-'+part, 100000-index, '', {l:t.split('/') for l,t in zip(['zh','en','it','es'],[zh,en,it,es])})
# Reservation synonyms remain searchable through the complete curated entry.
# Avoid a second partial "reserve" card for the same Chinese terms.
for key, terms in groups.items():
    if 'en' in terms and len(terms) >= 2:
        add(key, scores[key]*10 + len(terms), gloss[key], terms)
db.execute("""DELETE FROM item WHERE lang='zh' AND word IN ('预约','预订','预定')
              AND senseID IN (SELECT id FROM sense WHERE ref='02498320-v')""")
db.execute('CREATE INDEX hits ON item(word,lang,senseID)')
print('senses, complete:',db.execute("SELECT COUNT(*), SUM(zh!='' AND it!='' AND es!='') FROM sense").fetchone())
print('forms:',db.execute('SELECT lang, count(distinct word) FROM item GROUP BY lang').fetchall())
db.commit()
db.backup(sqlite3.connect(root/'Lexicon.sqlite'))
