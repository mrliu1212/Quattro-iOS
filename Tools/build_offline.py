"""Rebuild Atlas.sqlite from the four English Wiktionary extracts on macOS."""
import ctypes as C
import gzip, hashlib, json, re, sqlite3, sys, unicodedata, urllib.request, shutil
from functools import lru_cache
from pathlib import Path
from extract_verbs import hashes

hashes['Chinese'] = '9663c01322014cea417fbe4812cc073ca2d6a6998946edb244bf4f26853819c9'
codes = dict(English='en', Italian='it', Spanish='es', Chinese='zh')
parts = dict(noun='n', verb='v', adj='a', adv='r', phrase='p', prep='p',
             intj='p', conj='p', pron='p', proverb='p', num='p', particle='p', article='p', det='p')
skip = {'obsolete','archaic','misspelling','form-of','nonstandard','alternative',
        'romanization','dated','rare','historical','dialectal','abbreviation','initialism'}
han = re.compile('[\u3400-\u9fff]')
latin = re.compile("[a-zÀ-öø-ÿA-Z' -]+")
icu = C.CDLL('/usr/lib/libicucore.A.dylib')
icu.utrans_openU.restype = C.c_void_p
error = C.c_int()
converter = C.c_void_p(icu.utrans_openU('Traditional-Simplified'.encode('utf-16le'),22,0,None,0,None,C.byref(error)))
assert converter.value and error.value <= 0

@lru_cache(maxsize=40000)
def simplify(value):
    raw = value.encode('utf-16le')
    buf = C.create_string_buffer(raw,len(raw)*2+8)
    size = C.c_int(len(raw)//2)
    limit = C.c_int(size.value)
    status = C.c_int()
    icu.utrans_transUChars(converter,buf,C.byref(size),len(buf)//2,0,C.byref(limit),C.byref(status))
    assert status.value<=0
    return buf.raw[:size.value*2].decode('utf-16le')

def valid(word, code):
    return 0 < len(word) <= 55 and word.strip()==word and word.count(' ')<8 and (
        (han.search(word) and all(c.isalpha() for c in word)) if code=='zh' else
        (latin.fullmatch(word) and word[0].isalpha() and word[-1].isalpha()))

def jsonstr(value):
    return json.dumps(value,ensure_ascii=False,separators=(',',':'))

def collect(translations):
    # Keep translations with the exact same gloss together. Never join homographs.
    sets={}
    for t in translations:
        code=t.get('lang_code',t.get('code',''))
        if code=='cmn': code='zh'
        if code not in ('es','it','zh'):continue
        word=t.get('word','')
        tags=set(t.get('tags',[]))
        if tags & skip or not valid(word,code): continue
        if code=='zh':
            if tags & {'Hokkien','Cantonese','Hakka','Classical-Chinese','Wu','Min-Nan','Dungan','Gan','Xiang'}:continue
            word=simplify(word)
        label=t.get('sense','').strip()
        values=sets.setdefault(label,{}).setdefault(code,[])
        if word not in values and len(values)<4:values.append(word)
    return sets

def study(s, word, code):
    data={}
    for k,out in [('synonyms','related'),('antonyms','opposite')]:
        values=[]
        for t in s.get(k,[]):
            w=t.get('word','')
            if not valid(w,code) or set(t.get('tags',[])) & skip: continue
            if code=='zh':w=simplify(w)
            if w!=word and w not in values:values.append(w)
        if values:data[out]=values[:5] if out=='related' else values[0]
    for ex in s.get('examples',[]):
        a,b=ex.get('text',''),ex.get('translation','')
        if ex.get('type')!='example' or not (4<=len(a)<=165) or '\n' in a or 'http' in a:continue
        if code=='zh':a=simplify(a)
        if word.lower() not in a.lower() or a in data.get('quotes',[]): continue
        if code!='zh' and (han.search(a) or not re.search(r'(?<!\w)'+re.escape(word)+r'(?!\w)',a,re.I)):continue
        data.setdefault('quotes',[]).append(a)
        if code!='en' and 3<=len(b)<=195 and not han.search(b) and '\n' not in b:
            data.setdefault('examples',[]).append({'scene':'','lines':{code:a,'en':b}})
        if len(data['quotes'])>=5:break
    return data

def glossOf(s):
    if set(s.get('tags',[])) & skip or s.get('form_of') or s.get('alt_of'):return ''
    g=(s.get('glosses') or [''])[-1].split(' (Classifier:')[0].strip()
    if not g or len(g)>230 or g.startswith(('variant of ', 'alternative form of ', 'short for ', 'plural of ', 'synonym of ', 'abbreviation of ', 'see ', 'see:')):return ''
    return g

def generate(a,code):
    part=parts.get(a.get('pos'))
    word=a.get('word','')
    if not part or not valid(word,code):return
    if code=='zh':word=simplify(word)
    senses=a.get('senses',[])
    if code=='en':
        for gloss,tr in collect(a.get('translations',[])).items():
            if not gloss and len(senses)!=1:continue
            if len(senses)==1 and not glossOf(senses[0]):continue
            g=gloss or glossOf(senses[0])
            if not g or len(g)>230: continue
            info=study(senses[0],word,code) if len(senses)==1 else {}
            yield word,part,g,dict(en=[word],**tr),info
        for s in senses:
            g=glossOf(s)
            if not g:continue
            for tr in collect(s.get('translations',[])).values():
                yield word,part,g,dict(en=[word],**tr),study(s,word,code)
    else:
        for i,s in enumerate(senses):
            g=glossOf(s)
            if not g or han.search(g):continue
            info=study(s,word,code)
            if i>=4 and not info:continue
            # This short English rendering is display-only, never indexed as a reverse synonym.
            if a['pos']=='article' and '; ' in g:
                eng=g.split('; ')[-1].strip()
            else:
                eng=re.split(r'[;,]| \(| — ',g)[0].strip().rstrip('.')
            terms={code:[word]}
            if valid(eng,'en') and not eng.startswith(('Used ', 'used ', 'a type of ', 'A type of ', 'the act of ')):
                terms['en']=[eng]
            yield word,part,g,terms,info

def extract(folder,lang):
    src=folder/(lang+'.jsonl.gz')
    if not src.exists():
        req=urllib.request.Request(f'https://kaikki.org/dictionary/{lang}/kaikki.org-dictionary-{lang}.jsonl',headers={'Accept-Encoding':'gzip'})
        with urllib.request.urlopen(req) as source,src.open('wb') as out:shutil.copyfileobj(source,out)
    h=hashlib.sha256()
    with src.open('rb') as f:
        for block in iter(lambda:f.read(2**20),b''): h.update(block)
    if h.hexdigest()!=hashes[lang]:raise ValueError('Verify the new version and checksum for '+lang)
    code=codes[lang]
    count=0
    with gzip.open(src) as f,(folder/(code+'.atlas')).open('w') as dest:
        for raw in f:
            if code=='en' and b'"translations":' not in raw:continue
            if code!='en' and b'"form_of":' in raw and b'"examples":' not in raw and raw.count(b'"glosses":')==1:continue
            entry=json.loads(unicodedata.normalize("NFC",raw.decode()))
            for record in generate(entry,code):
                print(jsonstr(record),file=dest)
                count+=1
    print(lang,count,flush=True)

if __name__=='__main__':
    assert simplify('預約')=='预约'
    folder=Path(sys.argv[1])
    folder.mkdir(parents=True,exist_ok=True)
    for lang in sys.argv[2:] or codes:extract(folder,lang)
