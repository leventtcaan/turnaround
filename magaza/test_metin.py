#!/usr/bin/env python3
"""Mağaza metni sınırları: python3 magaza/test_metin.py. Apple anahtar kelime alanını 100 BAYT sayar; Türkçe harfler 2 bayttır."""
import json, re, unicodedata, unittest
from pathlib import Path
M = Path(__file__).resolve().parent
KOK = M.parent
DILLER = {"en-US": "en", "tr": "tr"}
SINIR = {"name": 30, "subtitle": 30, "promotional_text": 170, "description": 4000, "release_notes": 4000}
FIYAT = re.compile(r"[$€₺£]|\d+[.,]99|\bTL\b|\bfree\b|ücretsiz|bedava", re.I)

def oku(d, a): return unicodedata.normalize("NFC", (M / "metin" / d / f"{a}.txt").read_text()).rstrip("\n")
def kelime(s): return set(re.findall(r"[^\W\d_]+", s.replace("İ", "i").lower()))
def oyun(dosya, anahtar, dil):
    m = re.search(rf"^# {re.escape(anahtar)}\nen: (.*)\ntr: (.*)$", (KOK / f"Motor/Sources/TurnaroundEngine/Strings/{dosya}.txt").read_text(), re.M)
    return m[1 if dil == "en" else 2]
def anahtar_sorunlari(ad, alt, alan):
    k = alan.split(","); s = []
    if len(alan.encode()) > 100: s.append(f"{len(alan.encode())} bayt")
    if ", " in alan or " ," in alan: s.append("virgül yanında boşluk")
    if len(set(k)) != len(k): s.append("tekrar")
    if set(k) & kelime(ad + " " + alt): s.append("ad/alt başlıkta zaten var")
    return s

class Metin(unittest.TestCase):
    def test_sinirlar(self):
        for d in DILLER:
            for a, n in SINIR.items():
                with self.subTest(dil=d, alan=a): self.assertTrue(0 < len(oku(d, a)) <= n, len(oku(d, a)))
    def test_anahtar_kelimeler(self):
        for d in DILLER:
            with self.subTest(dil=d): self.assertEqual(anahtar_sorunlari(oku(d, "name"), oku(d, "subtitle"), oku(d, "keywords")), [])
    def test_ad_oyundakiyle_ayni(self):
        for d, dil in DILLER.items(): self.assertEqual(oku(d, "name").split(":")[0], oyun("ui", "ui.title", dil))
    def test_ad_ve_alt_baslikta_fiyat_yok(self):
        for d in DILLER:
            for a in ("name", "subtitle", "keywords"): self.assertIsNone(FIYAT.search(oku(d, a)), (d, a))
    def test_satin_alma_oyunla_ayni(self):
        u = json.loads((M / "metin/satin-alma.json").read_text())
        self.assertIn(u["urun"], (KOK / "Motor/Sources/TurnaroundUI/Till.swift").read_text())
        for d, dil in DILLER.items():
            t = u["metin"][d]; self.assertTrue(2 <= len(t["ad"]) <= 30 and 0 < len(t["aciklama"]) <= 45, d)
            self.assertEqual(t["ad"], oyun("ui", "ui.buy.title", dil)); self.assertIn(t["ad"], oku(d, "description"))
    def test_review_notu(self):
        n = (M / "app-review-notu.md").read_text().split("<!-- NOT -->")[1].strip()
        self.assertLessEqual(len(n.encode()), 4000)
        for dosya, k in [("ui", "ui.takekeys"), ("ui", "ui.open.look"), ("ui", "ui.open.skip"), ("ui", "ui.check.choose"), ("ui", "ui.openshop"), ("ui", "ui.change.choose"), ("ui", "ui.buy.short"), ("ui", "ui.restore"), ("pizza", "pizza.count")]:
            self.assertIn(f'"{oyun(dosya, k, "en")}"', n, k)
    def test_denetim_bozugu_yakaliyor(self):
        self.assertTrue(anahtar_sorunlari("A", "B", "ş" * 51)); self.assertTrue(anahtar_sorunlari("Shop", "B", "shop,till")); self.assertTrue(anahtar_sorunlari("A", "B", "a, b"))

if __name__ == "__main__":
    for d in DILLER: print(d, {a: len(oku(d, a)) for a in SINIR}, "anahtar bayt:", len(oku(d, "keywords").encode()))
    unittest.main()
