# Busy and Broke / Dolu Dükkân Boş Kasa

Kod, depo ve uygulama kimliği eski çalışma adını taşır: `Turnaround`.

On haftada batan bir dükkânı kurtarma oyunu: paranın nereye kaçtığını bul, kanıtla, düzelt, bankaya öde. Beş dükkân, İngilizce ve Türkçe.

| Dosya | İçinde ne var |
|---|---|
| `TASARIM.md` | Oyunun kuralları, bağlayıcı tasarım |
| `GORUNUM.md` | Piyasadaki dükkân oyunlarının görünümü ve bizdeki karşılığı |
| `DENGE.md` | Kazanma oranları, ölçüm oyuncuları, sınırlar |
| `KOR-OYNANIS.md` | Oyunu ilk kez gören oyuncuların notları |
| `Motor/Sources/TurnaroundEngine` | Kurallar (`Core`), dükkânlar (`Shops`), sayılar (`Numbers/*.json`), metinler (`Strings`) |
| `Motor/Sources/TurnaroundUI` | Ekranlar, satın alma, kayıt; çizimler `Art/` (bölen betik `Uygulama/Araclar/sanat_kes.py`) |
| `magaza` | Ad önerisi (`AD.md`), mağaza metinleri, yaş, gizlilik ve inceleme taslakları; sınama `python3 magaza/test_metin.py` |
| `Uygulama` | iPhone projesi, StoreKit test dosyası |

## Çizimler
Sahneler, karakterler ve simge, OpenAI Codex'in görsel üretme aracıyla, proje sahibinin ChatGPT hesabıyla yalnız bu oyun için yazılmış tariflerden üretildi (28 Aralık 2026); dışarıdan hiçbir görsel verilmedi, öteki dükkânlara üslup örneği olarak yalnız aynı araçla üretilen pizzacı çizimleri gösterildi, sonra betikle kesildi ve tek tek bakılarak elendi.

## Çalıştırma
`Motor` klasöründe, önce `export DEVELOPER_DIR=/Applications/Xcode-26.app/Contents/Developer`:

- Testler: `swift test --parallel`
- Denge: `swift build -c release --product balance`, sonra `.build/release/balance --seeds 2000`
- Metinle oyna: `swift run play new oyun.game pizza 1 normal tr`, sonra `swift run play oyun.game`
- Ekran resimleri (cihazsız): `mkdir -p cikti && swift run shots cikti pizza tr`

Uygulama: `Uygulama/Turnaround.xcodeproj` dosyasını Xcode'da aç, `Turnaround` şemasını çalıştır. Projeyi yeniden üretmek için `python3 Uygulama/Araclar/proje_uret.py`.

## GitHub'da
`.github/workflows/ci.yml`: her gönderimde ucuz dosya denetimi (Linux). `Motor/` ya da `Uygulama/` değişince macOS'ta testler, imzasız yayın derlemesi, paket ve simge denetimi; derleme 7 gün saklanır. Bir macOS çalışması 4-5 dakika sürer ve kotadan on katı düşer, bu yüzden küçük değişiklikleri biriktirip gönder.

`gallery.yml`: `resim/<ad>` dalı gönderilince bütün ekranları simülatörsüz çizer (1-2 dakika). `screens.yml`: `ekran/<dükkân>-<en|tr|large>` dalı gönderilince dükkânları simülatörde baştan sona oynar.

## Yayından önce eksik
- Yeni görünümle GitHub'da baştan sona oynandı (iPhone 17 Pro Max): spor salonu ve çiçekçi İngilizce, kitapçı Türkçe. Çamaşırhane İngilizce ve Türkçe oynandı ama eski görünümle. Pizzacı eski görünümle, iPhone SE'de oynandı.
- En büyük yazı boyunda baştan sona oynanış henüz bitmedi; bulunan kusurlar düzeltildi, düzeltme derlenip görülmedi.
- Gerçek telefonda hiç çalıştırılmadı.
- Mağaza için ham ekranlar (1320x2868) depoda durmaz: `ekran/pizza_storeen-pizza_storetr` dalı çeker, `raw-pizza-storeen` ve `raw-pizza-storetr` olarak saklanır.
- Satın alma ve sesli okuyucu (VoiceOver, kulakla) cihazda denenmedi.
- Simge bu Mac'te derlenemiyor (iOS bileşeni yok), GitHub'da derlendiği görüldü (28 Aralık 2026).
- Ad seçildi (28 Aralık 2026) ama App Store Connect'te henüz alınmadı; App Store kaydı ve `dev.leventtcaan.turnaround` kimliği henüz alınmadı.
