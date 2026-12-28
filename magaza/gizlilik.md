# Gizlilik cevap taslağı

**App Privacy: "Data Not Collected".** Kodla karşılaştırıldı (28 Aralık 2026):
- Ağ isteği yazan kod yok; tek bağlantı Apple'ın StoreKit'i (fiyat, satın alma, geri yükleme).
- Üçüncü taraf paket, analiz, reklam ve izleme yok.
- Kayıt cihazdaki tek dosyada: `Application Support/turnaround.json`.
- `PrivacyInfo.xcprivacy` boş ve doğru: gerekçe isteyen API (UserDefaults, dosya tarihi, disk alanı, açık kalma süresi) kaynak kodda aranıp bulunmadı.
- Şifreleme: `ITSAppUsesNonExemptEncryption` = hayır.

## Politika bağlantısı
App Store kuralı 5.1.1(i), gizlilik politikası bağlantısını hem App Store Connect'te hem uygulamanın içinde istiyor. Ayarlar'da "Privacy policy" ve "Support" düğmeleri var; adresler dile göre `Motor/Sources/TurnaroundEngine/Strings/ui.txt` içinde (`ui.link.*.url`). Düğmeler sayfayı Safari'de açar; uygulama kendisi istek yollamaz.
