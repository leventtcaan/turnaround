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
- Tablodaki 2.000 tohum ayar yaparken de kullanıldı; bu tabloda 30 satırın 30'u hedefte. Ayar bittikten sonra hiç kullanılmamış 2.000 tohumla (5.000.000'dan başlayarak) bir kez ölçüldü: 30 satırın 28'i hedefte. Dışarıda kalan ikisi spor salonu uzman turunda temkinli oyuncu, ikisi de %24,9 (sınır %25; ölçüm hatası ±1,9). Sonra ayar yapılmadı. Başka bir kümede (1.700.000) spor salonunda nedeni bilen oyuncu %90,2-91,3 ile üst sınırı az geçti; o kümeye bakıp kitapçıyı ayarladığım için artık bağımsız sayılmaz. Tekrarı: `.build/release/balance --seeds 2000 --from 5000000`.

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
| Pizzacı | 50 | 35 | 80-87 |
| Çamaşırhane | 57 | 44 | 86-88 |
| Kitapçı | 41 | 42 | 85-87 |
| Spor salonu | 21 | 21 | 84-89 |
| Çiçekçi | 56 | 47 | 84-87 |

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
| normal | deal | -817 | 1.8 | 0.0 | 39.0 | 86.8 | 68.6 |
| normal | cheese | -737 | 0.6 | 0.0 | 37.6 | 80.3 | 56.4 |
| normal | voids | -756 | 0.3 | 0.0 | 38.1 | 79.5 | 60.0 |
| uzman | deal | -881 | 1.8 | 0.0 | 36.0 | 86.2 | 67.8 |
| uzman | cheese | -795 | 0.6 | 0.0 | 39.7 | 81.3 | 57.6 |
| uzman | voids | -839 | 0.4 | 0.0 | 35.2 | 78.8 | 59.4 |

Onarım yolu (normal / uzman, %): deal → box.raise: 94.2 / 94.0 · deal → box.slim: 74.4 / 72.0 · deal → box.drop: 91.2 / 91.8 · cheese → vic.confront: 97.0 / 97.6 · cheese → vic.switch: 67.6 / 68.6 · voids → danny.talk: 92.0 / 92.2 · voids → danny.fire: 73.8 / 71.6

Oynama tarzı (normal / uzman, %): balanced: 82.7 / 83.0 · cutter: 62.9 / 65.2 · grower: 85.5 / 85.4 · people: 92.1 / 92.0

En iyi körlemesine plan: danny.fire, box.raise, vic.switch: 34.8 %

### Çamaşırhane

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | pipe | -594 | 1.1 | 0.0 | 26.9 | 87.9 | 72.1 |
| normal | coins | -626 | 0.7 | 0.0 | 31.6 | 87.8 | 74.8 |
| normal | hotel | -577 | 0.9 | 0.0 | 37.5 | 86.2 | 78.6 |
| uzman | pipe | -632 | 1.1 | 0.0 | 27.1 | 87.3 | 72.5 |
| uzman | coins | -670 | 0.8 | 0.0 | 29.9 | 85.0 | 72.8 |
| uzman | hotel | -644 | 0.9 | 0.0 | 33.2 | 82.2 | 75.2 |

Onarım yolu (normal / uzman, %): pipe → floor.dig: 94.0 / 94.0 · pipe → floor.liner: 88.2 / 88.0 · coins → gus.settle: 92.8 / 89.8 · coins → gus.locks: 87.2 / 83.8 · hotel → hotel.weight: 97.2 / 95.8 · hotel → hotel.cap: 90.8 / 87.4 · hotel → hotel.end: 75.6 / 69.2

Oynama tarzı (normal / uzman, %): balanced: 86.9 / 84.7 · cutter: 80.6 / 79.1 · grower: 74.5 / 71.7 · people: 83.7 / 81.6

En iyi körlemesine plan: gus.locks, floor.liner, hotel.weight: 44.2 %

