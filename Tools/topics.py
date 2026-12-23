"""Offline semantic labels. WordNet lexicographer files and parent synsets give broad
coverage, while editorial tags describe a specific sense of a daily expression."""
from functools import lru_cache

FILES = {
    'describe': '00 01 02 07 25 44', 'life': '04 11 26 30 34 35 42', 'animals': '05',
    'objects': '06 27', 'health': '08 29', 'learning': '09 31', 'language': '10 32',
    'feelings': '12 16 37', 'food': '13', 'people': '14 18 24 41', 'places': '15',
    'nature': '17 19 20 22 43', 'money': '21 40', 'numbers': '23', 'time': '28',
    'sport': '33', 'arts': '36', 'motion': '38', 'senses': '39'
}
BASE = {n: topic for topic, ids in FILES.items() for n in ids.split()}
# Only inherit from named hypernyms, never from isolated words in a definition.
ROOTS = {
    'baking': {'bread', 'baked goods', 'pastry', 'cake', 'cookie'},
    'drinks': {'beverage', 'fruit juice', 'drinking water'},
    'travel': {'public transport', 'vehicle', 'travel', 'journey', 'airport', 'station', 'hotel'},
    'sport': {'athletic game', 'athletic contest', 'sport', 'sports equipment'},
    'food': {'meal', 'foodstuff', 'edible fruit', 'edible nut', 'vegetable', 'food product'},
    'health': {'medical instrument', 'physician', 'medical practitioner', 'disease', 'medicine', 'medical care'},
    'learning': {'educational institution', 'educator', 'course of study', 'schoolteacher'},
    'arts': {'musical instrument', 'music', 'performing arts', 'artwork', 'musician', 'artist'},
    'tech': {'computer', 'software', 'electronic device', 'computer network'},
    'home': {'furniture', 'home appliance', 'kitchen utensil', 'dwelling'},
    'money': {'financial institution', 'currency', 'commercial transaction'},
    'places': {'building', 'municipality', 'restaurant'},
}
SPECIAL = {
    'food': 'bread|apple|orange|cheese|rice|breakfast|lunch|dinner|eat|restaurant|coffee|milk|tea|latte|water|drink',
    'baking': 'bread', 'drinks': 'water|tea|coffee|latte|milk|a coffee|drink',
    'life': 'eat|drink|sleep|work|garbage|need|buy|open|appointment|make an appointment|breakfast|lunch|dinner|life',
    'home': 'garden|house|home|garbage|bench|cat|dog|ornamental fish',
    'nature': 'garden|flower|sunflower|sunlight|sunshine|sunset|sky|sea|moon|star|sun|rain|wind|snow|mountain|beach|weather|water|spring|summer|autumn|winter|breeze',
    'travel': 'journey|beach|street|city|train|car|airport|restaurant|hotel|reserve|reservation|go|have a good trip|sea',
    'places': 'city|airport|restaurant|hotel|library|school|bank|street|garden|home|house|beach',
    'money': 'money|bank|buy', 'arts': 'music|movie|book', 'objects': 'book|bench|mobile phone|computer',
    'tech': 'mobile phone|computer', 'time': 'time|today|tomorrow|yesterday|now|appointment|spring|summer|autumn|winter',
    'people': 'friend|teacher|student', 'feelings': 'love|dream|happiness|freedom|hope|courage|nostalgia|patience|happy|like|want|I want|I miss you|I love you',
    'animals': 'ornamental fish|dog|cat', 'health': 'sleep|appointment|make an appointment',
    'learning': 'book|library|school|teacher|student|language|dictionary|learn|study|read|write|understand|I understand|know|question|answer|translate',
    'language': 'word|language|dictionary|English|Italian|Spanish|Chinese|speak|listen|read|write|translate|question|answer',
    'senses': 'see|listen|light', 'motion': 'run|walk|go|take a walk', 'sport': 'run|walk',
}
SPECIAL = {tag:set(words.split('|')) for tag,words in SPECIAL.items()}

class Tagger:
    def __init__(self):
        self.parents = {}
        self.base = {}
        self.extra = {}

    def record(self, key, fields, end, lemmas):
        self.base[key] = BASE.get(fields[1])
        self.parents[key] = [fields[j+1]+'-'+fields[j+2] for j in range(end+1, end+1+int(fields[end])*4, 4)
                             if fields[j] in ('@','@i')]
        if key.endswith('-n'):
            self.extra[key] = {tag for tag, roots in ROOTS.items() if roots.intersection(lemmas)}

    @lru_cache(maxsize=None)
    def inherited(self, key):
        result = set(self.extra.get(key, ()))
        for parent in self.parents.get(key, ()):
            result.update(self.inherited(parent))
        return result

    def labels(self, ref, match, head):
        if ref.startswith('q'):
            tags = [tag for tag, words in SPECIAL.items() if head in words]
            if ref.endswith('-p'): tags.append('phrases')
            if tags: return tags
        key = match or ref
        labels = sorted(self.inherited(key))
        base = self.base.get(key) or {'a':'describe','r':'describe','v':'actions','p':'phrases'}.get(ref[-1], 'other')
        if base not in labels and (not labels or base not in ('objects','other')): labels.append(base)
        return labels
