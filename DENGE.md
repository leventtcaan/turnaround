# Denge

Kurtarma oranı: 2.000 tohumda, oyuncu 12. haftanın sonunda bankanın istediğini ödeyebildi mi? Aynı tohum her oyuncu için aynı şansı verir.
Yeniden ölçmek: `cd Motor && swift build -c release && python3 denge_yaz.py` (dükkân başına yaklaşık 40-60 saniye).

## Hedef (TASARIM.md)
| Oyuncu | Hedef |
|---|---|
| Rastgele | %10'dan az |
| Temkinli | %25-45 |
| Nedeni bilen | %75-90 |

Tek kazanan strateji kalmamalı: her nedenin birden fazla onarımı işe yaramalı, hiçbir körlemesine plan nedeni bilmek kadar iyi olmamalı.
Açgözlü ve dedektif için hedef yok, karşılaştırma için gösteriliyor.

## Ölçüm oyuncuları
- **Rastgele:** izinli her şey arasından eşit olasılıkla seçer. Dükkânı satması da mümkündür, bu kurtarma sayılmaz.
- **Açgözlü:** bugün kasada en çok para bırakanı seçer, hiçbir şeyi araştırmaz.
- **Temkinli:** her hafta bir yere bakar, sıra gözetmez. Fatura, kumar ve tartışmadan kaçar. Kaçağı ancak kanıtı varsa ve iki hafta geçince ya da kasa başlangıcın %70'inin altına inince, peşin en ucuz yolla onarır.
- **Nedeni bilen:** kaçağı baştan bilir, önce ölçer sonra onarır (yolu rastgele seçer), dükkânı makul yönetir, beş karardan birinde rastgele davranır.
- **Dedektif:** nedeni bilmez. Oyuncunun gördüğü sayılardan en şüpheliye bakar, yalnız ölçtüğünü onarır. Düğmede yazmayan etkilerin büyüklüğünü %70'e varan hatayla tahmin eder.
- **Körlemesine plan:** hiçbir şeye bakmadan sabit bir onarım listesi uygular, kartlarda nedeni bilen gibi oynar.

### Ölçümün sınırları
- Temkinli ve nedeni bilen oyuncular, güvene bağlı bir cevabın nasıl çıkacağını bilir; insan bunu bilmez. Dedektif de gizli etkilerin yönünü bilir, yalnız büyüklüğünü şaşırır. Gerçek oyuncunun oranı bu tabloyla kanıtlanmış olmaz.
- Körlemesine planların oranı, dükkânı iyi yöneten bir oyuncu varsayar. Bu yüzden rastgeleden çok yüksektir.
- 2.000 tohumda bir oranın ölçüm hatası yaklaşık ±1-2 puandır. Hedef sınırına değen satırlar başka tohumlarla sınırı az farkla geçebilir.
- Tablodaki 2.000 tohum ayar yaparken de kullanıldı; bu tabloda 30 satırın 30'u hedefte. Son ayardan sonra hiç kullanılmamış 1.000 tohumla (1.700.001-1.701.000) yeniden ölçüldü: 30 satırın 27'si hedefte. Taşan üçü spor salonunda nedeni bilen oyuncu (%90,4-91,4; sınırın en çok 1,4 puan üstünde, iki standart hata ±1,8). Tekrarı: `.build/release/balance --seeds 1000 --from 1700000`.

### Oyuncularda sonradan değişenler
Hedefi tutturmak için değil, bağımsız inceleme gerçekçi bulmadığı için:
- Hiçbir oyuncu henüz açılmamış kaçağın gizli değerlerini okumuyor; "belli değil" yazan seçeneğin iki sonucunu ortalıyor.
- "Sonra belli olacak" seçeneklerine sabit bir bedel biçiliyor.
- Dedektif ilk hafta değişiklik yapmıyor (uygulama da ilk oyunda buna izin vermiyor) ve söz vermenin bedelini bilmiyor. Bu, onun oranını %80'lerden %50-80 aralığına indirdi.
- Seçeneklerde yazan "müşteri eksilir" uyarısı yalnız insan oyuncu içindir; ölçüm oyuncuları etkileri zaten doğrudan okuyordu.
- İkinci kaçak 6-7. haftada başlar; ilk kaçağı erken kapatana daha erken, en erken 5. haftada gelir. Bu, ölçüm değil oyun değişikliğidir (kör oyuncular 4-5. haftayı boş buldu).
- Hiçbir oyuncu 9-10. haftadaki "kredinin tamamı" teklifini hesaplayarak almaz. Teklif geri çevrilince oyuna etkisi yoktur.
- Teşhis koymadan onarım pahalandı (28 Aralık sabahı): sağlam şeyi onaran ek ücret öder, kanıtsız işten çıkarma ya da sözleşme bozma davası büyüdü. Bu oyun değişikliği yalnız körlemesine oynayanı etkiler; ölçüm oyuncularına dokunulmadı.

