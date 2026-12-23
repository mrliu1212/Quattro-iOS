"""Additional aligned, offline examples for the conjugation sheet."""
from pathlib import Path
import re

CODES = ('es','it','en','zh')


def add(scenes, book, ref, tense, lines):
    if ref not in book or tense not in book[ref] or not all(lines.get(k) for k in CODES):
        return
    page = scenes[ref]
    original = lines[ref[0]]
    if any(page.get(tense + suffix, {}).get(ref[0]) == original for suffix in ('','1','2','3','4')):
        return
    for suffix in ('','1','2','3','4'):
        if tense + suffix not in page:
            page[tense + suffix] = lines
            return


def subjects(descriptor):
    return {'leo':('Leo ', 'Leo ', 'Leo ', '利奥', 2),
            'we':('Nosotros ', 'Noi ', 'We ', '我们', 3),
            'they':('Ellos ', 'Loro ', 'They ', '他们', 5),
            'you':('Tú ', 'Tu ', 'You ', '你', 1)}[descriptor]


def alternate(book, phrase, zh, tense, person, source):
    """Align the same scene using explicit subjects, including English auxiliaries."""
    *prefix, index = subjects(person)
    result = {}
    for i, lang in enumerate(CODES[:3]):
        base, tail = phrase[lang]
        paradigm = book[lang,base]
        if lang == 'en':
            tail = tail.replace(' my ', [' my ',' your ',' his ',' our ',' your ',' their '][index])
        if lang == 'en' and tense in ['imperfect','subPresent','subPast']:
            word = {'imperfect':'used to ', 'subPresent':'might ', 'subPast':'might '}[tense] + base
        else:
            k = 'past' if source == 'it' and tense == 'perfect' and lang != 'it' else tense
            if k not in paradigm:
                return {}
            word = paradigm[k][index].split('/')[0]
        if not word:
            return {}
        subject = prefix[i]
        lower = subject if person == 'leo' else subject.lower()
        starts = {
            'subPresent': ('Es posible que ', 'È possibile che ', ''),
            'subPast': ('No pensaba que ', 'Non pensavo che ', 'I didn’t think '),
            'imperfect': ('Antes ', 'Prima ', ''),
            'past': ('Aquel día ', 'Quel giorno ', 'That day '),
            'future': ('Mañana ', 'Domani ', 'Tomorrow '),
            'conditional': ('En tu lugar, ', 'Al posto tuo, ', 'In your place, ')
        }
        begin = starts.get(tense, ('','',''))[i]
        if tense == 'conditional' and person == 'you':
            begin = ''
        head = begin + lower if begin else subject
        if tense == 'subPast' and lang == 'en':
            word = 'would ' + base
        if person == 'you' and source=='en' and tense in ('past','perfect','future','conditional'):
            intro = ('Recuerdo que ', 'Ricordo che ', 'I remember that ') if tense in ('past','perfect') else ('Creo que ', 'Credo che ', 'I think ')
            if lang=='it' and tense in ('conditional','future'):
                intro=('Creo que ', 'Secondo me ', 'I think ')
            text = intro[i] + lower + word + ' ' + tail + '.'
        elif person == 'you' and tense in ('present','past','future','conditional','imperfect','perfect'):
            if lang == 'es':
                text = '¿' + word[0].upper() + word[1:] + ' ' + tail + '?'
            elif lang == 'it':
                text = word[0].upper() + word[1:] + ' ' + tail + '?'
            elif tense in ('present','past','imperfect') or (source == 'it' and tense == 'perfect'):
                if base == 'be' and tense != 'imperfect':
                    text = word.capitalize() + ' you ' + tail + '?'
                else:
                    aux = {'present':'Do you ', 'imperfect':'Did you use to '}.get(tense,'Did you ')
                    text = aux + base + ' ' + tail + '?'
            else:
                aux, rest = word.split(' ',1)
                text = aux.capitalize() + ' you ' + rest + ' ' + tail + '?'
        else:
            text = head + word + ' ' + tail + '.'
        result[lang] = text
    head = prefix[3]
    pred = {'past':'那天' + head, 'imperfect':'以前' + head + '经常', 'future':'明天' + head + '会',
            'conditional':('换作是' if person != 'you' else '') + head + ('，就会' if person != 'you' else '会'),
            'subPresent':head + '可能会', 'subPast':'我没想到' + head + '会',
            'perfect':head + '已经'}.get(tense, head)
    if person=='you' and source=='en' and tense in ('past','perfect','future','conditional'):
        result['zh'] = ('我记得你' + zh + '。') if tense in ('past','perfect') else ('我猜你会' + zh + '。')
    elif person == 'you' and tense not in ('subPresent','subPast'):
        pred = {'past':'你', 'future':'你会', 'imperfect':'你以前常常'}.get(tense,pred)
        result['zh'] = pred + zh + ('了吗？' if tense in ('past','perfect') else '吗？')
    else:
        result['zh'] = pred + zh + ('了。' if tense in ('past','perfect') else '。')
    return result


