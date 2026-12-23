"""Generate aligned examples for core verbs, using the same verified forms as the UI."""
from pathlib import Path
from collections import defaultdict

completed_actions = {
    '休息一下': '休息了一下', '学习': '学了', '写一封信': '写了一封信',
    '睡八个小时': '睡了八个小时', '吃一个苹果': '吃了一个苹果', '喝一杯水': '喝了一杯水',
    '给朋友打电话': '给朋友打了电话', '读一本小说': '读了一本小说', '学点新东西': '学了点新东西',
    '在书店工作': '在书店工作过', '第一个到': '第一个到了', '给垃圾分类': '把垃圾分了类',
    '说实话': '说了实话', '坐火车来': '坐火车来的', '买面包': '买了面包',
    '预订一张餐桌': '预订了一张餐桌', '在家': '在家', '打网球': '打了网球',
    '跟安娜说话': '跟安娜说了话', '开车': '开过车', '教西班牙语': '教过西班牙语',
    '去市场': '去了市场', '参加聚会': '参加了聚会', '去散步': '去散步了',
    '住在海边': '住在海边', '在公园里跑步': '在公园里跑过步', '坐火车': '坐了火车',
    '用手机': '用过手机', '沿着海滩散步': '沿着海滩散了步', '爱听音乐': '喜欢听音乐',
    '找钥匙': '找过钥匙', '画一只猫': '画了一只猫', '点一杯咖啡': '点了一杯咖啡',
    '完成工作': '完成了工作', '发一条消息': '发了一条消息', '收到一封信': '收到了一封信',
    '开门': '开了门', '唱一首歌': '唱了一首歌', '听音乐': '听了音乐',
    '挑选一本书': '挑了一本书', '尝尝汤': '尝了尝汤', '帮忙': '帮了忙',
    '学历史': '学过历史', '学意大利语': '学过意大利语',
}

def sentence(text):
    return text[0].upper()+text[1:]+'.'