### Teşhissiz kazanılır mı?
En iyi sabit plan üç kaçağı da sırayla onarıp hiçbir şeye bakmayan plandır. Oranı her dükkânın tablosunun altında yazar. Önce ve sonra (%, normal, bütün nedenler):

| Dükkân | Önce | Sonra | Nedeni bilen |
|---|---|---|---|
| Pizzacı | 50 | 34 | 79-85 |
| Çamaşırhane | 57 | 43 | 85-88 |
| Kitapçı | 41 | 41 | 84-87 |
| Spor salonu | 21 | 21 | 84-89 |
| Çiçekçi | 56 | 45 | 82-88 |

Hâlâ sıfır değil. Bu plan kartları nedeni bilen oyuncu gibi, yani çok iyi oynar; onu düz bir "rastgele"yle karşılaştırmak doğru olmaz. Yine de çamaşırhane, kitapçı ve çiçekçide teşhissiz oyuncunun şansı temkinli oyuncununkinin üst sınırında.

## Sayılar nerede?
Bütün denge sayıları `Motor/Sources/TurnaroundEngine/Numbers/` altında, dükkân başına bir JSON dosyasında (yaklaşık 460-540 sayı); ortak kurallar `common.json` içinde. Metinler `Strings/` altında. Fiyat App Store'dan gelir, kodda yazmaz.
- Taşıma bir dönüştürücüyle yapıldı ve öncesiyle sonrası arasında denge çıktısı birebir aynı kaldı.
- Test, kodun istediği her sayının dosyada olduğunu, dosyada fazladan sayı bulunmadığını, olasılık ve hafta aralıklarının geçerli olduğunu denetler.
- Son denge ayarı yalnız bu dosyalarla, kod derlenmeden yapıldı.
- **Hâlâ kodda olan:** bir seçeneğin *ne yaptığı*, koşullar ve haftalık hesabın kendisi. Yani yeni bir dükkân hâlâ yaklaşık 340 satır Swift ister. Bunu da veriye çevirmek küçük bir kural dili yazmak demek; beş dükkânı baştan sınamak gerekir. Altıncı dükkân yazılmadan önce değmez.

## Sonuç
<!-- tablo -->
### Pizzacı

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | deal | -817 | 1.9 | 0.0 | 37.9 | 85.3 | 67.3 |
| normal | cheese | -737 | 0.5 | 0.0 | 36.9 | 78.5 | 55.3 |
| normal | voids | -756 | 0.6 | 0.0 | 38.0 | 77.9 | 60.1 |
| uzman | deal | -881 | 2.1 | 0.0 | 35.4 | 85.0 | 66.1 |
| uzman | cheese | -795 | 0.8 | 0.0 | 39.9 | 79.8 | 56.6 |
| uzman | voids | -839 | 0.4 | 0.0 | 35.1 | 77.6 | 58.7 |

Onarım yolu (normal / uzman, %): deal → box.raise: 93.4 / 92.2 · deal → box.slim: 71.4 / 69.8 · deal → box.drop: 91.0 / 90.8 · cheese → vic.confront: 96.4 / 97.4 · cheese → vic.switch: 67.0 / 68.0 · voids → danny.talk: 91.4 / 91.8 · voids → danny.fire: 73.8 / 71.6

Oynama tarzı (normal / uzman, %): balanced: 81.3 / 81.9 · cutter: 62.5 / 64.8 · grower: 84.9 / 85.1 · people: 91.4 / 91.1

En iyi körlemesine plan: danny.fire, box.raise, vic.switch: 50.2 %

### Çamaşırhane

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | pipe | -594 | 1.5 | 0.0 | 26.1 | 87.3 | 71.0 |
| normal | coins | -626 | 1.4 | 0.0 | 31.1 | 87.2 | 73.5 |
| normal | hotel | -577 | 1.5 | 0.0 | 36.8 | 85.2 | 77.8 |
| uzman | pipe | -632 | 1.5 | 0.0 | 26.4 | 87.0 | 71.5 |
| uzman | coins | -670 | 1.6 | 0.0 | 29.6 | 84.5 | 72.1 |
| uzman | hotel | -644 | 1.6 | 0.0 | 32.6 | 82.0 | 74.3 |

