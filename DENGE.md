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
- Tablodaki 2.000 tohum ayar yaparken de kullanıldı; bu tabloda 30 satırın 30'u hedefte. Son ayardan sonra hiç kullanılmamış 1.000 tohumla (1.700.001-1.701.000) yeniden ölçüldü: 30 satırın 27'si hedefte. Taşan üçü spor salonunda nedeni bilen oyuncu (%90,6-91,4; sınırın en çok 1,4 puan üstünde, iki standart hata ±1,8). Tekrarı: `.build/release/balance --seeds 1000 --from 1700000`.

### Oyuncularda sonradan değişenler
Hedefi tutturmak için değil, bağımsız inceleme gerçekçi bulmadığı için:
- Hiçbir oyuncu henüz açılmamış kaçağın gizli değerlerini okumuyor; "belli değil" yazan seçeneğin iki sonucunu ortalıyor.
- "Sonra belli olacak" seçeneklerine sabit bir bedel biçiliyor.
- Dedektif ilk hafta değişiklik yapmıyor (uygulama da ilk oyunda buna izin vermiyor) ve söz vermenin bedelini bilmiyor. Bu, onun oranını %80'lerden %50-80 aralığına indirdi.
- Seçeneklerde yazan "müşteri eksilir" uyarısı yalnız insan oyuncu içindir; ölçüm oyuncuları etkileri zaten doğrudan okuyordu.
- İkinci kaçak 6-7. haftada başlar; ilk kaçağı erken kapatana daha erken, en erken 5. haftada gelir. Bu, ölçüm değil oyun değişikliğidir (kör oyuncular 4-5. haftayı boş buldu).
- Hiçbir oyuncu 9-10. haftadaki "kredinin tamamı" teklifini hesaplayarak almaz. Teklif geri çevrilince oyuna etkisi yoktur.

## Sonuç
<!-- tablo -->
### Pizzacı

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | deal | -817 | 1.9 | 0.0 | 37.9 | 85.4 | 67.2 |
| normal | cheese | -737 | 0.5 | 0.0 | 36.9 | 78.7 | 55.2 |
| normal | voids | -756 | 0.5 | 0.0 | 38.0 | 77.9 | 60.2 |
| uzman | deal | -881 | 2.1 | 0.0 | 35.4 | 85.0 | 66.2 |
| uzman | cheese | -795 | 0.8 | 0.0 | 39.9 | 80.0 | 56.6 |
| uzman | voids | -839 | 0.4 | 0.0 | 35.1 | 77.5 | 58.8 |

Onarım yolu (normal / uzman, %): deal → box.raise: 93.2 / 92.2 · deal → box.slim: 71.4 / 69.8 · deal → box.drop: 91.2 / 90.8 · cheese → vic.confront: 96.4 / 97.4 · cheese → vic.switch: 67.0 / 68.0 · voids → danny.talk: 91.4 / 91.8 · voids → danny.fire: 74.0 / 71.8

Oynama tarzı (normal / uzman, %): balanced: 81.4 / 81.9 · cutter: 62.7 / 64.8 · grower: 85.1 / 84.9 · people: 91.4 / 91.1

En iyi körlemesine plan: danny.fire, box.raise, vic.switch: 50.2 %

### Çamaşırhane

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | pipe | -594 | 1.4 | 0.0 | 26.1 | 86.8 | 69.9 |
| normal | coins | -626 | 1.2 | 0.0 | 31.1 | 86.8 | 72.6 |
| normal | hotel | -577 | 1.5 | 0.0 | 36.8 | 85.2 | 77.4 |
| uzman | pipe | -632 | 1.5 | 0.0 | 26.4 | 86.0 | 70.5 |
| uzman | coins | -670 | 1.6 | 0.0 | 29.6 | 84.1 | 71.2 |
| uzman | hotel | -644 | 1.6 | 0.0 | 32.6 | 82.2 | 73.8 |

Onarım yolu (normal / uzman, %): pipe → floor.dig: 94.0 / 94.4 · pipe → floor.liner: 86.8 / 86.8 · coins → gus.settle: 91.6 / 89.0 · coins → gus.locks: 84.6 / 81.6 · hotel → hotel.weight: 97.4 / 95.0 · hotel → hotel.cap: 90.8 / 86.2 · hotel → hotel.end: 74.2 / 68.4

