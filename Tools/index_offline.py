"""Write the supplementary Wiktionary database. Usage: python3 Tools/index_offline.py CACHE."""
from pathlib import Path
import collections, hashlib, json, sqlite3, sys

def build(folder, target):
    temp=folder/'Atlas.build.sqlite'
    if temp.exists(): temp.unlink()
    db=sqlite3.connect(temp)
    db.executescript('''
    PRAGMA journal_mode=OFF;
    PRAGMA synchronous=OFF;
    PRAGMA cache_size=-122880;
    CREATE TABLE sense(id INTEGER PRIMARY KEY, ref TEXT NOT NULL, gloss TEXT NOT NULL,
        zh TEXT NOT NULL, en TEXT NOT NULL, it TEXT NOT NULL, es TEXT NOT NULL, score INT NOT NULL);
    CREATE TABLE item(word TEXT, lang TEXT, senseID INTEGER, PRIMARY KEY(word,lang,senseID)) WITHOUT ROWID;
    CREATE TABLE study(ref TEXT, lang TEXT, data TEXT NOT NULL, PRIMARY KEY(ref,lang)) WITHOUT ROWID;
    ''')
    stats=collections.Counter()
    known=set()
    for lang in ('en','it','es','zh'):
        for line in (folder/(lang+'.atlas')).open():
            word,pos,gloss,terms,extra=json.loads(line)
            if pos=='v' and lang!='en' and terms.get('en',[''])[0].startswith('to '):
                terms['en']=[terms['en'][0][3:]]
            unique=json.dumps([lang,word,pos,gloss,terms],ensure_ascii=False,sort_keys=True)
            ref='k'+lang+hashlib.blake2b(unique.encode(),digest_size=9).hexdigest()+pos
            if ref in known:continue
            known.add(ref)
            score=len(terms)*10 + (1 if extra else 0)
            fields=[' · '.join(terms.get(code,[])) for code in ('zh','en','it','es')]
            row=db.execute('INSERT INTO sense VALUES (NULL,?,?,?,?,?,?,?)',(ref,gloss,*fields,score)).lastrowid
            # A compact gloss for ES/IT/ZH is not a reverse lookup key in English.
            links={(term.lower(),code,row) for code,values in terms.items() if lang=='en' or code==lang for term in values}
            db.executemany('INSERT INTO item VALUES (?,?,?)',sorted(links))
            if extra:
                db.execute('INSERT INTO study VALUES (?,?,?)',(ref,lang,json.dumps(extra,ensure_ascii=False,separators=(',',':'))))
                for key in ['quotes','examples','related','opposite']:
                    stats[key]+=len(extra.get(key,[])) if key!='opposite' else int(key in extra)
            stats[len(terms)]+=1
    db.commit()
    assert db.execute('PRAGMA integrity_check').fetchone()[0]=='ok'
    print(stats)
    print('senses',len(known))
    print('unique keys by language',db.execute('SELECT lang,count(distinct word) FROM item GROUP BY lang').fetchall())
    db.close()
    import shutil
    shutil.copyfile(temp,target)
if __name__=='__main__':
    build(Path(sys.argv[1]),Path(__file__).parent.parent/'Quattro'/'Atlas.sqlite')
