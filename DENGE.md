# Denge

Kurtarma oranı: 2.000 tohumda, oyuncu 10. haftanın sonunda bankanın istediğini ödeyebildi mi? Aynı tohum her oyuncu için aynı şansı verir.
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
- Tablodaki 2.000 tohum ayar yaparken de kullanıldı; bu tabloda 30 satırın 30'u hedefte. Ayar bittikten sonra hiç kullanılmamış 2.000 tohumla (12.000.000'dan başlayarak) bir kez ölçüldü: 30 satırın 30'u hedefte. Sonra ayar yapılmadı. Tekrarı: `.build/release/balance --seeds 2000 --from 12000000`.
- **12 haftadan 10'a (28 Aralık):** hafta sayısı, banka günleri (4, 7, 10) ve kart aralıkları artık veri dosyasında. Hedefler ve ölçüm oyuncuları değişmedi; yalnız açılış kasası arttı (dükkâna göre 430-1.080 $). 12 haftalık sürümde görülmemiş tohumlarda 27/30 tutuyordu ve spor salonu alt sınırın dibindeydi.

### Oyuncularda sonradan değişenler
Hedefi tutturmak için değil, bağımsız inceleme gerçekçi bulmadığı için:
- Hiçbir oyuncu henüz açılmamış kaçağın gizli değerlerini okumuyor; "belli değil" yazan seçeneğin iki sonucunu ortalıyor.
- "Sonra belli olacak" seçeneklerine sabit bir bedel biçiliyor.
- Dedektif ilk hafta değişiklik yapmıyor (uygulama da ilk oyunda buna izin vermiyor) ve söz vermenin bedelini bilmiyor. Bu, onun oranını %80'lerden %50-80 aralığına indirdi.
- Seçeneklerde yazan "müşteri eksilir" uyarısı yalnız insan oyuncu içindir; ölçüm oyuncuları etkileri zaten doğrudan okuyordu.
- İkinci kaçak 6-7. haftada başlar; ilk kaçağı erken kapatana daha erken, en erken 5. haftada gelir. Bu, ölçüm değil oyun değişikliğidir (kör oyuncular 4-5. haftayı boş buldu).
- Hiçbir oyuncu 8-9. haftadaki "kredinin tamamı" teklifini hesaplayarak almaz. Teklif geri çevrilince oyuna etkisi yoktur.
- Teşhis koymadan onarım pahalandı (28 Aralık sabahı): sağlam şeyi onaran ek ücret öder, kanıtsız işten çıkarma ya da sözleşme bozma davası büyüdü. Bu oyun değişikliği yalnız körlemesine oynayanı etkiler; ölçüm oyuncularına dokunulmadı.

### Teşhissiz kazanılır mı?
En iyi sabit plan üç kaçağı da sırayla onarıp hiçbir şeye bakmayan plandır. Oranı her dükkânın tablosunun altında yazar. Önce ve sonra (%, normal, bütün nedenler):

| Dükkân | Önce | Sonra | Nedeni bilen |
|---|---|---|---|
| Pizzacı | 50 | 37 | 76-83 |
| Çamaşırhane | 57 | 41 | 83-89 |
| Kitapçı | 41 | 47 | 85-89 |
| Spor salonu | 21 | 26 | 82-89 |
| Çiçekçi | 56 | 43 | 82-87 |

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
| normal | deal | -817 | 3.5 | 0.0 | 39.0 | 83.2 | 70.9 |
| normal | cheese | -737 | 0.6 | 0.0 | 43.8 | 78.4 | 60.6 |
| normal | voids | -756 | 0.7 | 0.0 | 42.1 | 77.8 | 66.4 |
| uzman | deal | -881 | 3.5 | 0.0 | 36.2 | 81.9 | 70.1 |
| uzman | cheese | -795 | 0.9 | 0.0 | 44.0 | 79.2 | 61.0 |
| uzman | voids | -839 | 0.7 | 0.0 | 38.0 | 76.2 | 61.5 |

Onarım yolu (normal / uzman, %): deal → box.raise: 90.2 / 89.8 · deal → box.slim: 67.4 / 65.8 · deal → box.drop: 92.4 / 92.0 · cheese → vic.confront: 97.6 / 97.4 · cheese → vic.switch: 67.0 / 66.4 · voids → danny.talk: 92.0 / 91.4 · voids → danny.fire: 69.2 / 67.4

Oynama tarzı (normal / uzman, %): balanced: 80.9 / 79.8 · cutter: 70.4 / 70.7 · grower: 89.3 / 88.7 · people: 88.9 / 88.7

En iyi körlemesine plan: box.raise: 37.1 %

### Çamaşırhane

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | pipe | -594 | 1.9 | 0.0 | 28.6 | 87.0 | 67.4 |
| normal | coins | -626 | 1.0 | 0.0 | 34.4 | 89.3 | 71.2 |
| normal | hotel | -577 | 1.9 | 0.0 | 42.7 | 86.2 | 74.7 |
| uzman | pipe | -632 | 2.5 | 0.0 | 29.3 | 87.0 | 68.4 |
| uzman | coins | -670 | 0.9 | 0.0 | 34.6 | 87.1 | 70.3 |
| uzman | hotel | -644 | 1.6 | 0.0 | 39.1 | 83.3 | 71.2 |

