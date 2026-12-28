"""Build the offline CC BY-SA 4.0 index from Hermit Dave's FrequencyWords."""
import hashlib
import sqlite3
import unicodedata
from pathlib import Path
from urllib.request import urlopen
import sys

CHECKSUMS = {'de': 'd9e50546fd7e8b6fe6542a2b33c51d1331092b2a3916ec09f80d97856068705b', 'en': '5351ff405b1126ef555791dd4d9798a48e3e9a501a9fc481a9da957752cfb458', 'es': 'dcff3ad4316192f4dc4ff7d26e637c6ff314ef1ca0f3f720c5649018a71056c0', 'it': 'bb96cdcb56d28342c1e909db6b2525448b7767136b7e86a2ccc649a1be66fc19', 'zh_cn': '25599e00347b893e55c3058a748819b3fe19403291cd12f7c03af128e7f3fe45'}

def rows():
    for code, expected in CHECKSUMS.items():
        url = f"https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/{code}/{code}_50k.txt"
        if len(sys.argv) > 1:
            raw = (Path(sys.argv[1]) / (code + ".txt")).read_bytes()
        else:
            with urlopen(url, timeout=60) as f:
                raw = f.read()
        if hashlib.sha256(raw).hexdigest() != expected:
            raise ValueError(f"Unexpected data for {code}")
        for line in raw.decode("utf8").splitlines():
            word, count = line.rsplit(" ", 1)
            key = unicodedata.normalize("NFC", word.lower().replace("’", "'"))
            yield code[:2], key, int(count)

output = Path(__file__).resolve().parents[1] / "Quattro" / "Frequency.db"
with sqlite3.connect(":memory:") as db:
    db.execute("CREATE TABLE freq(lang TEXT, word TEXT, n INTEGER, PRIMARY KEY(lang,word)) WITHOUT ROWID")
    db.executemany("INSERT INTO freq VALUES (?,?,?) ON CONFLICT(lang,word) DO UPDATE SET n=n+excluded.n", rows())
    db.commit()
    print(db.execute("SELECT lang,count(*) FROM freq GROUP BY lang").fetchall())
    tmp = output.with_suffix(".tmp")
    db.execute("VACUUM INTO ?", (str(tmp),))
    tmp.replace(output)
