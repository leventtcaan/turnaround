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
- Tablodaki 2.000 tohum ayar yaparken de kullanıldı. Bu yüzden ayarda hiç kullanılmamış 1.000 tohumla (500.001-501.000) ayrıca ölçüldü: ilk denemede 6 satır sınırı 0,2-1,4 puan aşıyordu; pahalı onarımlar zorlaştırıldıktan sonra 30 satırın 30'u hedefte. Tekrarı: `.build/release/balance --seeds 1000 --from 500000`.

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
| normal | deal | -817 | 2.9 | 0.0 | 39.5 | 88.2 | 71.7 |
| normal | cheese | -737 | 0.7 | 0.0 | 38.6 | 81.8 | 60.0 |
| normal | voids | -756 | 0.5 | 0.0 | 40.5 | 80.5 | 65.4 |
| uzman | deal | -881 | 2.6 | 0.0 | 37.0 | 87.6 | 70.7 |
| uzman | cheese | -795 | 0.8 | 0.0 | 40.9 | 83.3 | 61.2 |
| uzman | voids | -839 | 0.6 | 0.0 | 36.8 | 80.0 | 64.6 |

Onarım yolu (normal / uzman, %): deal → box.raise: 93.2 / 92.2 · deal → box.slim: 76.8 / 76.6 · deal → box.drop: 93.8 / 94.0 · cheese → vic.confront: 96.6 / 97.0 · cheese → vic.switch: 72.2 / 73.0 · voids → danny.talk: 91.6 / 91.6 · voids → danny.fire: 77.0 / 75.0

Oynama tarzı (normal / uzman, %): balanced: 83.5 / 82.9 · cutter: 65.5 / 65.9 · grower: 87.3 / 87.4 · people: 92.0 / 91.8

En iyi körlemesine plan: danny.fire, box.raise, vic.switch: 50.8 %

### Çamaşırhane

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | pipe | -594 | 1.9 | 0.0 | 26.3 | 88.2 | 70.5 |
| normal | coins | -626 | 1.4 | 0.0 | 32.0 | 88.8 | 74.5 |
| normal | hotel | -577 | 1.8 | 0.0 | 39.1 | 88.0 | 80.0 |
| uzman | pipe | -632 | 1.8 | 0.0 | 27.2 | 88.4 | 70.5 |
| uzman | coins | -670 | 1.7 | 0.0 | 31.8 | 86.5 | 73.3 |
| uzman | hotel | -644 | 1.9 | 0.0 | 34.5 | 83.8 | 76.7 |

Onarım yolu (normal / uzman, %): pipe → floor.dig: 94.2 / 93.6 · pipe → floor.liner: 87.4 / 87.6 · coins → gus.settle: 91.8 / 88.6 · coins → gus.locks: 87.4 / 85.0 · hotel → hotel.weight: 97.4 / 95.4 · hotel → hotel.cap: 91.6 / 88.2 · hotel → hotel.end: 76.4 / 71.4

Oynama tarzı (normal / uzman, %): balanced: 88.5 / 86.5 · cutter: 80.1 / 78.9 · grower: 78.6 / 75.4 · people: 87.1 / 83.8

En iyi körlemesine plan: floor.liner, gus.locks, hotel.weight: 57.3 %

### Kitapçı

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | order | -865 | 2.5 | 0.0 | 35.0 | 88.0 | 70.8 |
| normal | postage | -800 | 3.0 | 0.0 | 33.1 | 86.6 | 73.2 |
| normal | card | -868 | 2.6 | 0.0 | 33.9 | 90.9 ✗ | 71.6 |
| uzman | order | -922 | 3.0 | 0.0 | 35.7 | 87.9 | 70.4 |
| uzman | postage | -851 | 3.3 | 0.0 | 33.9 | 86.5 | 72.7 |
| uzman | card | -910 | 2.8 | 0.0 | 35.8 | 91.6 ✗ | 72.2 |

Onarım yolu (normal / uzman, %): order → janet.returns: 96.6 / 96.0 · order → janet.cancel: 95.6 / 94.6 · order → janet.switch: 71.4 / 69.8 · postage → post.slow: 93.4 / 94.0 · postage → post.charge: 95.8 / 95.6 · postage → post.collect: 65.0 / 64.8 · card → card.new: 91.2 / 92.2 · card → card.stop: 96.8 / 96.6

Oynama tarzı (normal / uzman, %): balanced: 88.4 / 88.1 · cutter: 75.3 / 75.4 · grower: 81.8 / 82.0 · people: 87.1 / 87.6

En iyi körlemesine plan: post.charge, card.stop, janet.cancel: 44.0 %

### Spor salonu

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | declined | -751 | 1.5 | 0.0 | 25.6 | 88.4 | 59.7 |
| normal | lease | -778 | 0.5 | 0.0 | 37.7 | 83.5 | 61.0 |
| normal | trainers | -715 | 0.6 | 0.0 | 28.6 | 88.2 | 61.1 |
| uzman | declined | -750 | 1.4 | 0.0 | 25.9 | 88.2 | 60.6 |
| uzman | lease | -808 | 0.5 | 0.0 | 34.3 | 81.5 | 57.1 |
| uzman | trainers | -746 | 0.7 | 0.0 | 26.1 | 86.0 | 57.3 |

Onarım yolu (normal / uzman, %): declined → payments.call: 95.6 / 94.4 · declined → payments.system: 79.2 / 79.2 · lease → sofia.return: 98.2 / 97.0 · lease → sofia.switch: 66.6 / 60.2 · trainers → trainers.fee: 95.8 / 94.2 · trainers → trainers.ban: 77.4 / 74.2

Oynama tarzı (normal / uzman, %): balanced: 86.9 / 84.7 · cutter: 66.0 / 63.7 · grower: 71.4 / 68.7 · people: 86.3 / 84.0

En iyi körlemesine plan: payments.call: 23.3 %

### Çiçekçi

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | weddings | -763 | 0.5 | 0.0 | 36.3 | 86.0 | 56.9 |
| normal | cold | -653 | 0.8 | 0.0 | 31.4 | 85.8 | 56.0 |
| normal | van | -764 | 0.2 | 0.0 | 28.1 | 81.2 | 49.4 |
| uzman | weddings | -788 | 0.6 | 0.0 | 35.0 | 85.6 | 56.4 |
| uzman | cold | -674 | 1.1 | 0.0 | 30.8 | 85.8 | 55.9 |
| uzman | van | -791 | 0.2 | 0.0 | 27.7 | 80.7 | 48.9 |

Onarım yolu (normal / uzman, %): weddings → grace.quote: 98.6 / 98.2 · weddings → grace.smaller: 76.8 / 77.0 · weddings → grace.stop: 83.6 / 83.4 · cold → cold.repair: 96.6 / 95.2 · cold → cold.seal: 77.2 / 78.2 · cold → cold.daily: 91.6 / 90.6 · van → jonah.talk: 94.8 / 94.0 · van → jonah.keys: 79.4 / 78.0 · van → jonah.courier: 75.0 / 74.6

Oynama tarzı (normal / uzman, %): balanced: 85.7 / 85.1 · cutter: 57.5 / 56.2 · grower: 78.4 / 78.7 · people: 89.3 / 88.5

En iyi körlemesine plan: cold.repair, grace.stop, jonah.talk: 54.6 %
<!-- /tablo -->
