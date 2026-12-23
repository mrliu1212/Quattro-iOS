"""Trim the three public Kaikki dictionaries to compact local verb inputs."""
from pathlib import Path
import gzip, hashlib, json, shutil, sys, urllib.request, unicodedata

hashes = {
    'Spanish': 'b25cd18584e510c516e4c9afac42a87e5acfd6bc1a13ea96a94057899521a427',
    'Italian': 'edfb787898b80c6ed20db5601741c8d42ad6f59c1c618e396ab34c702a448b63',
    'English': '4d03b6cba283744756c57ff661c2c6cbfe34fcf8ff513a966576cf7d97e91a99'
}

def extract(lang, raw, target):
    count=0
    with gzip.open(raw) as stream, target.open('w') as dest:
        for line in stream:
            if b'"pos": "verb"' not in line[:100] or b'"forms":' not in line: continue
            if lang!='English' and b'"conjugation"' not in line: continue
            entry=json.loads(unicodedata.normalize("NFC", line.decode()))
            lemma=entry['word']
            if not lemma.isalpha() or not lemma.islower() or len(lemma)>38: continue
            terms={}
            labels=[]
            examples=[]
            for sense in entry['senses']:
                tags=set(sense.get('tags',[]))
                if tags.intersection({'obsolete','archaic','misspelling','form-of','nonstandard','alternative'}): continue
                gloss=sense.get('glosses',[''])[0]
                if not gloss or 'obsolete form of' in gloss: continue
                labels.append(gloss)
                for tr in sense.get('translations',[]):
                    code=tr.get('lang_code',tr.get('code',''))
                    code='zh' if code in ('cmn','zh') else code
                    word=tr.get('word','')
                    if code in ('es','it','zh') and word and word.isalpha() and not set(tr.get('tags',[])).intersection({'archaic','obsolete','traditional'}):
                        terms.setdefault(code,word)
                if lang!='English':
                    for ex in sense.get('examples',[]):
                        a,b=ex.get('text',''),ex.get('translation','')
                        if ex.get('type')=='example' and 6<len(a)<110 and 4<len(b)<130 and '\n' not in a+b:
                            examples.append([a,b])
            if not labels: continue
            rows=[]
            for f in entry['forms']:
                word=f.get('form','')
                tags=f.get('tags',[])
                if lang!='English' and f.get('source')!='conjugation': continue
                if set(tags).intersection({'combined-form','archaic','obsolete','vos-form','poetic','rare','nonstandard','alternative','class','table-tags','inflection-template','dated','regional','pronunciation','reflexive-variant','formal','negative','imperfect-se','misspelling'}):continue
                if lang=='Italian' and f.get('links'):
                    links=f['links']
                    if len(links)==1 and links[0][0]==word: word=links[0][1].split('#')[0]
                    else:
                        for surface,link in links: word=word.replace(surface,link.split('#')[0],1)
                if not word or word=='-' or len(word)>55:continue
                rows.append([word,tags])
            if not rows:continue
            print(json.dumps([lemma,rows,labels[0][:180],terms,examples[:12]],ensure_ascii=False,separators=(',',':')),file=dest)
            count+=1
    print(lang,count,flush=True)

if __name__=='__main__':
    cache=Path(sys.argv[1])
    cache.mkdir(parents=True,exist_ok=True)
    for lang,digest in hashes.items():
        raw=cache/f'{lang}.jsonl.gz'
        if not raw.exists():
            req=urllib.request.Request(f'https://kaikki.org/dictionary/{lang}/kaikki.org-dictionary-{lang}.jsonl',headers={'Accept-Encoding':'gzip'})
            with urllib.request.urlopen(req) as source, raw.open('wb') as out: shutil.copyfileobj(source,out)
        check=hashlib.sha256()
        with raw.open('rb') as src:
            for chunk in iter(lambda: src.read(1048576), b''): check.update(chunk)
        if check.hexdigest()!=digest: raise ValueError(f'The {lang} source has changed. Check its format and update the pinned checksum before rebuilding.')
        extract(lang,raw,cache/f'{lang}.verbs')
