#!/usr/bin/env python3
"""Codex'in ürettiği çizimleri oyunun kullandığı dosyalara böler (Pillow ister).
python3 sanat_kes.py KLASOR: KLASOR/<dükkân>-sahne.png, <dükkân>-insanlar.png (beyaz zeminde beş kişi), bank.png → Motor/Sources/TurnaroundUI/Art/"""
import sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter
HEDEF = Path(__file__).resolve().parents[2] / "Motor/Sources/TurnaroundUI/Art"
KISILER = {"pizza": "rosa danny vic ines walt", "laundry": "nadia gus priya teresa omar", "books": "harriet theo janet samuel lund",
           "gym": "dana marcus sofia carl bernice", "florist": "mei jonah pieter grace ruth"}

def saydam(i):
    """Yalnız kenardan ulaşılan beyazı siler; gömlek ve saçtaki beyaz kalır."""
    i = i.convert("RGB"); w, h = i.size
    genis = Image.new("RGB", (w + 2, h + 2), "white"); genis.paste(i, (1, 1))
    ImageDraw.floodfill(genis, (0, 0), (255, 0, 255), thresh=26)
    fark = ImageChops.difference(genis, Image.new("RGB", genis.size, (255, 0, 255))).convert("L").point(lambda v: 255 if v else 0)
    maske = fark.crop((1, 1, w + 1, h + 1)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.7))
    o = i.convert("RGBA"); o.putalpha(maske); return o

def kisiler(i, adet):
    a = saydam(i); m = a.getchannel("A"); w, h = a.size
    dolu = [m.crop((x, 0, x + 1, h)).getextrema()[1] > 40 for x in range(w)]
    bas, parca = None, []
    for x, d in enumerate(dolu + [False]):
        if d and bas is None: bas = x
        if not d and bas is not None:
            if x - bas > 60: parca.append((bas, x))
            bas = None
    assert len(parca) == adet, f"{len(parca)} parça bulundu: {parca}"
    return [a.crop((x0, 0, x1, h)).crop(a.crop((x0, 0, x1, h)).getchannel("A").getbbox()) for x0, x1 in parca]

def yaz(i, ad, boy=560):
    i = i.resize((round(i.width * boy / i.height), boy), Image.LANCZOS)
    i.quantize(200, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE).save(HEDEF / f"{ad}.png", optimize=True)

if __name__ == "__main__":
    k = Path(sys.argv[1]); HEDEF.mkdir(parents=True, exist_ok=True)
    for d, adlar in KISILER.items():
        if (k / f"{d}-sahne.png").exists(): Image.open(k / f"{d}-sahne.png").convert("RGB").resize((1536, 1024), Image.LANCZOS).save(HEDEF / f"{d}-scene.jpg", quality=86, optimize=True)
        if (k / f"{d}-insanlar.png").exists():
            for ad, i in zip(adlar.split(), kisiler(Image.open(k / f"{d}-insanlar.png"), 5)): yaz(i, f"{d}-{ad}")
    if (k / "bank.png").exists(): yaz(kisiler(Image.open(k / "bank.png"), 1)[0], "bank")
    for f in sorted(HEDEF.iterdir()): print(f.name, Image.open(f).size, f.stat().st_size // 1024, "KB")
