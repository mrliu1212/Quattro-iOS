"""Make a separate, read-only CC BY-SA 4.0 form index. Run extract_verbs.py first."""
import json, re, sqlite3, sys
import verb_examples
from pathlib import Path
from collections import defaultdict, Counter

cache=Path(sys.argv[1])
out=Path(__file__).resolve().parents[1]/'Quattro'
book={}
meta={}
translations={}
quotes=defaultdict(list)
people=['first-person','second-person','third-person']
SKIP={'alternative','dialectal','informal-form','nonstandard','uncommon','archaic','obsolete','poetic','formal','negative','combined-form','vos-form','proclitic','regional','imperfect-se','reflexive-variant','rare','infinitive','pronunciation','dated','Traditional','traditional','with-vos','object-first-person','object-second-person','object-third-person'}

def english(base,rows):
    table={}
    for word,tags in rows:
        if not word.isalpha() or not word.islower() or SKIP.intersection(tags): continue
        t=set(tags)
        if {'singular','third-person','present'} <= t and 'subjunctive' not in t: table.setdefault('third',word)
        if t=={'past'}: table.setdefault('past',word)
        if t=={'past','participle'}: table.setdefault('part',word)
    if base=='be': table.update(third='is',past='was',part='been')
    if base in {'will','would','should','shall','must','may','might','could','can','ought'}: return {}
    if not {'third','past'}<=set(table):return {}
    present=[base,base,table['third'],base,base,base]
    past=[table['past']]*6
    if base=='be':
        present='am are is are are are'.split()
        past='was were was were were were'.split()
    forms=dict(present=present,past=past,future=['will '+base]*6,conditional=['would '+base]*6)
    if 'part'in table: forms['perfect']=[w+' '+table['part'] for w in 'have have has have have have'.split()]
    forms['command']=['',base,'','','','']
    if 'part' in table: forms['participle']=[table['part']]
    for word,tags in rows:
        if set(tags)=={'present','participle'} and word.isalpha() and word.islower():
            forms['gerund']=[word]
            break
    return forms

def romance(lang,base,rows):
    table=defaultdict(lambda:['']*6)
    part,aux,gerund=None,None,None
    for word,tags in rows:
        t=set(tags)
        if SKIP.intersection(t) or not word.replace("'","").replace(' ','').isalpha() or not word.islower():continue
        if 'gerund' in t and word.isalpha() and not gerund:gerund=word
        if 'auxiliary'in t and not aux and word in ('essere','avere'): aux=word
        if 'participle'in t and 'past'in t and not t.intersection({'plural','feminine'}) and not part: part=word
        if not t.intersection(people) or not t.intersection({'singular','plural'}): continue
        if ' 'in word and not base.endswith(('se','si')):continue
        pos=next(i for i,p in enumerate(people) if p in t) + 3*('plural' in t)
        if 'imperative' in t: key='command'
        elif 'conditional' in t: key='conditional'
        elif 'subjunctive' in t:
            if 'future' in t:continue
            key='subPast' if 'imperfect' in t else 'subPresent'
        elif 'indicative' not in t: continue
        elif 'future' in t: key='future'
        elif 'imperfect' in t:key='imperfect'
        elif 'preterite' in t or 'historic' in t:key='past'
        elif 'present' in t:key='present'
        else:continue
        if not table[key][pos]:table[key][pos]=word
    if lang=='it' and 'command' in table and 'subPresent' in table:
        for i in (2,5): table['command'][i]=table['subPresent'][i]
    if part and part.isalpha() and not base.endswith(('se','si')):
        if lang=='es':
            table['perfect']=[a+' '+part for a in 'he has ha hemos habéis han'.split()]
        elif aux=='avere':
            table['perfect']=[a+' '+part for a in 'ho hai ha abbiamo avete hanno'.split()]
        elif aux=='essere' and part.endswith('o'):
            table['perfect']=[a+' '+part[:-1]+e for a,e in zip('sono sei è siamo siete sono'.split(),'o/a o/a o/a i/e i/e i/e'.split())]
    result={k:v for k,v in table.items() if (k=='command' and v[1]) or all(v)}
    if part and part.isalpha():result['participle']=[part]
    if gerund:result['gerund']=[gerund]
    return result

for lang, name in [('es','Spanish'),('it','Italian'),('en','English')]:
    for row in (cache/(name+'.verbs')).open():
        base,rows,gloss,terms,examples=json.loads(row)
        key=lang,base
        forms=english(base,rows) if lang=='en' else romance(lang,base,rows)
        if 'present' not in forms or len(set(forms)-{'participle','gerund'})<3:continue
        if key in book and len(book[key])>=len(forms):continue
        book[key]=forms
        meta[key]=gloss
        quotes[key]=examples
        if lang=='en':translations[base]=terms

