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
- Aynı 2.000 tohum hem ayar hem ölçüm için kullanıldı.

### Oyuncularda sonradan değişenler
Hedefi tutturmak için değil, bağımsız inceleme gerçekçi bulmadığı için:
- Hiçbir oyuncu henüz açılmamış kaçağın gizli değerlerini okumuyor; "belli değil" yazan seçeneğin iki sonucunu ortalıyor.
- "Sonra belli olacak" seçeneklerine sabit bir bedel biçiliyor.
- Dedektif ilk hafta değişiklik yapmıyor (uygulama da ilk oyunda buna izin vermiyor) ve söz vermenin bedelini bilmiyor. Bu, onun oranını %80'lerden %50-80 aralığına indirdi.
- Hiçbir oyuncu 9-10. haftadaki "kredinin tamamı" teklifini hesaplayarak almaz. Teklif geri çevrilince oyuna etkisi yoktur.

## Sonuç
<!-- tablo -->
### Pizzacı

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | deal | -817 | 3.0 | 0.0 | 39.5 | 88.1 | 72.0 |
| normal | cheese | -737 | 0.6 | 0.0 | 38.7 | 81.9 | 60.9 |
| normal | voids | -756 | 0.6 | 0.0 | 40.4 | 80.7 | 65.5 |
| uzman | deal | -881 | 2.8 | 0.0 | 37.1 | 87.6 | 71.1 |
| uzman | cheese | -795 | 0.7 | 0.0 | 41.0 | 83.3 | 61.6 |
| uzman | voids | -839 | 0.6 | 0.0 | 37.0 | 80.0 | 64.9 |

Onarım yolu (normal / uzman, %): deal → box.raise: 93.4 / 92.4 · deal → box.slim: 76.6 / 76.6 · deal → box.drop: 93.8 / 93.8 · cheese → vic.confront: 96.8 / 96.8 · cheese → vic.switch: 71.8 / 72.4 · voids → danny.talk: 91.6 / 91.8 · voids → danny.fire: 76.4 / 75.2

Oynama tarzı (normal / uzman, %): balanced: 83.3 / 82.9 · cutter: 65.3 / 66.2 · grower: 87.7 / 87.7 · people: 92.1 / 91.9

En iyi körlemesine plan: danny.fire, box.raise, vic.switch: 51.9 %

### Çamaşırhane

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | pipe | -594 | 1.9 | 0.0 | 25.6 | 89.4 | 71.8 |
| normal | coins | -626 | 1.7 | 0.0 | 31.5 | 89.1 | 75.3 |
| normal | hotel | -577 | 2.2 | 0.0 | 38.0 | 88.4 | 80.9 |
| uzman | pipe | -632 | 2.0 | 0.0 | 27.1 | 89.7 | 73.0 |
| uzman | coins | -670 | 1.9 | 0.0 | 31.9 | 87.7 | 75.2 |
| uzman | hotel | -644 | 2.2 | 0.0 | 34.5 | 85.0 | 78.5 |

Onarım yolu (normal / uzman, %): pipe → floor.dig: 95.8 / 95.6 · pipe → floor.liner: 86.4 / 87.2 · coins → gus.settle: 92.0 / 90.8 · coins → gus.locks: 86.2 / 84.6 · hotel → hotel.weight: 98.2 / 97.0 · hotel → hotel.cap: 91.4 / 87.8 · hotel → hotel.end: 77.4 / 73.4

Oynama tarzı (normal / uzman, %): balanced: 89.2 / 88.1 · cutter: 80.3 / 79.4 · grower: 79.2 / 77.1 · people: 87.3 / 85.9

En iyi körlemesine plan: floor.liner, gus.locks, hotel.weight: 56.5 %