### Kitapçı

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | order | -865 | 2.1 | 0.0 | 32.0 | 85.9 | 68.0 |
| normal | postage | -800 | 2.8 | 0.0 | 29.9 | 85.3 | 70.5 |
| normal | card | -868 | 1.8 | 0.0 | 27.4 | 87.4 | 66.5 |
| uzman | order | -922 | 2.2 | 0.0 | 32.7 | 85.2 | 68.1 |
| uzman | postage | -851 | 3.0 | 0.0 | 31.1 | 85.1 | 70.4 |
| uzman | card | -910 | 2.1 | 0.0 | 29.1 | 88.0 | 68.2 |

Onarım yolu (normal / uzman, %): order → janet.returns: 95.8 / 94.8 · order → janet.cancel: 94.2 / 94.0 · order → janet.switch: 64.8 / 64.0 · postage → post.slow: 92.2 / 91.8 · postage → post.charge: 95.6 / 96.0 · postage → post.collect: 62.2 / 63.2 · card → card.new: 89.4 / 88.4 · card → card.stop: 94.2 / 94.4

Oynama tarzı (normal / uzman, %): balanced: 85.2 / 85.0 · cutter: 70.8 / 72.3 · grower: 80.1 / 80.5 · people: 83.6 / 83.9

En iyi körlemesine plan: post.charge, card.stop, janet.cancel: 41.5 %

### Spor salonu

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | declined | -751 | 1.4 | 0.0 | 25.8 | 88.8 | 60.1 |
| normal | lease | -778 | 0.5 | 0.0 | 39.0 | 84.2 | 60.9 |
| normal | trainers | -715 | 0.6 | 0.0 | 28.6 | 89.2 | 60.1 |
| uzman | declined | -750 | 1.2 | 0.0 | 25.6 | 88.0 | 59.2 |
| uzman | lease | -808 | 0.5 | 0.0 | 33.5 | 81.5 | 56.0 |
| uzman | trainers | -746 | 0.6 | 0.0 | 25.4 | 86.1 | 56.0 |

Onarım yolu (normal / uzman, %): declined → payments.call: 96.6 / 95.4 · declined → payments.system: 79.6 / 75.8 · lease → sofia.return: 98.2 / 97.6 · lease → sofia.switch: 66.8 / 60.6 · trainers → trainers.fee: 97.2 / 95.8 · trainers → trainers.ban: 75.8 / 72.8

Oynama tarzı (normal / uzman, %): balanced: 87.5 / 84.7 · cutter: 66.6 / 63.9 · grower: 70.7 / 67.5 · people: 86.5 / 83.4

En iyi körlemesine plan: payments.call: 20.8 %

### Çiçekçi

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | weddings | -763 | 0.3 | 0.0 | 38.4 | 86.1 | 59.1 |
| normal | cold | -653 | 0.8 | 0.0 | 33.9 | 86.6 | 57.8 |
| normal | van | -764 | 0.1 | 0.0 | 30.8 | 84.2 | 51.6 |
| uzman | weddings | -788 | 0.4 | 0.0 | 39.0 | 86.5 | 60.4 |
| uzman | cold | -674 | 0.9 | 0.0 | 35.4 | 88.2 | 58.8 |
| uzman | van | -791 | 0.2 | 0.0 | 32.9 | 84.0 | 52.5 |

Onarım yolu (normal / uzman, %): weddings → grace.quote: 99.0 / 99.0 · weddings → grace.smaller: 79.8 / 80.6 · weddings → grace.stop: 84.2 / 85.8 · cold → cold.repair: 97.4 / 97.2 · cold → cold.seal: 80.8 / 81.8 · cold → cold.daily: 90.8 / 91.2 · van → jonah.talk: 95.8 / 96.0 · van → jonah.keys: 81.4 / 82.4 · van → jonah.courier: 78.0 / 78.6

Oynama tarzı (normal / uzman, %): balanced: 87.7 / 88.1 · cutter: 62.7 / 63.7 · grower: 80.4 / 81.1 · people: 91.1 / 90.9

En iyi körlemesine plan: cold.repair, grace.smaller, jonah.talk: 46.7 %
<!-- /tablo -->
