#!/usr/bin/env python3
"""Codex'in ürettiği çizimleri oyunun kullandığı dosyalara böler (Pillow, numpy, scipy ister).
python3 sanat_kes.py KLASOR: KLASOR/<dükkân>-sahne.png, <dükkân>-insanlar.png (beyaz zeminde beş kişi), bank.png → Motor/Sources/TurnaroundUI/Art/"""
import sys
from pathlib import Path
import numpy as np
from scipy import ndimage
from PIL import Image, ImageChops, ImageDraw, ImageFilter
HEDEF = Path(__file__).resolve().parents[2] / "Motor/Sources/TurnaroundUI/Art"
KISILER = {"pizza": "rosa danny vic ines walt", "laundry": "nadia gus priya teresa omar", "books": "harriet theo janet adeyemi lund",
           "gym": "dana marcus sofia carl bernice", "florist": "mei jonah pieter grace kaplan"}

def saydam(i):
    """Zemini siler; gömlek ve saçtaki kırık beyaz kalır."""
    i = i.convert("RGB"); w, h = i.size
    genis = Image.new("RGB", (w + 2, h + 2), "white"); genis.paste(i, (1, 1))
    ImageDraw.floodfill(genis, (0, 0), (255, 0, 255), thresh=26)
    fark = ImageChops.difference(genis, Image.new("RGB", genis.size, (255, 0, 255))).convert("L").point(lambda v: 255 if v else 0)
    maske = fark.crop((1, 1, w + 1, h + 1)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.7))
    # Kol arası ve küpe içi gibi kapalı cepler: çizimlerin beyazı krem tonunda, saf beyaz yalnız zemindir.
    etiket, n = ndimage.label(np.array(i).min(2) >= 246); alan = np.bincount(etiket.ravel()); alan[0] = 0
    cep = Image.fromarray(np.where(np.isin(etiket, np.flatnonzero(alan > 25)), 0, 255).astype("uint8")).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.7))
    o = i.convert("RGBA"); o.putalpha(ImageChops.darker(maske, cep)); return o

def kisiler(i, adet):
    """Her büyük parça bir kişidir; sütunları çakışsa, hatta omuzları değse de ayrılır. Soldan sağa döner."""
    a = np.array(saydam(i)); dolu = a[..., 3] > 40
    for asinma in range(0, 13):  # değen omuzları ayırmak için çekirdekleri biraz incelt
        cekirdek = ndimage.binary_erosion(dolu, iterations=asinma) if asinma else dolu
        etiket, n = ndimage.label(cekirdek); alan = np.bincount(etiket.ravel())[1:]
        buyuk = [k + 1 for k in range(n) if alan[k] > alan.max() * 0.2]
        if len(buyuk) == adet: break
    else: raise SystemExit(f"{len(buyuk)} parça bulundu, {adet} bekleniyordu")
    # Her piksel en yakın çekirdeğin sahibine gider.
    etiket[~np.isin(etiket, buyuk)] = 0
    _, (y, x) = ndimage.distance_transform_edt(etiket == 0, return_indices=True); sahip = etiket[y, x]; out = []
    for k in buyuk:
        b = a.copy(); b[..., 3] = np.where(sahip == k, b[..., 3], 0)
        kirinti, m = ndimage.label(b[..., 3] > 90); b[..., 3] = np.where(ndimage.binary_dilation(kirinti == np.bincount(kirinti.ravel())[1:].argmax() + 1, iterations=2), b[..., 3], 0); o = Image.fromarray(b); kutu = o.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()
        out.append((kutu[0], o.crop(kutu)))
    return [o for _, o in sorted(out, key=lambda t: t[0])]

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
