# İkinci oyun: dükkân kurtarma simülatörü (28 Aralık 2026)

Sahibi: ana oturum. Ad: Busy and Broke / Dolu Dükkân Boş Kasa (Levent, 28 Aralık 2026); koddaki çalışma adı `Turnaround`.

## Tek cümle
Batmakta olan bir dükkânı devraldın. Bankanın kapıya dayanmasına 10 hafta var. Para nereden kaçıyor, bul ve kurtar.

## Neden bu tür
Kanıtlı tür: işletme yönetimi. 28 Aralık 2026'da ABD App Store: Coffee Inc 2 2,99 $, 2.520 puanlama (4,7) ve 0,99-1,99 $ ek paketler; Apple Arcade sürümü 2.987 puanlama (4,6). Gelir rakamı bulunamadı.
Yorumlarda tekrar eden kusurlar: öğretici yok, hesaplar anlaşılmıyor ("math doesn't math"), 20 dükkânda angarya, senaryolar tekrar ediyor, oyunun sonu yok.

## Bizi ayıran
1. **Kurtarma, büyütme değil.** Her dükkân ayrı bir teşhis bulmacasıdır: görünen dert ile gerçek neden farklıdır.
2. **Her sayı kendini açıklar.** Bir rakama dokununca hangi olaylardan geldiği satır satır görünür; gizli formül yok. Toplamlar her zaman tutar.
3. **Kısa tur:** 10 hafta (28 Aralık'ta 12'den indi: son haftalar boş kalıyordu), 20-30 dakika, kesin son (kurtuldu, devredildi, battı) ve karne. Tekrar oynanır.
4. **Az ama ağır karar:** haftada 2-4 karar. Angarya yok.
5. **İnsanlar:** çalışan, tedarikçi, ev sahibi, müdavim; her biri kısa mesajlarla konuşur ve sözünü hatırlar.
Coffee Inc'in kahve teması, metni, ekran düzeni ve adı kullanılmaz.

## 1.0 içeriği
| Dükkân | Görünen dert | Fiyat |
|---|---|---|
| Pizzacı | Kuyruk var, kasa boş | ücretsiz, baştan sona |
| Çamaşırhane, kitapçı, spor salonu, çiçekçi | her biri başka neden | tek seferlik tam sürüm 5,99 $ |

- Her dükkânda en az üç farklı gerçek neden vardır; tur başında biri seçilir, ipuçları ona göre değişir. Böylece ikinci oynayış yeni bir bulmacadır.
- **Haftalık Meydan Okuma:** herkese aynı dükkân ve aynı tohum; skor kartı paylaşılır. Sunucu yok; tohum tarihten üretilir.
- Bağımsız zorluk: normal ve uzman. Reklam, abonelik, sahte para, bekleme süresi yok. Üçüncü taraf SDK ve veri toplama yok.

## Ekonomi motoru (saf Swift, arayüzsüz, belirlenimli)
- Aynı tohum ve aynı kararlar her zaman aynı sonucu verir. Para tam sayı kuruş/sent ile tutulur.
- Her hafta bir olay defteri üretir; bilanço ve ekrandaki bütün sayılar yalnız bu defterden hesaplanır.
- Değişmezler testlidir: kasa farkı = giriş − çıkış; stok eksiye düşmez; her gider bir olaya bağlıdır.
- Denge botlarla ölçülür: rastgele, açgözlü, temkinli ve "nedeni bilen" oyuncu. Hedef: rastgele %10'dan az, temkinli %25-45, nedeni bulan %75-90 kurtarır. Tek kazanan strateji kalmaz.

## Görsel dil (28 Aralık 2026 akşamı değişti; Levent'in uyarısı)
İlk görünüm (defter, el yazısı, kırmızı kalem, yapışkan not) Levent'in artifact tercihlerinden yanlışlıkla alınmıştı ve piyasada karşılığı yoktu; bırakıldı. Ölçü artık tutmuş dükkân oyunlarıdır: `GORUNUM.md`.
- Renkli, çizgi film tadında dükkân sahnesi; tezgâhta yüzü olan insanlar, konuşma balonu.
- Üstte para göstergesi, hafta ilerleme çubuğu. Beyaz yuvarlak köşeli paneller, dolgun renkli düğmeler, yuvarlak kalın yazı.
- Her dükkânın kendi rengi ve sahnesi var. Tek tema, açık; koyu tema yok.
- Tür alışkanlığı alınır; hiçbir oyunun karakteri, çizimi, metni ya da ekran düzeni kopyalanmaz.
- Görseller Codex ile üretilir, tek tek elenir. Özensiz yapay zekâ metni ve görseli yasak.

## Teknoloji
Swift, SwiftUI, Swift Charts, en düşük iOS 17, iPhone dikey, StoreKit 2. İngilizce ana dil, Türkçe ikinci; altyapı çok dile hazır.

## Video fikri (her tur bir video)
"Bu pizzacı haftada 900 dolar kaybediyor. Nedenini 10 saniyede bul."
