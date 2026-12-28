#!/usr/bin/env python3
"""App Store'da ad adaylarını arar (iTunes Search API, yalnız adın kendisi gönderilir). Sonuç: kanit/ad-ara.json (önbellekli).
Kullanım: python3 magaza/ad_ara.py "Ad 1" "Ad 2" [--ulke us,gb,tr]"""
import json, re, sys, time, unicodedata, urllib.error, urllib.parse, urllib.request
from pathlib import Path
CIKTI = Path(__file__).resolve().parent / "kanit/ad-ara.json"

def sade(s):
    s = unicodedata.normalize("NFKD", s.replace("ı", "i").replace("’", "'")).encode("ascii", "ignore").decode().lower()
    return re.sub(r"[^a-z0-9]+", " ", s.replace("'", "")).strip()

def getir(ad, ulke):
    q = urllib.parse.urlencode({"term": ad, "country": ulke, "entity": "software", "limit": 50})
    hata = None
    for bekle in (0, 10, 30):
        time.sleep(bekle)
        try:
            with urllib.request.urlopen(f"https://itunes.apple.com/search?{q}", timeout=15) as r:
                return [{k: a.get(k) for k in ("trackName", "sellerName", "trackId", "primaryGenreName", "userRatingCount", "releaseDate")} for a in json.load(r)["results"]]
        except (urllib.error.URLError, TimeoutError) as e: hata = e
    return {"hata": str(hata)}

if __name__ == "__main__":
    a = sys.argv[1:]; ulkeler = ["us", "gb", "tr"]
    if "--ulke" in a: i = a.index("--ulke"); ulkeler = a[i + 1].split(","); del a[i:i + 2]
    veri = json.loads(CIKTI.read_text()) if CIKTI.exists() else {}
    for ad in a:
        tam, ici, hatali = {}, {}, []
        for u in ulkeler:
            k = f"{ad}|{u}"
            if not isinstance(veri.get(k), list): veri[k] = getir(ad, u); time.sleep(2.5)
            if not isinstance(veri[k], list): hatali.append(u); continue
            for s in veri[k]:
                h, n = sade(ad), sade(s["trackName"]); bas = sade(re.split(r"[:–—|]| - ", s["trackName"])[0])
                hedef = tam if h in (n, bas) else ici if h in n else None
                if hedef is not None: hedef.setdefault((s["trackName"], s["sellerName"], s["userRatingCount"]), []).append(u)
        ilk = veri[f"{ad}|{ulkeler[0]}"]
        print(f"## {ad} ({len(ad)}) hata={hatali}\n  TAM {tam}\n  ICINDE {ici}\n  ilk {[s['trackName'] for s in ilk[:4]] if isinstance(ilk, list) else ilk}", flush=True)
        CIKTI.write_text(json.dumps(veri, ensure_ascii=False, indent=1))
