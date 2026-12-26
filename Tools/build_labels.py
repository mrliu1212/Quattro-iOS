"""Extract attested IPA and inflections from the same Kaikki exports as Atlas."""
import gzip, json, sqlite3, sys, shutil, hashlib
from pathlib import Path

root = Path(__file__).resolve().parents[1]
folder = Path(sys.argv[1])
target = folder / 'Labels.sqlite'
target.unlink(missing_ok=True)
db = sqlite3.connect(target)
db.executescript('''PRAGMA synchronous=OFF;
CREATE TABLE label(lang TEXT, word TEXT, part TEXT, detail TEXT, PRIMARY KEY(lang,word,part,detail)) WITHOUT ROWID;''')
def insert(lang, word, part, detail):
    db.execute('INSERT OR IGNORE INTO label VALUES(?,?,?,?)',(lang, word.lower(),part,detail))

for lang,name in [('it','Italian'),('es','Spanish'),('en','English')]:
    with gzip.open(folder / (name+'.jsonl.gz')) as rows:
        for line in rows:
            if lang=='en' and b'"ipa"' not in line: continue
            obj=json.loads(line)
            word=obj.get('word','')
            if not word or len(word)>60 or obj.get('lang_code',lang)!=lang: continue
            pos=obj.get('pos','')
            if lang=='en':
                for sound in obj.get('sounds',[]):
                    ipa=sound.get('ipa','')
                    if not ipa.startswith('/') or not ipa.endswith('/') or len(ipa)>90: continue
                    tags=set(sound.get('tags',[]))
                    accent='US ' if tags & {'US','General-American'} else 'UK ' if tags & {'UK','Received-Pronunciation'} else ''
                    insert(lang,word,pos,accent+ipa)
                continue
            if pos not in ('noun','adj'): continue
            tags=set(t for s in obj.get('senses',[]) for t in s.get('tags',[]))
            if tags & {'form-of','obsolete','proper-noun','alternative'}: continue
            gender='m/f' if {'masculine','feminine'}<=tags else 'm' if 'masculine' in tags else 'f' if 'feminine' in tags else ''
            forms=[(' '.join(filter(None,[gender,'pl.' if 'plural-only' in tags else 'sg.' if 'singular-only' in tags else '',word])),word)]
            for f in obj.get('forms',[]):
                t=set(f.get('tags',[]))
                value=f.get('form','')
                if not value or value==word or len(value)>55 or not t or t-{'feminine','masculine','plural','singular'}: continue
                label=' '.join(filter(None,['f' if 'feminine' in t else 'm' if 'masculine' in t else '', 'pl.' if 'plural' in t else 'sg.',value]))
                if (label,value) not in forms: forms.append((label,value))
            if not gender and len(forms)==1: continue
            if any('pl.' in label for label,_ in forms[1:]) and 'singular-only' not in tags:
                forms[0]=(' '.join(filter(None,[gender or ('m' if pos=='adj' and any(x.startswith('f ') for x,_ in forms) else ''),'sg.',word])),word)
            detail=' · '.join(x for x,_ in forms[:6])
            for _,key in forms[:6]: insert(lang,key,pos,detail)
    db.commit()
    print(name,db.execute('SELECT count(*) FROM label WHERE lang=?',(lang,)).fetchone(),flush=True)
db.execute('VACUUM')
db.close()
with target.open('rb') as src, gzip.GzipFile(str(root/'Data/Labels.sqlite.gz'),'wb',mtime=0) as out:
    shutil.copyfileobj(src,out)
sums=root/'Data/SHA256SUMS'
lines=[l for l in sums.read_text().splitlines() if not l.endswith('Labels.sqlite')]
lines.append(hashlib.sha256(target.read_bytes()).hexdigest()+'  Labels.sqlite')
sums.write_text('\n'.join(lines)+'\n')