Oynama tarzı (normal / uzman, %): balanced: 86.2 / 84.3 · cutter: 79.7 / 78.4 · grower: 74.0 / 71.6 · people: 84.5 / 82.1

En iyi körlemesine plan: floor.liner, gus.locks, hotel.weight: 57.5 %

### Kitapçı

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | order | -865 | 2.1 | 0.0 | 32.0 | 86.0 | 68.0 |
| normal | postage | -800 | 2.8 | 0.0 | 30.6 | 85.3 | 70.4 |
| normal | card | -868 | 1.9 | 0.0 | 27.9 | 87.3 | 66.3 |
| uzman | order | -922 | 2.4 | 0.0 | 32.7 | 85.7 | 68.2 |
| uzman | postage | -851 | 3.1 | 0.0 | 31.8 | 85.2 | 71.0 |
| uzman | card | -910 | 2.4 | 0.0 | 29.6 | 87.8 | 68.1 |

Onarım yolu (normal / uzman, %): order → janet.returns: 95.6 / 94.2 · order → janet.cancel: 94.0 / 93.8 · order → janet.switch: 65.0 / 63.4 · postage → post.slow: 92.0 / 91.6 · postage → post.charge: 95.2 / 95.2 · postage → post.collect: 61.8 / 62.2 · card → card.new: 89.2 / 89.0 · card → card.stop: 94.0 / 94.6

Oynama tarzı (normal / uzman, %): balanced: 85.1 / 85.0 · cutter: 70.9 / 72.3 · grower: 80.5 / 80.5 · people: 84.2 / 83.7

En iyi körlemesine plan: post.charge, card.stop, janet.cancel: 41.2 %

### Spor salonu

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | declined | -751 | 1.2 | 0.0 | 25.8 | 88.8 | 60.2 |
| normal | lease | -778 | 0.5 | 0.0 | 39.0 | 84.0 | 60.5 |
| normal | trainers | -715 | 0.7 | 0.0 | 28.6 | 89.0 | 60.2 |
| uzman | declined | -750 | 1.2 | 0.0 | 25.6 | 88.3 | 59.3 |
| uzman | lease | -808 | 0.5 | 0.0 | 33.5 | 81.6 | 56.1 |
| uzman | trainers | -746 | 0.6 | 0.0 | 25.4 | 86.3 | 56.0 |

Onarım yolu (normal / uzman, %): declined → payments.call: 96.6 / 95.6 · declined → payments.system: 79.4 / 75.8 · lease → sofia.return: 98.4 / 97.6 · lease → sofia.switch: 65.8 / 61.2 · trainers → trainers.fee: 97.0 / 95.4 · trainers → trainers.ban: 75.6 / 72.6

Oynama tarzı (normal / uzman, %): balanced: 87.5 / 85.1 · cutter: 66.6 / 63.8 · grower: 70.6 / 67.5 · people: 86.6 / 83.5

En iyi körlemesine plan: payments.call: 20.8 %

### Çiçekçi

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | weddings | -763 | 0.6 | 0.0 | 35.9 | 84.8 | 56.7 |
| normal | cold | -653 | 0.8 | 0.0 | 30.4 | 85.6 | 56.8 |
| normal | van | -764 | 0.3 | 0.0 | 27.3 | 82.0 | 50.3 |
| uzman | weddings | -788 | 0.7 | 0.0 | 36.8 | 85.7 | 58.5 |
| uzman | cold | -674 | 0.9 | 0.0 | 32.4 | 87.3 | 59.0 |
| uzman | van | -791 | 0.3 | 0.0 | 29.3 | 82.8 | 51.0 |

Onarım yolu (normal / uzman, %): weddings → grace.quote: 99.0 / 99.2 · weddings → grace.smaller: 76.6 / 77.6 · weddings → grace.stop: 82.8 / 85.0 · cold → cold.repair: 97.6 / 97.4 · cold → cold.seal: 78.0 / 78.0 · cold → cold.daily: 90.0 / 90.8 · van → jonah.talk: 95.4 / 95.8 · van → jonah.keys: 79.4 / 79.6 · van → jonah.courier: 76.4 / 77.2

Oynama tarzı (normal / uzman, %): balanced: 85.9 / 87.2 · cutter: 59.4 / 60.5 · grower: 78.6 / 79.3 · people: 89.7 / 89.4

En iyi körlemesine plan: cold.repair, grace.stop, jonah.talk: 55.6 %
<!-- /tablo -->
