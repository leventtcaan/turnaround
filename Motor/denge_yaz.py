#!/usr/bin/env python3
"""DENGE.md içindeki tabloları ölçümden yeniden yazar.

Kullanım: swift build -c release && python3 denge_yaz.py [--hazir KLASOR]
--hazir: önceden alınmış f_<dukkan>.txt çıktılarını kullanır. Metin elle yazılır, yalnız işaretler arası değişir.
"""
import pathlib, re, subprocess, sys
KOK = pathlib.Path(__file__).resolve().parent
AD = {"pizza": "Pizzacı", "laundry": "Çamaşırhane", "books": "Kitapçı", "gym": "Spor salonu", "florist": "Çiçekçi"}
hazir = pathlib.Path(sys.argv[sys.argv.index("--hazir") + 1]) if "--hazir" in sys.argv else None
cikti = []
for d, ad in AD.items():
    t = (hazir / f"f_{d}.txt").read_text() if hazir else subprocess.run([KOK / ".build/release/balance", d, "--seeds", "2000", "--table"], capture_output=True, text=True, check=True).stdout
    cikti += [f"### {ad}", "", "| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |", "|---|---|---|---|---|---|---|---|"]
    for s in t.splitlines():
        if re.match(r"\| (normal|expert) ", s):
            h = [x.strip() for x in s.strip("|").split("|")]
            cikti.append("| " + " | ".join(["normal" if h[0] == "normal" else "uzman"] + h[1:8]) + " |")
    def bolum(bas): return re.search(re.escape(bas) + r".*:\n((?:- .*\n?)+)", t)[1].strip().splitlines()
    cikti += ["", "Onarım yolu (normal / uzman, %): " + " · ".join(x[2:] for x in bolum("Knower by way"))]
    cikti += ["", "Oynama tarzı (normal / uzman, %): " + " · ".join(x[2:] for x in bolum("Knower by style"))]
    cikti += ["", "En iyi körlemesine plan: " + bolum("Best blind plans")[0][2:] + " %", ""]
p = KOK.parent / "DENGE.md"; m = p.read_text()
p.write_text(re.sub(r"(<!-- tablo -->\n).*(<!-- /tablo -->)", lambda e: e[1] + "\n".join(cikti) + e[2], m, flags=re.S))
print("tamam")
