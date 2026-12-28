# Turnaround (çalışma adı)

On haftada batan bir dükkânı kurtarma oyunu: paranın nereye kaçtığını bul, kanıtla, düzelt, bankaya öde. Beş dükkân, İngilizce ve Türkçe.

| Dosya | İçinde ne var |
|---|---|
| `TASARIM.md` | Oyunun kuralları, bağlayıcı tasarım |
| `DENGE.md` | Kazanma oranları, ölçüm oyuncuları, sınırlar |
| `KOR-OYNANIS.md` | Oyunu ilk kez gören oyuncuların notları |
| `Motor/Sources/TurnaroundEngine` | Kurallar (`Core`), dükkânlar (`Shops`), sayılar (`Numbers/*.json`), metinler (`Strings`) |
| `Motor/Sources/TurnaroundUI` | Ekranlar, satın alma, kayıt |
| `Uygulama` | iPhone projesi, StoreKit test dosyası |

## Çalıştırma
`Motor` klasöründe, önce `export DEVELOPER_DIR=/Applications/Xcode-26.app/Contents/Developer`:

- Testler: `swift test --parallel`
- Denge: `swift build -c release --product balance`, sonra `.build/release/balance --seeds 2000`
- Metinle oyna: `swift run play new oyun.game pizza 1 normal tr`, sonra `swift run play oyun.game`
- Ekran resimleri (cihazsız): `mkdir -p cikti && swift run shots cikti pizza tr`

Uygulama: `Uygulama/Turnaround.xcodeproj` dosyasını Xcode'da aç, `Turnaround` şemasını çalıştır. Projeyi yeniden üretmek için `python3 Uygulama/Araclar/proje_uret.py`.

## Yayından önce eksik
- Simülatörde (iPhone SE, iOS 18.1) bir dükkân baştan sona oynandı; gerçek telefonda hiç çalıştırılmadı. Beş dükkânın ekranı: `goruntuler/`.
- Simülatör derlemesinde uygulama ikonu yoktu (bu Mac ikon kataloğunu derleyemedi). Satın alma ve sesli okuyucu (VoiceOver, kulakla) denenmedi.
- Satın alma ve VoiceOver cihazda denenmedi.
- Simge adımı bu Mac'te derlenemedi (iOS bileşeni yok); derleme simge olmadan sınandı.
- Oyunun adı, App Store kaydı ve `dev.leventtcaan.turnaround` kimliği henüz alınmadı.
