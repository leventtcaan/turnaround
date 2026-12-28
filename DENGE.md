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
- Tablodaki 2.000 tohum ayar yaparken de kullanıldı; bu tabloda 30 satırın 30'u hedefte. Son ayardan sonra ayarda kullanılmayan 1.000 tohumla (900.001-901.000) yeniden ölçüldü: 30 satırın 29'u hedefte, spor salonu/antrenörler/normal satırında nedeni bilen %90,2 (sınırın 0,2 puan üstünde, ölçüm hatası ±1). Tekrarı: `.build/release/balance --seeds 1000 --from 900000`.

### Oyuncularda sonradan değişenler
Hedefi tutturmak için değil, bağımsız inceleme gerçekçi bulmadığı için:
- Hiçbir oyuncu henüz açılmamış kaçağın gizli değerlerini okumuyor; "belli değil" yazan seçeneğin iki sonucunu ortalıyor.
- "Sonra belli olacak" seçeneklerine sabit bir bedel biçiliyor.
- Dedektif ilk hafta değişiklik yapmıyor (uygulama da ilk oyunda buna izin vermiyor) ve söz vermenin bedelini bilmiyor. Bu, onun oranını %80'lerden %50-80 aralığına indirdi.
- Seçeneklerde yazan "müşteri eksilir" uyarısı yalnız insan oyuncu içindir; ölçüm oyuncuları etkileri zaten doğrudan okuyordu.
- Hiçbir oyuncu 9-10. haftadaki "kredinin tamamı" teklifini hesaplayarak almaz. Teklif geri çevrilince oyuna etkisi yoktur.

## Sonuç
<!-- tablo -->
### Pizzacı

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | deal | -817 | 2.2 | 0.0 | 39.2 | 88.0 | 71.0 |
| normal | cheese | -737 | 0.5 | 0.0 | 38.1 | 81.5 | 59.0 |
| normal | voids | -756 | 0.6 | 0.0 | 39.8 | 80.4 | 64.2 |
| uzman | deal | -881 | 2.8 | 0.0 | 36.9 | 87.7 | 70.0 |
| uzman | cheese | -795 | 0.7 | 0.0 | 40.7 | 83.2 | 59.9 |
| uzman | voids | -839 | 0.5 | 0.0 | 36.5 | 79.8 | 63.6 |

Onarım yolu (normal / uzman, %): deal → box.raise: 93.0 / 92.8 · deal → box.slim: 76.6 / 76.8 · deal → box.drop: 93.4 / 93.6 · cheese → vic.confront: 96.2 / 96.6 · cheese → vic.switch: 71.0 / 73.0 · voids → danny.talk: 91.4 / 91.8 · voids → danny.fire: 77.6 / 75.8

Oynama tarzı (normal / uzman, %): balanced: 83.7 / 83.4 · cutter: 64.1 / 65.1 · grower: 86.7 / 86.7 · people: 91.7 / 91.5

En iyi körlemesine plan: danny.fire, box.raise, vic.switch: 50.2 %

### Çamaşırhane

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | pipe | -594 | 2.0 | 0.0 | 26.9 | 88.8 | 70.9 |
| normal | coins | -626 | 1.1 | 0.0 | 32.1 | 88.5 | 75.0 |
| normal | hotel | -577 | 2.1 | 0.0 | 38.4 | 87.8 | 80.5 |
| uzman | pipe | -632 | 1.8 | 0.0 | 26.1 | 87.7 | 69.5 |
| uzman | coins | -670 | 1.4 | 0.0 | 30.1 | 85.9 | 72.5 |
| uzman | hotel | -644 | 1.8 | 0.0 | 32.3 | 83.3 | 75.8 |

Onarım yolu (normal / uzman, %): pipe → floor.dig: 93.8 / 92.4 · pipe → floor.liner: 88.0 / 87.0 · coins → gus.settle: 92.2 / 88.0 · coins → gus.locks: 87.0 / 83.2 · hotel → hotel.weight: 97.8 / 95.6 · hotel → hotel.cap: 92.4 / 88.0 · hotel → hotel.end: 78.0 / 69.6

Oynama tarzı (normal / uzman, %): balanced: 88.9 / 85.9 · cutter: 79.1 / 77.5 · grower: 78.5 / 74.0 · people: 86.7 / 83.6

