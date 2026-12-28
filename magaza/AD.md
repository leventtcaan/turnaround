# Ad (28 Aralık 2026)

**Karar (Levent): Busy and Broke / Dolu Dükkân Boş Kasa.** Aşağısı seçimden önceki kıyas.

"Turnaround" bırakılmalı: ABD App Store'da adı birebir bu olan ya da bununla başlayan uygulamalar var ("Turnaround: Call Sheets", "Turnaround Adventure", "Turnaround Simulator").

| Sıra | İngilizce | Türkçe | Neden | Zayıf yanı |
|---|---|---|---|---|
| 1 | **Busy and Broke** | **Dolu Dükkân Boş Kasa** | Oyunun sorusunu üç kelimede söylüyor: iş çok, para yok. Kısa (14 karakter), akılda kalıyor, ikonun altına sığabilir | "Broke" kelimesi bütçe uygulamalarında ve "Broke to Boss" gibi oyunlarda geçiyor. Whop'ta "Busy But Broke" adlı bir kişisel gelişim ürünü var |
| 2 | **Sold at a Loss** | **Zararına Satış** | İki dilde de hazır deyim; en çok satan şeyin zarar ettirmesini anlatıyor | Yalnız bir nedeni anlatıyor; indirim uygulaması sanılabilir |
| 3 | **Full Shop, Empty Till** | **Dolu Dükkân Boş Kasa** | Türkçesinin birebir karşılığı, en açık anlatan | 21 karakter, ikon altında kesilir; "till" ABD'de daha az kullanılıyor |

**Öneri: 1.** Mağaza adı: "Busy and Broke: Business Sim" (28) ve "Dolu Dükkân Boş Kasa: İşletme" (29). Metinler bu ada göre yazıldı.

## Nasıl bakıldı
- App Store arama API'si: İngilizce üç ad yedi ülkede (us, gb, tr, de, fr, jp, kr), Türkçe adlar us, gb, tr'de. Aynı adlı ya da adı içeren uygulama çıkmadı. Ham sonuç: `kanit/ad-ara.json`, betik: `ad_ara.py`.
- Betik sınandı: "Turnaround" ve "Idle Shop Manager" için var olan uygulamaları buldu.
- Steam aramasında ve Google Play'in ilk sonuçlarında aynı ad görülmedi. İngilizce adlar için kısa bir web aramasında da aynı adlı oyun çıkmadı.
- Arama API'si bütün mağazayı göstermez. **Marka kaydına bakılmadı.** Ad App Store Connect'te alınmadan kesin sayılmaz.

## Elenenler
Where the Money Goes, The Money Leak (bütçe uygulamalarıyla karışır) · Ten Weeks Left, Ten Weeks to Save It (hafta sayacı ve birikim uygulamaları) · Out of the Red, Take the Keys (oyunu anlatmıyor) · The Till Is Short, Kasa Açığı (dar anlamlı).

## Adın geçtiği yerler
Oyun içi başlık `ui.title` (`Motor/.../Strings/ui.txt`) · ana ekrandaki ad `Uygulama/App/*.lproj/InfoPlist.strings`: "Busy and Broke" ve "Boş Kasa" (uzun Türkçe ad ikonun altında kesilir) · `metin/*/name.txt` · `app-review-notu.md`. Paket kimliği `dev.leventtcaan.turnaround` değişmedi, oyuncu görmez.