Onarım yolu (normal / uzman, %): pipe → floor.dig: 93.4 / 94.0 · pipe → floor.liner: 88.8 / 88.4 · coins → gus.settle: 90.2 / 88.0 · coins → gus.locks: 92.4 / 88.6 · hotel → hotel.weight: 97.8 / 94.8 · hotel → hotel.cap: 93.8 / 90.6 · hotel → hotel.end: 70.0 / 65.4

Oynama tarzı (normal / uzman, %): balanced: 89.2 / 87.0 · cutter: 81.1 / 80.3 · grower: 79.7 / 77.1 · people: 84.5 / 83.0

En iyi körlemesine plan: gus.locks, floor.liner, hotel.weight: 41.2 %

### Kitapçı

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | order | -865 | 2.4 | 0.0 | 35.2 | 87.8 | 67.7 |
| normal | postage | -800 | 4.3 | 0.0 | 30.9 | 86.2 | 68.7 |
| normal | card | -868 | 3.5 | 0.0 | 29.9 | 88.5 | 65.7 |
| uzman | order | -922 | 3.0 | 0.0 | 34.8 | 87.1 | 67.2 |
| uzman | postage | -851 | 4.3 | 0.0 | 31.0 | 85.1 | 68.5 |
| uzman | card | -910 | 3.7 | 0.0 | 29.9 | 88.2 | 66.4 |

Onarım yolu (normal / uzman, %): order → janet.returns: 96.0 / 95.6 · order → janet.cancel: 95.0 / 93.4 · order → janet.switch: 70.2 / 68.6 · postage → post.slow: 94.4 / 92.4 · postage → post.charge: 95.8 / 95.4 · postage → post.collect: 64.2 / 65.0 · card → card.new: 90.8 / 90.2 · card → card.stop: 95.2 / 94.4

Oynama tarzı (normal / uzman, %): balanced: 87.1 / 86.5 · cutter: 70.3 / 69.7 · grower: 81.4 / 80.8 · people: 85.7 / 85.3

En iyi körlemesine plan: post.charge, janet.cancel, card.stop: 46.7 %

### Spor salonu

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | declined | -751 | 1.4 | 0.0 | 27.9 | 88.1 | 60.5 |
| normal | lease | -778 | 0.5 | 0.0 | 40.9 | 84.0 | 59.1 |
| normal | trainers | -715 | 0.5 | 0.0 | 30.4 | 88.5 | 61.0 |
| uzman | declined | -750 | 1.4 | 0.0 | 29.0 | 88.5 | 61.5 |
| uzman | lease | -808 | 0.4 | 0.0 | 37.9 | 82.4 | 57.6 |
| uzman | trainers | -746 | 0.6 | 0.0 | 28.9 | 86.5 | 59.0 |

Onarım yolu (normal / uzman, %): declined → payments.call: 95.6 / 96.0 · declined → payments.system: 77.6 / 78.0 · lease → sofia.return: 98.4 / 97.8 · lease → sofia.switch: 66.4 / 61.0 · trainers → trainers.fee: 96.2 / 95.0 · trainers → trainers.ban: 76.8 / 74.4

Oynama tarzı (normal / uzman, %): balanced: 86.7 / 85.7 · cutter: 66.6 / 64.8 · grower: 63.6 / 62.6 · people: 85.9 / 84.1

En iyi körlemesine plan: payments.call: 25.8 %

### Çiçekçi

| Zorluk | Neden | İlk hafta $ | Rastgele | Açgözlü | Temkinli | Nedeni bilen | Dedektif |
|---|---|---|---|---|---|---|---|
| normal | weddings | -763 | 0.7 | 0.0 | 38.0 | 85.5 | 54.8 |
| normal | cold | -653 | 0.7 | 0.0 | 33.4 | 85.1 | 52.0 |
| normal | van | -764 | 0.2 | 0.0 | 30.9 | 81.9 | 48.8 |
| uzman | weddings | -788 | 0.7 | 0.0 | 38.5 | 87.0 | 56.7 |
| uzman | cold | -674 | 0.8 | 0.0 | 35.2 | 86.5 | 54.0 |
| uzman | van | -791 | 0.3 | 0.0 | 32.1 | 82.8 | 48.9 |

Onarım yolu (normal / uzman, %): weddings → grace.quote: 98.4 / 98.8 · weddings → grace.smaller: 80.6 / 81.6 · weddings → grace.stop: 84.4 / 86.4 · cold → cold.repair: 95.6 / 96.8 · cold → cold.seal: 79.8 / 81.4 · cold → cold.daily: 91.8 / 93.0 · van → jonah.talk: 93.4 / 93.8 · van → jonah.keys: 82.8 / 84.2 · van → jonah.courier: 76.6 / 78.2

Oynama tarzı (normal / uzman, %): balanced: 86.2 / 87.3 · cutter: 55.4 / 56.7 · grower: 80.3 / 81.1 · people: 89.1 / 89.1

En iyi körlemesine plan: cold.repair, grace.smaller, jonah.talk: 43.3 %
<!-- /tablo -->