En iyi körlemesine plan: floor.liner, gus.locks, hotel.weight: 57.5 %

### Kitapçı

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | order | -865 | 2.2 | 0.0 | 32.5 | 87.8 | 69.3 |
| normal | postage | -800 | 3.0 | 0.0 | 31.8 | 85.0 | 71.2 |
| normal | card | -868 | 1.9 | 0.0 | 28.9 | 89.2 | 67.8 |
| uzman | order | -922 | 2.6 | 0.0 | 33.5 | 87.3 | 68.5 |
| uzman | postage | -851 | 3.1 | 0.0 | 33.0 | 85.4 | 71.2 |
| uzman | card | -910 | 2.2 | 0.0 | 30.9 | 89.9 | 68.2 |

Onarım yolu (normal / uzman, %): order → janet.returns: 95.8 / 95.6 · order → janet.cancel: 94.8 / 94.4 · order → janet.switch: 69.4 / 68.2 · postage → post.slow: 92.6 / 92.6 · postage → post.charge: 96.2 / 95.8 · postage → post.collect: 64.4 / 63.2 · card → card.new: 89.4 / 89.8 · card → card.stop: 95.2 / 95.4

Oynama tarzı (normal / uzman, %): balanced: 86.6 / 86.9 · cutter: 72.1 / 72.9 · grower: 80.2 / 80.2 · people: 85.7 / 85.7

En iyi körlemesine plan: post.charge, card.stop, janet.cancel: 41.2 %

### Spor salonu

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | declined | -751 | 1.3 | 0.0 | 25.4 | 89.0 | 60.8 |
| normal | lease | -778 | 0.5 | 0.0 | 38.4 | 85.0 | 61.8 |
| normal | trainers | -715 | 0.6 | 0.0 | 29.3 | 89.5 | 62.4 |
| uzman | declined | -750 | 1.4 | 0.0 | 26.8 | 89.0 | 61.0 |
| uzman | lease | -808 | 0.6 | 0.0 | 34.9 | 82.2 | 57.5 |
| uzman | trainers | -746 | 0.8 | 0.0 | 26.6 | 87.0 | 58.6 |

Onarım yolu (normal / uzman, %): declined → payments.call: 96.6 / 95.4 · declined → payments.system: 80.6 / 80.0 · lease → sofia.return: 98.4 / 97.8 · lease → sofia.switch: 67.2 / 63.0 · trainers → trainers.fee: 96.6 / 95.4 · trainers → trainers.ban: 78.8 / 76.2

Oynama tarzı (normal / uzman, %): balanced: 87.9 / 86.1 · cutter: 67.7 / 65.5 · grower: 73.6 / 70.5 · people: 86.9 / 84.8

En iyi körlemesine plan: payments.call: 24.6 %

### Çiçekçi

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | weddings | -763 | 0.3 | 0.0 | 33.6 | 86.2 | 56.0 |
| normal | cold | -653 | 0.5 | 0.0 | 27.7 | 86.0 | 55.2 |
| normal | van | -764 | 0.1 | 0.0 | 25.9 | 81.7 | 49.0 |
| uzman | weddings | -788 | 0.5 | 0.0 | 35.4 | 86.2 | 57.8 |
| uzman | cold | -674 | 0.8 | 0.0 | 30.1 | 87.5 | 57.3 |
| uzman | van | -791 | 0.2 | 0.0 | 27.0 | 82.9 | 49.9 |

Onarım yolu (normal / uzman, %): weddings → grace.quote: 99.0 / 98.8 · weddings → grace.smaller: 78.2 / 78.8 · weddings → grace.stop: 84.6 / 86.4 · cold → cold.repair: 97.0 / 96.8 · cold → cold.seal: 77.2 / 80.0 · cold → cold.daily: 91.8 / 92.4 · van → jonah.talk: 94.6 / 95.0 · van → jonah.keys: 77.8 / 79.4 · van → jonah.courier: 76.2 / 78.6

Oynama tarzı (normal / uzman, %): balanced: 85.9 / 86.9 · cutter: 58.7 / 59.5 · grower: 77.0 / 79.5 · people: 89.6 / 89.5

En iyi körlemesine plan: cold.repair, grace.stop, jonah.talk: 53.3 %
<!-- /tablo -->