def build(book):
    scenes=defaultdict(dict)
    concepts={}
    for line in (Path(__file__).parent/'verb_scenes.txt').read_text().splitlines():
        if not line or line.startswith('#'):continue
        es,it,en,zh=line.split('|')
        phrase={lang:row.split(' ',1) for lang,row in zip(('es','it','en'),(es,it,en))}
        if any((l,p[0]) not in book for l,p in phrase.items()):continue
        for source,(lemma,tail) in phrase.items():
            ref=(source,lemma)
            if ref in concepts:continue
            concepts[ref]={k:v[0] for k,v in phrase.items()}
            for tense,forms in book[ref].items():
                if tense in ('participle','gerund'):continue
                example={}
                person=1 if tense=='command' else 0
                for lang,(base,rest) in phrase.items():
                    paradigm=book[lang,base]
                    key=tense
                    if lang=='en' and key in ('subPresent','subPast','imperfect'):
                        aux={'subPresent':'I might ','subPast':'They thought I might ','imperfect':'I used to '}[key]
                        example[lang]=sentence(aux+base+' '+rest)
                        continue
                    if key=='perfect' and lang=='it' and key not in paradigm:key='past'
                    if key not in paradigm:continue
                    word=paradigm[key][person].split('/')[0]
                    if not word:continue
                    prefix={
                      'es':{'imperfect':'Antes ','past':'Ayer ','future':'Mañana ','subPresent':'Es posible que ','subPast':'No creían que yo '},
                      'it':{'imperfect':'Prima ','past':'Quel giorno ','perfect':'Ieri ','future':'Domani ','subPresent':'È possibile che io ','subPast':'Non pensavano che io '},
                      'en':{'past':'Yesterday I ','future':'Tomorrow I ','command':''}
                    }[lang].get(key,'I ' if lang=='en' else '')
                    if lang=='en' and key=='command':rest=rest.replace(' my ',' your ')
                    example[lang]=sentence(prefix+word+' '+rest)
                example['zh']={'present':'我','imperfect':'以前我常常','past':'那天我' if source=='it' else '昨天我',
                  'future':'明天我会','perfect':'昨天我' if source=='it' else '我已经','conditional':'换作我，我会',
                  'subPresent':'我可能会','subPast':'他们没想到我会','command':'请'}[tense]+zh+('了。' if tense=='perfect' else '。')
                if source=='it' and tense=='past':
                    example['en']=example.get('en','').replace('Yesterday I','That day I')
                    example['es']=example.get('es','').replace('Ayer ','Aquel día ')
                if source=='it' and tense=='perfect':
                    example['en']='Yesterday I '+book['en',phrase['en'][0]]['past'][0]+' '+phrase['en'][1]+'.'
                    example['es']='Ayer '+book['es',phrase['es'][0]]['past'][0]+' '+phrase['es'][1]+'.'
                if source!='it' and tense=='perfect' and example.get('it','').startswith('Ieri '):
                    example['it']=sentence(example['it'][5:-1])
                if tense=='perfect' or tense=='past':
                    if zh in completed_actions:
                        example['zh']=example['zh'].split(zh)[0]+completed_actions[zh]+'。'
                scenes[ref][tense]=example
    def add(lemma,lines):
        for tense,text in lines.items():
            row=dict(zip(('es','it','en','zh'),text.split('|')))
            for lang,name in lemma.items():
                if (lang,name) in book and tense in book[lang,name]:
                    scenes[lang,name][tense]=row
    add({'es':'querer','it':'volere','en':'want'},{
        'present':'Quiero aprender italiano.|Voglio imparare l’italiano.|I want to learn Italian.|我想学意大利语。',
        'past':'Ayer quise llamarte.|Ieri volli chiamarti.|Yesterday I wanted to call you.|昨天我想给你打电话。',
        'imperfect':'Quería pedirte un favor.|Volevo chiederti un favore.|I wanted to ask you a favor.|我想请你帮个忙。',
        'future':'Después del viaje querré descansar.|Dopo il viaggio vorrò riposare.|I’ll want to rest after the trip.|旅行结束后我会想休息一下。',
        'conditional':'Querría una mesa para dos.|Vorrei un tavolo per due.|I would like a table for two.|我想订一张两人桌。',
        'perfect':'Siempre he querido visitar Roma.|Ho sempre voluto visitare Roma.|I have always wanted to visit Rome.|我一直想去罗马看看。',
        'subPresent':'Puede que quiera salir más tarde.|Può darsi che voglia uscire più tardi.|I might want to go out later.|我可能晚点想出门。',
        'subPast':'Si quisiera, podría ir a pie.|Se volessi, potrei andare a piedi.|If I wanted to, I could walk.|如果我愿意，可以走着去。'})
    add({'es':'querer'}, {'command':'Quiere a tu familia.|Ama la tua famiglia.|Love your family.|要爱你的家人。'})
    add({'es':'entender','it':'capire','en':'understand'},{
        'present':'Entiendo lo que dices.|Capisco quello che dici.|I understand what you’re saying.|我明白你的意思。',
        'past':'Por fin entendí la pregunta.|Finalmente capii la domanda.|I finally understood the question.|我终于听懂了这个问题。',
        'perfect':'He entendido la pregunta.|Ho capito la domanda.|I have understood the question.|我听懂了这个问题。',
        'future':'Con un ejemplo lo entenderé mejor.|Con un esempio capirò meglio.|I will understand better with an example.|有个例子我就会理解得更好。',
        'conditional':'Lo entendería mejor con un dibujo.|Con un disegno lo capirei meglio.|I would understand it better with a drawing.|有张图的话我就更容易理解了。',
        'command':'Entiende que necesito tiempo.|Capisci che ho bisogno di tempo.|Understand that I need time.|请理解我需要时间。'})
    add({'es':'ir','it':'andare','en':'go'},{
        'past':'Ayer fui al mercado.|Quel giorno andai al mercato.|I went to the market yesterday.|昨天我去了市场。',
        'perfect':'He ido al mercado.|Sono andato al mercato.|I have gone to the market.|我已经去市场了。'})
    add({'es':'ser','it':'essere','en':'be'},{
        'present':'Soy estudiante.|Sono uno studente.|I am a student.|我是一名学生。',
        'past':'Fui el primero en llegar.|Fui il primo ad arrivare.|I was the first to arrive.|我第一个到。',
        'command':'Sé amable.|Sii gentile.|Be kind.|请友善待人。'})
    add({'es':'poder','it':'potere'}, {
        'present':'Puedo ayudarte.|Posso aiutarti.|I can help you.|我能帮你。',
        'past':'Por fin pude entrar.|Finalmente potei entrare.|I was finally able to get in.|我终于能进去了。',
        'perfect':'He podido descansar.|Ho potuto riposare.|I have been able to rest.|我总算能休息一下了。',
        'imperfect':'Antes podía correr más rápido.|Prima potevo correre più veloce.|I used to be able to run faster.|以前我能跑得更快。',
        'future':'Mañana podré ir.|Domani potrò andare.|I’ll be able to go tomorrow.|明天我就可以去了。',
        'conditional':'Podría acompañarte.|Potrei accompagnarti.|I could go with you.|我可以陪你去。',
        'subPresent':'Espero que puedas venir.|Spero che tu possa venire.|I hope you can come.|我希望你能来。',
        'subPast':'Si pudiera, iría contigo.|Se potessi, andrei con te.|If I could, I would go with you.|如果可以，我会跟你去。'})
    add({'es':'gustar','it':'piacere','en':'like'},{
        'present':'Me gusta esta canción.|Mi piace questa canzone.|I like this song.|我喜欢这首歌。',
        'past':'Me gustó la película.|Il film mi piacque.|I liked the movie.|我喜欢那部电影。',
        'perfect':'Me ha gustado el concierto.|Mi è piaciuto il concerto.|I have enjoyed the concert.|我很喜欢这场音乐会。',
        'imperfect':'Me gustaba jugar aquí.|Mi piaceva giocare qui.|I used to like playing here.|我以前喜欢在这里玩。',
        'future':'Te gustará el libro.|Ti piacerà il libro.|You will like the book.|你会喜欢这本书的。',
        'conditional':'Me gustaría ir contigo.|Mi piacerebbe venire con te.|I would like to go with you.|我想和你一起去。',
        'subPresent':'Espero que te guste.|Spero che ti piaccia.|I hope you like it.|希望你会喜欢。',
        'subPast':'Quería que te gustara.|Volevo che ti piacesse.|I wanted you to like it.|我当时希望你会喜欢。'})
    add({'es':'querer','it':'volere','en':'want'}, {
        'participle':'Siempre he querido aprender italiano.|Ho sempre voluto imparare l’italiano.|I have always wanted to learn Italian.|我一直想学意大利语。',
        'gerund':'Llevo años queriendo aprender italiano.|Sono anni che voglio imparare l’italiano.|I have been wanting to learn Italian for years.|我想学意大利语已经好几年了。'})
    add({'es':'entender','it':'capire','en':'understand'},{
        'participle':'He entendido la pregunta.|Ho capito la domanda.|I have understood the question.|我听懂了这个问题。',
        'gerund':'Estoy entendiendo la lección.|Sto capendo la lezione.|I’m finally understanding the lesson.|我开始听懂这节课了。'})
    add({'es':'ir','it':'andare','en':'go'},{
        'participle':'Marco ha ido al mercado.|Marco è andato al mercato.|Marco has gone to the market.|马可去市场了。',
        'gerund':'Estoy yendo al mercado.|Sto andando al mercato.|I’m going to the market.|我正在去市场的路上。'})
    add({'es':'comer','it':'mangiare','en':'eat'},{
        'participle':'Ya he comido.|Ho già mangiato.|I’ve already eaten.|我已经吃过了。',
        'gerund':'Estoy comiendo una manzana.|Sto mangiando una mela.|I’m eating an apple.|我在吃苹果。'})
    add({'en':'want'},{
        'conditional':'Querría saber por qué.|Vorrei sapere perché.|I would want to know why.|我会想知道原因。',
        'future':'Querré descansar después del viaje.|Vorrò riposare dopo il viaggio.|I will want to rest after the trip.|旅行后我会想休息一下。',
        'perfect':'Siempre he querido un perro.|Ho sempre voluto un cane.|I have wanted a dog for years.|好几年来我一直想养只狗。',
        'command':'¡Quiérelo de verdad!|Desideralo davvero!|Want it with all your heart!|全心全意地渴望它吧！'})
    add({'en':'like'},{
        'perfect':'Siempre me ha gustado el jazz.|Mi è sempre piaciuto il jazz.|I have liked jazz since childhood.|我从小就喜欢爵士乐。',
        'command':'Dale un me gusta a la foto.|Metti un like alla foto.|Like the photo.|给照片点个赞。'})
    add({'it':'volere'},{
        'perfect':'Siempre he querido visitar Roma.|Ho voluto visitare Roma fin da bambino.|I have wanted to visit Rome since childhood.|从小我就想去罗马。',
        'gerund':'Si quieres, podemos ir a pie.|Volendo, possiamo andare a piedi.|If you like, we can walk.|如果你愿意，我们可以走着去。'})
    add({'en':'owe'}, {'command':'¡No le debas nada a nadie!|Non dovere niente a nessuno!|Owe nothing to anyone!|不要欠任何人的东西！'})
    add({'it':'fermarsi'}, {'participle':'Tras detenerse aquí, miró alrededor.|Fermatosi qui, si guardò intorno.|Having stopped here, he looked around.|他在这里停下来，环顾四周。'})
    add({'es':'ser','it':'essere','en':'be'}, {
        'gerund':'Hoy está siendo muy paciente.|Oggi sta mostrando molta pazienza.|He is being very patient today.|他今天表现得很有耐心。'})
    add({'it':'essere'},{'gerund':'Como es paciente, sabe escuchar.|Essendo paziente, sa ascoltare.|Being patient, he knows how to listen.|他很有耐心，懂得倾听。'})
    for lang,lemma in list(scenes):
        if 'participle' not in scenes[lang,lemma] and 'perfect' in scenes[lang,lemma] and 'participle' in book[lang,lemma]:
            scenes[lang,lemma]['participle']=scenes[lang,lemma]['perfect']
    extra={
      'querer':('volere',[
          'Quiero un café, por favor.|Voglio un caffè, per favore.|I want a coffee, please.|我想要一杯咖啡，谢谢。',
          'Quiero volver a casa.|Voglio tornare a casa.|I want to go home.|我想回家。',
          'No quiero llegar tarde.|Non voglio arrivare tardi.|I don’t want to be late.|我不想迟到。',
          'Quiero saber qué pasó.|Voglio sapere cosa è successo.|I want to know what happened.|我想知道发生了什么事。']),
      'entender':('capire',[
          'No entiendo esta palabra.|Non capisco questa parola.|I don’t understand this word.|我不懂这个词。',
          'Ahora entiendo el problema.|Ora capisco il problema.|Now I understand the problem.|现在我明白问题出在哪儿了。',
          'Te entiendo muy bien.|Ti capisco benissimo.|I understand you perfectly.|我完全理解你。',
          'No entiendo por qué.|Non capisco perché.|I don’t understand why.|我不明白为什么。'])}
    for base,(it,lines) in extra.items():
        for i,line in enumerate(lines,1):
            for ref in [('es',base),('it',it),('en','want' if base=='querer' else 'understand')]:
                scenes[ref]['present'+str(i)]=dict(zip(('es','it','en','zh'),line.split('|')))
    scenes['en','go']['past1']={'en':'We went home early.','es':'Nos fuimos a casa temprano.','it':'Siamo tornati a casa presto.','zh':'我们早早就回家了。'}
    from verb_practice import enrich
    enrich(scenes,book)
    return scenes,concepts
