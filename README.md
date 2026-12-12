# Mini Katalog Uygulaması (`mini_katalog_app`)

Flutter ve Dart kullanılarak geliştirilmiş; REST API üzerinden ürün verisi çeken, yerel depolama (`SharedPreferences`) ile favori, sepet, sipariş geçmişi ve kullanıcı hesabı/puan verilerini saklayan çok ekranlı bir mobil katalog uygulamasıdır.

## Özellikler

- **REST API Entegrasyonu:** `http` paketi ile `WantAPI`, `DummyJSON` ve `Fake Store API` kaynaklarından asenkron veri çekme ve bağlantı/zaman aşımı durumlarında yedek (`fallback`) veri desteği.
- **Türkçe Yerelleştirme ve Akıllı Arama:** Kategori, açıklama, kargo/garanti/stok bilgileri ve kullanıcı yorumlarının Türkçeleştirilmesi; Türkçe karakter duyarsız ve eş anlamlı (`rimel` ↔ `maskara` vb.) arama.
- **Vitrin, İndirim ve Öneriler:** İndirimli fırsat ürünleri, önerilen ürünler şeridi, indirim yüzdesi rozeti, üstü çizili orijinal fiyat ve yıldız ortalaması gösterimi.
- **Sayfa Geçişleri (`Navigator.push` / `pop`):** Katalog, Favoriler, Sepet ve Hesabım sekmeleri ile `MaterialPageRoute` üzerinden açılan ayrı ürün detay sayfası (`ProductDetailPage`).
- **Local Storage, Premium İndirim ve Sipariş Geçmişi:** `shared_preferences` ile favoriler, sepet adetleri, Premium üyelere özel %15 sepet indirimi, kazanılan Premium puanlar ve sipariş geçmişinin kalıcı tutulması.

## Kullanılan Sürümler ve Test Ortamı

- **Flutter SDK:** `3.41.6` (`channel stable`)
- **Dart SDK:** `3.11.4` (DevTools `2.54.2`)
- **Test Emülatörü:** `sdk gphone64 x86 64` (`emulator-5554`) — **Android 17 (API 37)**

## Çalıştırma Adımları

1. Depoyu bilgisayarınıza klonlayın veya proje klasörüne girin (GitHub profili: `https://github.com/iremnc17`):
   ```bash
   git clone [https://github.com/iremnc17/mini_katalog_app.git](https://github.com/iremnc17/mini_katalog_app.git)
   cd mini_katalog_app