# Keep the canonical full forms when the source includes alternative spellings.
def row(lang,base,key,forms):
    if (lang,base) in book:book[lang,base][key]=forms.split()
row('it','essere','present','sono sei è siamo siete sono')
row('it','avere','present','ho hai ha abbiamo avete hanno')
row('it','piacere','present','piaccio piaci piace piacciamo piacete piacciono')
row('it','mangiare','future','mangerò mangerai mangerà mangeremo mangerete mangeranno')
row('it','bere','past','bevvi bevesti bevve bevemmo beveste bevvero')
row('es','querer','present','quiero quieres quiere queremos queréis quieren')
row('es','ir','present','voy vas va vamos vais van')
row('es','querer','past','quise quisiste quiso quisimos quisisteis quisieron')

book.pop(('en','gan'),None)
for pair in [('it','potere'),('it','dovere'),('it','volere'),('es','poder'),('es','haber'),('es','deber'),('es','gustar'),('it','piacere')]:
    if pair in book:book[pair].pop('command',None)
scenes,concepts=verb_examples.build(book)
print('Parallel scenes',len(scenes), sum(len(x) for x in scenes.values()))
# Compare surface forms with the corresponding regular pattern. Brackets annotate
# only the changed span. The reverse index always stores unmarked spellings.
es={
'present':['o as a amos áis an','o es e emos éis en','o es e imos ís en'],
'past':['é aste ó amos asteis aron','í iste ió imos isteis ieron','í iste ió imos isteis ieron'],
'imperfect':['aba abas aba ábamos abais aban','ía ías ía íamos íais ían','ía ías ía íamos íais ían'],
'subPresent':['e es e emos éis en','a as a amos áis an','a as a amos áis an'],
'subPast':['ara aras ara áramos arais aran','iera ieras iera iéramos ierais ieran','iera ieras iera iéramos ierais ieran'],
'command':['- a e emos ad en','- e a amos ed an','- e a amos id an']}
it={
'present':['o i a iamo ate ano','o i e iamo ete ono','o i e iamo ite ono'],
'past':['ai asti ò ammo aste arono','ei esti é emmo este erono','ii isti ì immo iste irono'],
'imperfect':['avo avi ava avamo avate avano','evo evi eva evamo evate evano','ivo ivi iva ivamo ivate ivano'],
'subPresent':['i i i iamo iate ino','a a a iamo iate ano','a a a iamo iate ano'],
'subPast':['assi assi asse assimo aste assero','essi essi esse essimo este essero','issi issi isse issimo iste issero'],
'command':['- a i iamo ate ino','- i a iamo ete ano','- i a iamo ite ano']}

def regular(lang,base,key,num,word):
    if not word:return ''
    if lang=='en':
        if key in ('future','conditional','command','gerund'): return word
        if key=='present':
            if num!=2:return base
            if re.search('[^aeiou]y$',base):return base[:-1]+'ies'
            return base+('es' if re.search('(ss|sh|ch|x|z|o|s)$',base) else 's')
        stem=base
        if re.search('[^aeiou]y$',base):stem=base[:-1]+'i'
        if base.endswith('c'):stem+='k'
        tail=stem+('d' if stem.endswith('e') else 'ed')
        if word.split()[-1]==stem+stem[-1]+'ed':return word
        return (word.split()[0]+' ' if key=='perfect' else '')+tail
    size=2 if lang=='es' else 3
    endings=('ar','er','ir') if lang=='es' else ('are','ere','ire')
    if not base.endswith(endings) or (key!='perfect' and ' ' in word):return word
    group=endings.index(base[-size:])
    root=base[:-size]
    if key=='gerund':
        return root+(('ando','iendo','iendo') if lang=='es' else ('ando','endo','endo'))[group]
    if key in ('perfect','participle'):
        if lang=='es':tail=('ado','ido','ido')[group]
        else:tail=('ato','uto','ito')[group]
        if key=='participle':return root+tail
        if lang=='it' and num>=3 and word.startswith(('siamo ','siete ','sono ')): tail=tail[:-1]+'i'
        return word.split()[0]+' '+root+tail
    if key in ('future','conditional'):
        if lang=='es':
            return base+('é ás á emos éis án' if key=='future' else 'ía ías ía íamos íais ían').split()[num]
        ending=('ò ai à emo ete anno' if key=='future' else 'ei esti ebbe emmo este ebbero').split()[num]
        if base.endswith(('ciare','giare')):root=root[:-1]
        return root+('ir' if group==2 else 'er')+ending
    suffix=(es if lang=='es' else it)[key][group].split()[num]
    if lang=='it' and root.endswith('i') and suffix.startswith('i'):root=root[:-1]
    return root+suffix