### Kitapçı

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | order | -865 | 2.5 | 0.0 | 35.1 | 88.0 | 71.0 |
| normal | postage | -835 | 2.8 | 0.0 | 30.5 | 84.4 | 69.6 |
| normal | card | -903 | 2.1 | 0.0 | 31.1 | 88.5 | 67.8 |
| uzman | order | -922 | 3.0 | 0.0 | 35.8 | 88.0 | 70.9 |
| uzman | postage | -904 | 3.0 | 0.0 | 29.7 | 83.3 | 69.2 |
| uzman | card | -963 | 2.4 | 0.0 | 31.6 | 88.2 | 68.2 |

Onarım yolu (normal / uzman, %): order → janet.returns: 96.2 / 96.2 · order → janet.cancel: 95.6 / 94.6 · order → janet.switch: 71.4 / 69.6 · postage → post.slow: 91.8 / 90.2 · postage → post.charge: 95.2 / 94.4 · postage → post.collect: 61.2 / 59.0 · card → card.new: 88.4 / 87.2 · card → card.stop: 95.6 / 94.4

Oynama tarzı (normal / uzman, %): balanced: 86.5 / 85.9 · cutter: 73.1 / 72.1 · grower: 79.7 / 79.0 · people: 85.3 / 84.9

En iyi körlemesine plan: post.charge, card.stop, janet.cancel: 44.0 %

### Spor salonu

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | declined | -751 | 1.6 | 0.0 | 25.4 | 89.1 | 61.9 |
| normal | lease | -778 | 0.6 | 0.0 | 37.4 | 84.6 | 61.8 |
| normal | trainers | -715 | 0.7 | 0.0 | 28.4 | 88.2 | 61.5 |
| uzman | declined | -750 | 1.4 | 0.0 | 25.6 | 89.3 | 62.0 |
| uzman | lease | -808 | 0.6 | 0.0 | 33.8 | 82.2 | 57.4 |
| uzman | trainers | -746 | 0.8 | 0.0 | 25.6 | 86.2 | 58.1 |

Onarım yolu (normal / uzman, %): declined → payments.call: 95.0 / 94.2 · declined → payments.system: 81.6 / 80.2 · lease → sofia.return: 98.0 / 97.0 · lease → sofia.switch: 67.6 / 62.6 · trainers → trainers.fee: 95.4 / 94.4 · trainers → trainers.ban: 78.8 / 75.4

Oynama tarzı (normal / uzman, %): balanced: 87.1 / 85.3 · cutter: 66.6 / 64.4 · grower: 72.5 / 69.5 · people: 86.7 / 84.3

En iyi körlemesine plan: payments.call: 23.1 %

### Çiçekçi

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | weddings | -763 | 0.6 | 0.0 | 36.5 | 87.2 | 58.3 |
| normal | cold | -653 | 1.1 | 0.0 | 31.6 | 89.2 | 60.9 |
| normal | van | -764 | 0.3 | 0.0 | 28.1 | 83.0 | 51.4 |
| uzman | weddings | -788 | 0.7 | 0.0 | 35.1 | 86.7 | 58.1 |
| uzman | cold | -674 | 1.3 | 0.0 | 31.0 | 89.7 | 60.9 |
| uzman | van | -791 | 0.3 | 0.0 | 27.7 | 82.0 | 50.9 |

Onarım yolu (normal / uzman, %): weddings → grace.quote: 99.4 / 98.8 · weddings → grace.smaller: 80.8 / 80.4 · weddings → grace.stop: 84.2 / 83.2 · cold → cold.repair: 97.2 / 97.0 · cold → cold.seal: 86.6 / 85.8 · cold → cold.daily: 91.4 / 90.4 · van → jonah.talk: 95.6 / 95.2 · van → jonah.keys: 82.0 / 80.2 · van → jonah.courier: 74.6 / 74.2

Oynama tarzı (normal / uzman, %): balanced: 87.7 / 87.5 · cutter: 59.9 / 59.0 · grower: 81.2 / 81.3 · people: 91.3 / 90.4

En iyi körlemesine plan: cold.repair, grace.stop, jonah.talk: 56.7 %
<!-- /tablo -->
