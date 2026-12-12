# Mini Katalog Uygulaması (`mini_katalog_app`)

Flutter ve Dart ile geliştirilmiş, `http` üzerinden ürün verisi çeken ve `shared_preferences` ile favori, sepet, sipariş geçmişi ve kullanıcı hesabı/puan bilgilerini saklayan çok ekranlı bir katalog uygulamasıdır.

## Özellikler

- `WantAPI`, `DummyJSON` ve `Fake Store API` kaynaklarından veri çekme ve bağlantı sorunlarında yedek veri kullanımı
- Türkçe yerelleştirme, kategori/indirim filtreleme ve eş anlamlı destekli arama
- `Navigator.push` ile açılan ayrı ürün detay ekranı (`ProductDetailPage`)
- `shared_preferences` ile kalıcı favori, sepet, %15 Premium indirim, puan sistemi ve sipariş geçmişi

## Kullanılan Sürümler ve Test Ortamı

- **Flutter:** `3.41.6` (`channel stable`)
- **Dart:** `3.11.4`
- **Emülatör:** `emulator-5554` — Android 17 (API 37)

## Çalıştırma Adımları

Proje deposu: `https://github.com/iremnc17/mini_katalog_app`

Depoyu bilgisayarınıza indirip (`git clone https://github.com/iremnc17/mini_katalog_app.git`) proje klasöründe `flutter pub get` ile paketleri kurduktan sonra `flutter run` komutuyla emülatör veya cihaz üzerinde çalıştırabilirsiniz.