def mark(lang,base,key,num,word):
    original=word.split('/')[0]
    expected=regular(lang,base,key,num,original)
    if lang=='it' and base.endswith('ire') and 'isc' in original and original.startswith(base[:-3]+'isc') and key in ('present','subPresent','command'):
        return word.replace('isc','[isc]',1)
    if lang=='it' and base.endswith('durre') and key in ('present','subPresent','subPast','command','past','perfect'):
        return re.sub(r'(duc|duss|dott)',r'[\1]',word,count=1)
    if expected==original or not original:return word
    i=0
    while i<min(len(expected),len(original)) and original[i]==expected[i]:i+=1
    j=0
    while j<min(len(expected),len(original))-i and original[-1-j]==expected[-1-j]:j+=1
    end=len(original)-j
    if i==end:i=max(0,i-1);end=min(end+1,len(original))
    if lang=='es' and base=='jugar' and original.startswith('jue'):i=1;end=max(end,3)
    if lang=='es' and original[i:i+2] in ('ie','ue') and expected[i:i+1] in ('e','o','u'):end=max(end,i+2)
    if lang=='es' and base in ('ser','ir') and key in ('present','past','command','subPresent','subPast'):i=0;end=len(original)
    if lang=='en' and base=='be' and key in ('present','past'):i=0;end=len(original)
    if lang=='it' and base=='essere' and key not in ('perfect','gerund'):i=0;end=len(original)
    if lang=='it' and base.endswith('ire') and original[i:i+3]=='isc':end=i+3
    return word[:i]+'['+word[i:end]+']'+word[end:]

db=sqlite3.connect(':memory:')
db.executescript('''
CREATE TABLE verbs(lang TEXT, lemma TEXT, forms TEXT, gloss TEXT, equivalents TEXT, examples TEXT, lessons TEXT, PRIMARY KEY(lang,lemma)) WITHOUT ROWID;
CREATE TABLE surface(word TEXT, lang TEXT, lemma TEXT, PRIMARY KEY(word,lang,lemma)) WITHOUT ROWID;
''')
lex=sqlite3.connect('file:'+str(out/'Lexicon.sqlite')+'?mode=ro',uri=True)
terms={}
for item in lex.execute("SELECT en,es,it,zh FROM sense WHERE ref LIKE '%-v' ORDER BY score DESC"):
    pair={lang:word.split(' · ')[0] for lang,word in zip(['en','es','it','zh'],item) if word}
    for lang,head in pair.items():
        if lang!='zh' and (lang,head) in book:terms.setdefault((lang,head),pair)
def packed(obj): return json.dumps(obj,ensure_ascii=False,separators=(',',':'))
for (lang,lemma), forms in sorted(book.items()):
    payload={k:[mark(lang,lemma,k,n,w) for n,w in enumerate(v)] for k,v in forms.items()}
    equivalent=dict(terms.get((lang,lemma),{}))
    if lang!='en':
        match=re.match(r'(?:[Tt]o )([a-z]+)\b',meta[lang,lemma])
        if match and match[1] in translations:equivalent.setdefault('en',match[1])
    else:equivalent['en']=lemma
    if 'en' in equivalent:
        for code,value in translations.get(equivalent['en'],{}).items():
            if code=='zh' and not re.fullmatch('[一-鿿]+',value):continue
            if code in ('it','es') and (code,value) not in book:continue
            if code!=lang: equivalent.setdefault(code,value)
    for code,value in concepts.get((lang,lemma),{}).items():
        if code!=lang: equivalent.setdefault(code,value)
    if (lang,lemma) in [('en','do'),('it','fare'),('es','hacer')]:
        equivalent.update({'en':'do','it':'fare','es':'hacer','zh':'做'})
    if (lang,lemma) in [('en','be'),('es','ser'),('it','essere')]:
        equivalent.update({'en':'be','it':'essere','es':'ser','zh':'是'})
    db.execute('INSERT INTO verbs VALUES(?,?,?,?,?,?,?)',(lang,lemma,packed(payload),meta[lang,lemma],packed(equivalent),packed(quotes[lang,lemma]),packed(scenes.get((lang,lemma),{}))))
    words={w.split('/')[0] for group in forms.values() for w in group if w}
    words.update(w.split('/')[0][:-1]+w.split('/')[1] for group in forms.values() for w in group if '/' in w)
    words.add(lemma)
    db.executemany('INSERT INTO surface VALUES(?,?,?)',((w,lang,lemma) for w in sorted(words)))
db.commit()
db.backup(sqlite3.connect(out/'Verbs.sqlite'))
print('Lemmas',Counter(k[0] for k in book))
for lang in ('es','it','en'):print(lang,db.execute('SELECT COUNT(*) FROM surface WHERE lang=?',(lang,)).fetchone()[0])
