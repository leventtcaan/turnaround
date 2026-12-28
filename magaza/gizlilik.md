# Gizlilik cevap taslağı

**App Privacy: "Data Not Collected".** Kodla karşılaştırıldı (28 Aralık 2026):
- Ağ isteği yazan kod yok; tek bağlantı Apple'ın StoreKit'i (fiyat, satın alma, geri yükleme).
- Üçüncü taraf paket, analiz, reklam ve izleme yok.
- Kayıt cihazdaki tek dosyada: `Application Support/turnaround.json`.
- `PrivacyInfo.xcprivacy` boş ve doğru: gerekçe isteyen API (UserDefaults, dosya tarihi, disk alanı, açık kalma süresi) kaynak kodda aranıp bulunmadı.
- Şifreleme: `ITSAppUsesNonExemptEncryption` = hayır.

## Göndermeden önce şart
App Store kuralı 5.1.1(i), gizlilik politikası bağlantısını hem App Store Connect'te hem **uygulamanın içinde** istiyor. Oyunun Ayarlar sayfasında bugün yalnız bir cümle var, bağlantı yok. Destek adresi de gerekiyor. Sayfalar yayımlanıp adresleri belli olunca Ayarlar'a iki düğme eklenmeli.