Onarım yolu (normal / uzman, %): pipe → floor.dig: 93.6 / 93.6 · pipe → floor.liner: 87.4 / 88.0 · coins → gus.settle: 92.2 / 89.0 · coins → gus.locks: 85.6 / 82.8 · hotel → hotel.weight: 96.8 / 95.4 · hotel → hotel.cap: 90.6 / 86.4 · hotel → hotel.end: 74.0 / 68.0

Oynama tarzı (normal / uzman, %): balanced: 86.4 / 84.5 · cutter: 79.8 / 78.3 · grower: 74.9 / 71.8 · people: 84.3 / 82.0

En iyi körlemesine plan: floor.liner, gus.locks, hotel.weight: 57.1 %

### Kitapçı

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | order | -865 | 2.1 | 0.0 | 32.0 | 86.0 | 68.0 |
| normal | postage | -800 | 2.9 | 0.0 | 30.6 | 85.2 | 70.3 |
| normal | card | -868 | 1.9 | 0.0 | 27.9 | 87.3 | 66.5 |
| uzman | order | -922 | 2.4 | 0.0 | 32.7 | 85.3 | 68.2 |
| uzman | postage | -851 | 3.1 | 0.0 | 31.8 | 85.1 | 70.4 |
| uzman | card | -910 | 2.5 | 0.0 | 29.6 | 87.7 | 67.9 |

Onarım yolu (normal / uzman, %): order → janet.returns: 95.4 / 94.6 · order → janet.cancel: 93.6 / 94.0 · order → janet.switch: 64.4 / 63.8 · postage → post.slow: 92.0 / 91.4 · postage → post.charge: 95.4 / 95.2 · postage → post.collect: 61.4 / 62.2 · card → card.new: 89.4 / 88.4 · card → card.stop: 94.2 / 94.6

Oynama tarzı (normal / uzman, %): balanced: 85.3 / 84.9 · cutter: 70.5 / 71.7 · grower: 80.1 / 80.3 · people: 83.7 / 83.7

En iyi körlemesine plan: post.charge, card.stop, janet.cancel: 40.8 %

### Spor salonu

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | declined | -751 | 1.3 | 0.0 | 25.8 | 88.7 | 60.2 |
| normal | lease | -778 | 0.5 | 0.0 | 39.0 | 84.0 | 60.5 |
| normal | trainers | -715 | 0.7 | 0.0 | 28.6 | 89.0 | 60.1 |
| uzman | declined | -750 | 1.2 | 0.0 | 25.6 | 88.2 | 59.5 |
| uzman | lease | -808 | 0.5 | 0.0 | 33.5 | 81.6 | 56.1 |
| uzman | trainers | -746 | 0.6 | 0.0 | 25.4 | 86.3 | 56.0 |

Onarım yolu (normal / uzman, %): declined → payments.call: 96.6 / 95.6 · declined → payments.system: 79.4 / 75.8 · lease → sofia.return: 98.4 / 97.6 · lease → sofia.switch: 65.6 / 61.2 · trainers → trainers.fee: 97.0 / 95.4 · trainers → trainers.ban: 75.6 / 72.8

Oynama tarzı (normal / uzman, %): balanced: 87.4 / 85.1 · cutter: 66.6 / 63.7 · grower: 70.7 / 67.5 · people: 86.5 / 83.3

En iyi körlemesine plan: payments.call: 20.8 %

### Çiçekçi

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | weddings | -763 | 0.5 | 0.0 | 35.9 | 84.9 | 56.5 |
| normal | cold | -653 | 0.7 | 0.0 | 30.4 | 85.7 | 56.9 |
| normal | van | -764 | 0.3 | 0.0 | 27.3 | 82.0 | 50.1 |
| uzman | weddings | -788 | 0.6 | 0.0 | 36.8 | 85.7 | 58.5 |
| uzman | cold | -674 | 0.8 | 0.0 | 32.4 | 87.2 | 58.8 |
| uzman | van | -791 | 0.3 | 0.0 | 29.3 | 82.7 | 50.8 |

Onarım yolu (normal / uzman, %): weddings → grace.quote: 99.0 / 99.2 · weddings → grace.smaller: 76.4 / 77.6 · weddings → grace.stop: 82.6 / 85.0 · cold → cold.repair: 97.4 / 97.4 · cold → cold.seal: 77.6 / 78.2 · cold → cold.daily: 90.0 / 90.6 · van → jonah.talk: 95.4 / 95.8 · van → jonah.keys: 78.8 / 79.2 · van → jonah.courier: 76.2 / 77.2

Oynama tarzı (normal / uzman, %): balanced: 85.9 / 87.1 · cutter: 59.1 / 60.3 · grower: 78.5 / 79.3 · people: 89.3 / 89.3

En iyi körlemesine plan: cold.repair, grace.stop, jonah.talk: 55.6 %
<!-- /tablo -->