def enrich(scenes, book):
    for line in (Path(__file__).parent/'decir_examples.txt').read_text().splitlines():
        if not line or line.startswith('#'):
            continue
        tense,*texts = line.split('|')
        add(scenes, book, ('es','decir'), tense, dict(zip(CODES,texts)))

    # Re-use aligned complements only where person and auxiliary agreement is unambiguous.
    special = {'ser','be','essere','gustar','piacere','like','deber','dovere','owe'}
    situations = {}
    for line in (Path(__file__).parent/'verb_situations.txt').read_text().splitlines():
        if not line or line.startswith('#'):
            continue
        *texts,zh=line.split('|')
        phrase={lang:row.split(' ',1) for lang,row in zip(CODES,texts)}
        if not all((lang,p[0]) in book for lang,p in phrase.items()):continue
        for lang,(base,tail) in phrase.items():
            situations.setdefault((lang,base),[]).append((phrase,zh))
    used = set()
    for line in (Path(__file__).parent/'verb_scenes.txt').read_text().splitlines():
        if not line or line.startswith('#'):
            continue
        *texts,zh = line.split('|')
        phrase = {lang:row.split(' ',1) for lang,row in zip(CODES,texts)}
        if any((l,p[0]) not in book for l,p in phrase.items()):
            continue
        for source,(lemma,tail) in phrase.items():
            ref = source,lemma
            if ref in used or ref not in scenes or lemma in special or ref == ('es','decir'):
                continue
            used.add(ref)
            if phrase['es'][0] in ('gustar','ser','deber','creer','echar') or ' mi ' in texts[0] or ' my ' in texts[2]:
                continue
            for tense in ('present','past','imperfect','perfect','future','conditional','subPresent','subPast'):
                if tense not in book[ref]:
                    continue
                variants = situations.get(ref,[])
                for index,person in enumerate(('you','leo','we','they')):
                    scene,gloss = variants[index] if len(variants)==4 else (phrase,zh)
                    item = alternate(book, scene, gloss, tense, person, source)
                    add(scenes, book, ref, tense, item)

    # A full perfect clause illustrates the participle in context as well.
    for ref, pages in scenes.items():
        if 'participle' not in book[ref]:
            continue
        for n in ('','1','2','3','4'):
            if 'perfect'+n in pages:
                add(scenes,book,ref,'participle',pages['perfect'+n])
    # Keep only forms actually present in the displayed table. Missing slots can
    # be filled on the phone without guessing a compound or a translated verb.
    for ref, pages in scenes.items():
        for key in list(pages):
            if key[-1].isdigit():
                values = book[ref][key[:-1]]
                text = pages[key][ref[0]].lower().replace('’',"'")
                if not any(w and re.search(r'(?<!\w)'+re.escape(w.split('/')[0])+r'(?!\w)',text) for w in values):
                    del pages[key]
