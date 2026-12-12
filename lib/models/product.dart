import 'dart:convert';

class ProductReview {
  final int rating;
  final String comment;
  final String reviewerName;
  final String date;

  const ProductReview({
    required this.rating,
    required this.comment,
    required this.reviewerName,
    required this.date,
  });

  factory ProductReview.fromJson(Map<String, dynamic> json) {
    return ProductReview(
      rating: _parseInt(json['rating'], fallback: 5),
      comment: _translateReviewComment((json['comment'] ?? '').toString()),
      reviewerName: (json['reviewerName'] ?? 'Anonim').toString(),
      date: (json['date'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'rating': rating,
        'comment': comment,
        'reviewerName': reviewerName,
        'date': date,
      };

  static String _translateReviewComment(String raw) {
    final lower = raw.trim().toLowerCase();
    const map = {
      'very satisfied!': 'Çok memnun kaldım!',
      'very dissatisfied!': 'Hiç memnun kalmadım!',
      'very unhappy with my purchase!': 'Alışverişimden hiç memnun değilim!',
      'would not recommend!': 'Tavsiye etmem!',
      'fast shipping!': 'Hızlı kargo!',
      'great value for money!': 'Fiyat/performans açısından harika!',
      'great product!': 'Harika ürün!',
      'highly recommended!': 'Kesinlikle tavsiye ederim!',
      'not worth the price!': 'Fiyatına değmez!',
      'very happy with my purchase!': 'Aldığımdan çok memnunum!',
      'would buy again!': 'Tekrar alırım!',
      'poor quality!': 'Kalitesi düşük!',
      'excellent quality!': 'Mükemmel kalite!',
      'awesome product!': 'Şahane ürün!',
      'disappointing product!': 'Hayal kırıklığı yarattı!',
      'waste of money!': 'Paraya yazık!',
      'very pleased!': 'Çok memnun oldum!',
      'would not buy again!': 'Bir daha almam!',
      'very disappointed!': 'Çok hayal kırıklığına uğradım!',
      'highly impressed!': 'Gerçekten çok etkilendim!',
    };
    return map[lower] ?? raw;
  }

  static int _parseInt(dynamic value, {int fallback = 0}) {
    if (value == null) return fallback;
    if (value is int) return value;
    if (value is double) return value.toInt();
    return int.tryParse(value.toString()) ?? fallback;
  }
}

class Product {
  final String uniqueKey;
  final int id;
  final String name;
  final String tagline;
  final String description;
  final double price;
  final String formattedPrice;
  final String currency;
  final String image;
  final List<String> galleryImages;
  final String category;
  final String? brand;
  final String source; // 'wantapi' | 'fakestore' | 'dummyjson'
  final double? ratingRate;
  final int? ratingCount;
  final int? stock;
  final double? discountPercentage;
  final String? sku;
  final String? warrantyInformation;
  final String? shippingInformation;
  final String? availabilityStatus;
  final String? returnPolicy;
  final List<String> tags;
  final Map<String, String> specs;
  final List<ProductReview> reviews;
  final String searchBlob;

  const Product({
    required this.uniqueKey,
    required this.id,
    required this.name,
    required this.tagline,
    required this.description,
    required this.price,
    required this.formattedPrice,
    required this.currency,
    required this.image,
    required this.galleryImages,
    required this.category,
    required this.source,
    this.brand,
    this.ratingRate,
    this.ratingCount,
    this.stock,
    this.discountPercentage,
    this.sku,
    this.warrantyInformation,
    this.shippingInformation,
    this.availabilityStatus,
    this.returnPolicy,
    this.tags = const [],
    this.specs = const {},
    this.reviews = const [],
    this.searchBlob = '',
  });

  factory Product.fromWantApiJson(Map<String, dynamic> json) {
    final id = _parseInt(json['id']);
    final rawName = (json['name'] ?? 'İsimsiz Ürün').toString().trim();
    final rawTagline = (json['tagline'] ?? '').toString().trim();
    final rawDesc = (json['description'] ?? '').toString().trim();
    final rawPrice = json['price'];
    final parsedPrice = _parsePrice(rawPrice);
    final currency = (json['currency'] ?? 'USD').toString().trim();
    final image = (json['image'] ?? '').toString().trim();

    final parsedSpecs = <String, String>{};
    if (json['specs'] is Map) {
      (json['specs'] as Map).forEach((key, value) {
        if (value != null && value.toString().trim().isNotEmpty) {
          parsedSpecs[_translateSpecKey(key.toString())] =
              _translateInfoText(value.toString().trim());
        }
      });
    }

    final category = _inferWantApiCategory(rawName, rawTagline, parsedSpecs);
    final trName = _localizeProductTitle(rawName);
    final trTagline = rawTagline.isNotEmpty
        ? _translateInfoText(rawTagline)
        : 'Öne çıkan teknoloji ürünü';
    final trDesc = _translateDescription(rawDesc, trName, category);

    final blob = _buildSearchBlob([
      trName,
      rawName,
      trTagline,
      rawTagline,
      trDesc,
      rawDesc,
      category,
      'Teknoloji',
      'Apple',
      ...parsedSpecs.keys,
      ...parsedSpecs.values,
    ]);

    return Product(
      uniqueKey: 'wantapi_$id',
      id: id,
      name: trName,
      tagline: trTagline,
      description: trDesc,
      price: parsedPrice,
      formattedPrice: rawPrice != null && rawPrice.toString().trim().isNotEmpty
          ? rawPrice.toString().trim()
          : '\$${parsedPrice.toStringAsFixed(2)}',
      currency: currency.isEmpty ? 'USD' : currency,
      image: image,
      galleryImages: image.isNotEmpty ? [image] : const [],
      category: category,
      brand: 'Apple',
      source: 'wantapi',
      specs: parsedSpecs,
      searchBlob: blob,
    );
  }

  factory Product.fromFakeStoreJson(Map<String, dynamic> json) {
    final id = _parseInt(json['id']);
    final rawTitle = (json['title'] ?? 'Ürün').toString().trim();
    final rawDesc = (json['description'] ?? '').toString().trim();
    final parsedPrice = _parsePrice(json['price']);
    final image = (json['image'] ?? '').toString().trim();
    final rawCategory = (json['category'] ?? 'general').toString().trim();
    final trCategory = _translateCategory(rawCategory);
    final trName = _localizeProductTitle(rawTitle);
    final trDesc = _translateDescription(rawDesc, trName, trCategory);

    double? rate;
    int? count;
    if (json['rating'] is Map) {
      final ratingMap = json['rating'] as Map;
      if (ratingMap['rate'] != null) {
        rate = double.tryParse(ratingMap['rate'].toString());
      }
      if (ratingMap['count'] != null) {
        count = _parseInt(ratingMap['count']);
      }
    }

    final blob = _buildSearchBlob([
      trName,
      rawTitle,
      trCategory,
      rawCategory,
      trDesc,
      rawDesc,
    ]);

    return Product(
      uniqueKey: 'fakestore_$id',
      id: id,
      name: trName,
      tagline: trCategory,
      description: trDesc,
      price: parsedPrice,
      formattedPrice: '\$${parsedPrice.toStringAsFixed(2)}',
      currency: 'USD',
      image: image,
      galleryImages: image.isNotEmpty ? [image] : const [],
      category: trCategory,
      brand: null,
      source: 'fakestore',
      ratingRate: rate,
      ratingCount: count,
      searchBlob: blob,
    );
  }

  factory Product.fromDummyJson(Map<String, dynamic> json) {
    final id = _parseInt(json['id']);
    final rawTitle = (json['title'] ?? 'Ürün').toString().trim();
    final rawDesc = (json['description'] ?? '').toString().trim();
    final parsedPrice = _parsePrice(json['price']);
    final rawCategory = (json['category'] ?? 'general').toString().trim();
    final trCategory = _translateCategory(rawCategory);
    final trName = _localizeProductTitle(rawTitle);
    final trDesc = _translateDescription(rawDesc, trName, trCategory);

    final rawBrand = json['brand'];
    final brand = (rawBrand == null || rawBrand.toString().trim().isEmpty)
        ? null
        : rawBrand.toString().trim();

    final imagesList = <String>[];
    if (json['images'] is List) {
      for (final item in (json['images'] as List)) {
        if (item != null && item.toString().trim().isNotEmpty) {
          imagesList.add(item.toString().trim());
        }
      }
    }

    final thumbnail = (json['thumbnail'] ?? '').toString().trim();
    final mainImage = thumbnail.isNotEmpty
        ? thumbnail
        : (imagesList.isNotEmpty ? imagesList.first : '');

    if (mainImage.isNotEmpty && !imagesList.contains(mainImage)) {
      imagesList.insert(0, mainImage);
    }

    final tagsList = <String>[];
    if (json['tags'] is List) {
      for (final t in (json['tags'] as List)) {
        if (t != null && t.toString().trim().isNotEmpty) {
          tagsList.add(_translateTag(t.toString().trim()));
        }
      }
    }

    final reviewsList = <ProductReview>[];
    if (json['reviews'] is List) {
      for (final r in (json['reviews'] as List)) {
        if (r is Map) {
          reviewsList.add(
            ProductReview.fromJson(Map<String, dynamic>.from(r)),
          );
        }
      }
    }

    final extraSpecs = <String, String>{};
    if (json['dimensions'] is Map) {
      final d = json['dimensions'] as Map;
      final w = d['width'];
      final h = d['height'];
      final dep = d['depth'];
      if (w != null && h != null && dep != null) {
        extraSpecs['Boyut (G×Y×D)'] = '$w × $h × $dep cm';
      }
    }
    if (json['weight'] != null) {
      extraSpecs['Ağırlık'] = '${json['weight']}';
    }
    if (json['sku'] != null && json['sku'].toString().trim().isNotEmpty) {
      extraSpecs['SKU'] = json['sku'].toString().trim();
    }

    final warranty = json['warrantyInformation'] != null
        ? _translateInfoText(json['warrantyInformation'].toString())
        : null;
    final shipping = json['shippingInformation'] != null
        ? _translateInfoText(json['shippingInformation'].toString())
        : null;
    final availability = json['availabilityStatus'] != null
        ? _translateInfoText(json['availabilityStatus'].toString())
        : null;
    final returnPol = json['returnPolicy'] != null
        ? _translateInfoText(json['returnPolicy'].toString())
        : null;

    final blob = _buildSearchBlob([
      trName,
      rawTitle,
      trCategory,
      rawCategory,
      brand ?? '',
      trDesc,
      rawDesc,
      ...tagsList,
      ...(json['tags'] is List
          ? (json['tags'] as List).map((e) => e.toString())
          : const <String>[]),
    ]);

    return Product(
      uniqueKey: 'dummyjson_$id',
      id: id,
      name: trName,
      tagline: brand ?? trCategory,
      description: trDesc,
      price: parsedPrice,
      formattedPrice: '\$${parsedPrice.toStringAsFixed(2)}',
      currency: 'USD',
      image: mainImage,
      galleryImages: imagesList,
      category: trCategory,
      brand: brand,
      source: 'dummyjson',
      ratingRate: json['rating'] != null
          ? double.tryParse(json['rating'].toString())
          : null,
      ratingCount: reviewsList.isNotEmpty ? reviewsList.length : null,
      stock: json['stock'] != null ? _parseInt(json['stock']) : null,
      discountPercentage: json['discountPercentage'] != null
          ? double.tryParse(json['discountPercentage'].toString())
          : null,
      sku: json['sku']?.toString(),
      warrantyInformation: warranty,
      shippingInformation: shipping,
      availabilityStatus: availability,
      returnPolicy: returnPol,
      tags: tagsList,
      specs: extraSpecs,
      reviews: reviewsList,
      searchBlob: blob,
    );
  }

  Map<String, dynamic> toJson() => {
        'uniqueKey': uniqueKey,
        'id': id,
        'name': name,
        'tagline': tagline,
        'description': description,
        'price': price,
        'formattedPrice': formattedPrice,
        'currency': currency,
        'image': image,
        'galleryImages': galleryImages,
        'category': category,
        'brand': brand,
        'source': source,
        'ratingRate': ratingRate,
        'ratingCount': ratingCount,
        'stock': stock,
        'discountPercentage': discountPercentage,
        'sku': sku,
        'warrantyInformation': warrantyInformation,
        'shippingInformation': shippingInformation,
        'availabilityStatus': availabilityStatus,
        'returnPolicy': returnPolicy,
        'tags': tags,
        'specs': specs,
        'reviews': reviews.map((e) => e.toJson()).toList(),
        'searchBlob': searchBlob,
      };

  factory Product.fromStorageJson(Map<String, dynamic> json) {
    final specsMap = <String, String>{};
    if (json['specs'] is Map) {
      (json['specs'] as Map).forEach((k, v) {
        if (v != null) specsMap[k.toString()] = v.toString();
      });
    }

    final gallery = <String>[];
    if (json['galleryImages'] is List) {
      for (final item in (json['galleryImages'] as List)) {
        if (item != null && item.toString().isNotEmpty) {
          gallery.add(item.toString());
        }
      }
    }

    final tags = <String>[];
    if (json['tags'] is List) {
      for (final item in (json['tags'] as List)) {
        if (item != null && item.toString().isNotEmpty) {
          tags.add(item.toString());
        }
      }
    }

    final reviews = <ProductReview>[];
    if (json['reviews'] is List) {
      for (final item in (json['reviews'] as List)) {
        if (item is Map) {
          reviews.add(
            ProductReview.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final parsedPrice = _parsePrice(json['price']);
    final img = (json['image'] ?? '').toString();
    final rawName = (json['name'] ?? '').toString();
    final trName = _localizeProductTitle(rawName);
    final rawCat = (json['category'] ?? 'Genel').toString();
    final trCat = _translateCategory(rawCat);
    final rawDesc = (json['description'] ?? '').toString();
    final trDesc = _translateDescription(rawDesc, trName, trCat);

    final computedBlob = (json['searchBlob'] ?? '').toString().isNotEmpty
        ? json['searchBlob'].toString()
        : _buildSearchBlob([
            trName,
            rawName,
            trCat,
            rawCat,
            json['brand']?.toString() ?? '',
            trDesc,
            ...tags,
          ]);

    return Product(
      uniqueKey: (json['uniqueKey'] ?? 'item_${json['id']}').toString(),
      id: _parseInt(json['id']),
      name: trName,
      tagline: _translateInfoText((json['tagline'] ?? trCat).toString()),
      description: trDesc,
      price: parsedPrice,
      formattedPrice:
          (json['formattedPrice'] ?? '\$${parsedPrice.toStringAsFixed(2)}')
              .toString(),
      currency: (json['currency'] ?? 'USD').toString(),
      image: img,
      galleryImages:
          gallery.isNotEmpty ? gallery : (img.isNotEmpty ? [img] : const []),
      category: trCat,
      brand: json['brand']?.toString(),
      source: (json['source'] ?? 'wantapi').toString(),
      ratingRate: json['ratingRate'] != null
          ? double.tryParse(json['ratingRate'].toString())
          : null,
      ratingCount: json['ratingCount'] != null
          ? _parseInt(json['ratingCount'])
          : null,
      stock: json['stock'] != null ? _parseInt(json['stock']) : null,
      discountPercentage: json['discountPercentage'] != null
          ? double.tryParse(json['discountPercentage'].toString())
          : null,
      sku: json['sku']?.toString(),
      warrantyInformation: json['warrantyInformation'] != null
          ? _translateInfoText(json['warrantyInformation'].toString())
          : null,
      shippingInformation: json['shippingInformation'] != null
          ? _translateInfoText(json['shippingInformation'].toString())
          : null,
      availabilityStatus: json['availabilityStatus'] != null
          ? _translateInfoText(json['availabilityStatus'].toString())
          : null,
      returnPolicy: json['returnPolicy'] != null
          ? _translateInfoText(json['returnPolicy'].toString())
          : null,
      tags: tags,
      specs: specsMap,
      reviews: reviews,
      searchBlob: computedBlob,
    );
  }

  String encodeToJson() => jsonEncode(toJson());

  factory Product.decodeFromJson(String sourceStr) =>
      Product.fromStorageJson(jsonDecode(sourceStr) as Map<String, dynamic>);

  bool matchesSearch(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return true;

    final normalizedQuery = normalizeTurkish(trimmed);
    final tokens = normalizedQuery
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();

    for (final token in tokens) {
      final variants = expandSearchToken(token);
      final matched = variants.any((v) => searchBlob.contains(v));
      if (!matched) return false;
    }
    return true;
  }

  static String normalizeTurkish(String input) {
    var s = input.toLowerCase().trim();
    const replacements = {
      'ı': 'i',
      'İ': 'i',
      'ğ': 'g',
      'ü': 'u',
      'ş': 's',
      'ö': 'o',
      'ç': 'c',
    };
    replacements.forEach((k, v) {
      s = s.replaceAll(k, v);
    });
    return s;
  }

  static Set<String> expandSearchToken(String normalizedToken) {
    final out = <String>{normalizedToken};

    const synonymGroups = <List<String>>[
      ['rimel', 'maskara', 'mascara', 'kirpik'],
      ['far', 'goz fari', 'eyeshadow', 'palet', 'palette'],
      ['ruj', 'lipstick', 'dudak'],
      ['parfum', 'koku', 'fragrance', 'fragrances', 'cologne', 'eau'],
      ['mobilya', 'yatak', 'koltuk', 'kanepe', 'masa', 'sandalye', 'banyo', 'furniture', 'bed', 'sofa', 'chair', 'table'],
      ['market', 'gida', 'yiyecek', 'groceries', 'grocery'],
      ['elma', 'apple', 'meyve', 'fruit', 'fruits'],
      ['et', 'biftek', 'steak', 'beef', 'meat'],
      ['tavuk', 'chicken'],
      ['balik', 'fish', 'seafood'],
      ['kedi mamasi', 'cat food', 'kedi'],
      ['kopek mamasi', 'dog food', 'kopek'],
      ['evcil hayvan', 'pet', 'mama'],
      ['yag', 'sivi yag', 'cooking oil', 'oil'],
      ['salatalik', 'cucumber', 'sebze', 'vegetable', 'vegetables'],
      ['yumurta', 'eggs', 'egg'],
      ['biber', 'pepper', 'chili', 'sivri'],
      ['bal', 'honey'],
      ['dondurma', 'ice cream', 'tatli', 'dessert'],
      ['meyve suyu', 'juice', 'icecek', 'beverage'],
      ['kivi', 'kiwi'],
      ['telefon', 'iphone', 'akilli telefon', 'phone'],
      ['bilgisayar', 'laptop', 'macbook', 'imac', 'notebook'],
      ['tablet', 'ipad'],
      ['saat', 'watch'],
      ['kulaklik', 'airpods', 'audio', 'ses'],
      ['guzellik', 'kozmetik', 'bakim', 'beauty'],
      ['giyim', 'kiyafet', 'tisort', 'gomlek', 'ceket', 'elbise', 'shirt', 'jacket', 'clothing', 'apparel'],
      ['taki', 'mucevher', 'kolye', 'yuzuk', 'bileklik', 'jewelry', 'jewelery', 'ring', 'necklace'],
      ['elektronik', 'electronics', 'ekran', 'monitor', 'ssd', 'harddisk'],
    ];

    for (final group in synonymGroups) {
      final normGroup = group.map(normalizeTurkish).toList();
      if (normGroup.any((item) => item == normalizedToken || item.contains(normalizedToken) || normalizedToken.contains(item))) {
        out.addAll(normGroup);
      }
    }

    return out;
  }

  static String _buildSearchBlob(List<String> parts) {
    final joined = parts.where((p) => p.trim().isNotEmpty).join(' ');
    final baseNorm = normalizeTurkish(joined);
    final words = baseNorm
        .split(RegExp(r'[^a-z0-9]+'))
        .where((w) => w.isNotEmpty)
        .toSet();

    final expanded = <String>{baseNorm, ...words};
    for (final w in words) {
      expanded.addAll(expandSearchToken(w));
    }
    return expanded.join(' ');
  }

  static String _localizeProductTitle(String rawTitle) {
    var text = rawTitle.trim();
    if (text.isEmpty) return 'Ürün';

    const phraseMap = <String, String>{
      'eyeshadow palette with mirror': 'Aynalı Göz Farı Paleti',
      'powder canister': 'Pudra Kutusu',
      'red lipstick': 'Kırmızı Ruj',
      'red nail polish': 'Kırmızı Oje',
      'calvin klein ck one': 'Calvin Klein CK One Parfüm',
      'chanel coco noir eau de': 'Chanel Coco Noir Parfüm',
      'dior j\'adore': 'Dior J\'adore Parfüm',
      'dolce shine eau de': 'Dolce Shine Parfüm',
      'gucci bloom eau de': 'Gucci Bloom Parfüm',
      'annibale colombo bed': 'Annibale Colombo Yatak',
      'annibale colombo sofa': 'Annibale Colombo Koltuk',
      'bedside table mahogany': 'Maun Komodin',
      'frank modular sofa': 'Frank Modüler Koltuk',
      'knoll saarinen executive conference chair': 'Knoll Saarinen Yönetici Koltuğu',
      'wooden bathroom sink with mirror': 'Aynalı Ahşap Banyo Lavabosu',
      'beef steak': 'Dana Biftek',
      'cat food': 'Kedi Maması',
      'chicken meat': 'Tavuk Eti',
      'cooking oil': 'Sıvı Yağ',
      'dog food': 'Köpek Maması',
      'fish steak': 'Balık Biftek',
      'green bell pepper': 'Yeşil Dolmalık Biber',
      'green chili pepper': 'Yeşil Acı Biber',
      'honey jar': 'Kavanoz Bal',
      'ice cream': 'Dondurma',
      'apple': 'Elma',
      'cucumber': 'Salatalık',
      'eggs': 'Yumurta',
      'juice': 'Meyve Suyu',
      'kiwi': 'Kivi',
    };

    final lower = normalizeTurkish(text);
    if (phraseMap.containsKey(lower)) {
      return phraseMap[lower]!;
    }

    // Maskara / Rimel özel durumu
    if (lower.contains('mascara')) {
      text = text.replaceAllMapped(
        RegExp(r'\bmascara\b', caseSensitive: false),
        (_) => 'Maskara (Rimel)',
      );
    }

    const wordMap = <String, String>{
      'palette': 'Paleti',
      'eyeshadow': 'Göz Farı',
      'mirror': 'Ayna',
      'lipstick': 'Ruj',
      'nail polish': 'Oje',
      'canister': 'Kutu',
      'powder': 'Pudra',
      'perfume': 'Parfüm',
      'bed': 'Yatak',
      'sofa': 'Koltuk',
      'chair': 'Sandalye',
      'table': 'Masa',
      'steak': 'Biftek',
      'beef': 'Dana',
      'chicken': 'Tavuk',
      'fish': 'Balık',
      'food': 'Maması',
      'oil': 'Yağ',
      'apple': 'Elma',
      'cucumber': 'Salatalık',
      'eggs': 'Yumurta',
      'honey': 'Bal',
      'ice cream': 'Dondurma',
      'juice': 'Meyve Suyu',
      'kiwi': 'Kivi',
    };

    wordMap.forEach((en, tr) {
      text = text.replaceAllMapped(
        RegExp('\\b${RegExp.escape(en)}\\b', caseSensitive: false),
        (_) => tr,
      );
    });

    return text;
  }

  static String _translateCategory(String rawCategory) {
    final norm = normalizeTurkish(rawCategory);
    const catMap = {
      'beauty': 'Güzellik & Kozmetik',
      'fragrances': 'Parfüm & Koku',
      'furniture': 'Mobilya & Ev',
      'groceries': 'Market & Gıda',
      'electronics': 'Elektronik',
      'jewelery': 'Takı & Mücevher',
      'jewelry': 'Takı & Mücevher',
      'men\'s clothing': 'Erkek Giyim',
      'mens clothing': 'Erkek Giyim',
      'women\'s clothing': 'Kadın Giyim',
      'womens clothing': 'Kadın Giyim',
      'iphone': 'Telefon',
      'mac': 'Bilgisayar',
      'ipad': 'Tablet',
      'watch': 'Akıllı Saat',
      'vision': 'Gözlük & VR',
      'audio': 'Ses & Kulaklık',
      'tech': 'Teknoloji',
      'general': 'Genel',
    };
    return catMap[norm] ?? _capitalizeCategory(rawCategory);
  }

  static String _translateTag(String rawTag) {
    final norm = normalizeTurkish(rawTag);
    const tagMap = {
      'beauty': 'güzellik',
      'mascara': 'maskara (rimel)',
      'perfumes': 'parfüm',
      'fragrances': 'koku',
      'furniture': 'mobilya',
      'beds': 'yatak',
      'sofas': 'koltuk',
      'bathroom': 'banyo',
      'fruits': 'meyve',
      'meat': 'et',
      'pet supplies': 'evcil hayvan',
      'cat food': 'kedi maması',
      'dog food': 'köpek maması',
      'cooking essentials': 'mutfak gereçleri',
      'vegetables': 'sebze',
      'dairy': 'süt & yumurta',
      'seafood': 'deniz ürünü',
      'condiments': 'sos & çeşni',
      'desserts': 'tatlı',
      'beverages': 'içecek',
    };
    return tagMap[norm] ?? rawTag;
  }

  static String _translateSpecKey(String key) {
    final norm = normalizeTurkish(key);
    const keyMap = {
      'chip': 'İşlemci',
      'display': 'Ekran',
      'camera': 'Kamera',
      'battery': 'Pil Ömrü',
      'support': 'Uyumluluk',
      'weight': 'Ağırlık',
      'sku': 'Stok Kodu',
    };
    return keyMap[norm] ?? _capitalizeCategory(key);
  }

  static String _translateInfoText(String raw) {
    final trimmed = raw.trim();
    final norm = normalizeTurkish(trimmed);

    const exactMap = {
      'in stock': 'Stokta Var',
      'low stock': 'Kritik Stok',
      'out of stock': 'Tükendi',
      'no return policy': 'İade Yapılmamaktadır',
      'no warranty': 'Garanti Kapsamında Değil',
      'lifetime warranty': 'Ömür Boyu Garanti',
      'ships overnight': 'Ertesi Gün Kargoda',
      'ships in 1-2 business days': '1-2 İş Gününde Kargoda',
      'ships in 3-5 business days': '3-5 İş Gününde Kargoda',
      'ships in 1 week': '1 Hafta İçinde Kargoda',
      'ships in 2 weeks': '2 Hafta İçinde Kargoda',
      'ships in 1 month': '1 Ay İçinde Kargoda',
      '1 week warranty': '1 Hafta Garanti',
      '1 month warranty': '1 Ay Garanti',
      '6 months warranty': '6 Ay Garanti',
      '1 year warranty': '1 Yıl Garanti',
      '2 year warranty': '2 Yıl Garanti',
      '3 year warranty': '3 Yıl Garanti',
      '7 days return policy': '7 Gün İade Hakkı',
      '30 days return policy': '30 Gün İade Hakkı',
      '60 days return policy': '60 Gün İade Hakkı',
      '90 days return policy': '90 Gün İade Hakkı',
    };

    if (exactMap.containsKey(norm)) {
      return exactMap[norm]!;
    }

    var out = trimmed;
    out = out.replaceAll(RegExp(r'\bships in\b', caseSensitive: false), 'Kargo:');
    out = out.replaceAll(RegExp(r'\bwarranty\b', caseSensitive: false), 'Garanti');
    out = out.replaceAll(RegExp(r'\breturn policy\b', caseSensitive: false), 'İade Süresi');
    out = out.replaceAll(RegExp(r'\bin stock\b', caseSensitive: false), 'Stokta Var');
    out = out.replaceAll(RegExp(r'\blow stock\b', caseSensitive: false), 'Az Stok');
    out = out.replaceAll(RegExp(r'\bup to\b', caseSensitive: false), 'en fazla');
    out = out.replaceAll(RegExp(r'\bhours\b', caseSensitive: false), 'saat');
    out = out.replaceAll(RegExp(r'\binch\b', caseSensitive: false), 'inç');
    return out;
  }

  static String _translateDescription(
    String rawDesc,
    String localizedName,
    String localizedCategory,
  ) {
    final clean = rawDesc.trim();
    if (clean.isEmpty) {
      return '$localizedName — $localizedCategory kategorisinde öne çıkan ürün.';
    }

    final norm = normalizeTurkish(clean);
    if (norm.contains('mascara')) {
      return 'Kirpiklere hacim ve uzunluk kazandıran, kalıcı formüle sahip popüler maskara (rimel) ürünü: $localizedName.';
    }
    if (norm.contains('eyeshadow')) {
      return 'Farklı ton seçenekleri ve aynalı pratik tasarımıyla göz makyajı için ideal palet: $localizedName.';
    }
    if (norm.contains('lipstick')) {
      return 'Canlı ve kalıcı rengiyle günlük ve özel kombinler için tercih edilen ruj: $localizedName.';
    }
    if (norm.contains('nail polish')) {
      return 'Parlak bitişli ve kolay uygulanan tırnak cilası / oje: $localizedName.';
    }
    if (norm.contains('perfume') || norm.contains('fragrance') || norm.contains('cologne')) {
      return 'Kalıcı ve karakterli notalarıyla gün boyu tazelik sunan parfüm: $localizedName.';
    }
    if (norm.contains('steak')) {
      return 'Izgara, tava veya fırın pişirimine uygun, özenle seçilmiş ürün: $localizedName.';
    }
    if (norm.contains('cat food')) {
      return 'Kedilerin günlük beslenme ihtiyaçlarına uygun, dengeli içerikli kedi maması: $localizedName.';
    }
    if (norm.contains('dog food')) {
      return 'Köpeklerin enerji ve besin ihtiyacını destekleyen özel formüllü köpek maması: $localizedName.';
    }
    if (norm.contains('cooking oil')) {
      return 'Kızartma, soteleme ve yemek hazırlıklarında rahatlıkla kullanılabilen sıvı yağ: $localizedName.';
    }
    if (norm.contains('bed') || norm.contains('sofa') || norm.contains('chair') || norm.contains('table') || norm.contains('sink')) {
      return 'Yaşam alanlarına estetik ve işlevsellik katan $localizedCategory ürünü: $localizedName.';
    }

    var tr = _translateInfoText(clean);
    tr = tr
        .replaceAll(RegExp(r'\bpopular\b', caseSensitive: false), 'popüler')
        .replaceAll(RegExp(r'\bfresh\b', caseSensitive: false), 'taze')
        .replaceAll(RegExp(r'\bhigh-quality\b', caseSensitive: false), 'yüksek kaliteli')
        .replaceAll(RegExp(r'\bideal for\b', caseSensitive: false), 'şu kullanım için ideal:');
    return tr;
  }

  static int _parseInt(dynamic value, {int fallback = 0}) {
    if (value == null) return fallback;
    if (value is int) return value;
    if (value is double) return value.toInt();
    return int.tryParse(value.toString()) ?? fallback;
  }

  static double _parsePrice(dynamic raw) {
    if (raw == null) return 0.0;
    if (raw is num) return raw.toDouble();
    final cleaned = raw.toString().replaceAll(RegExp(r'[^0-9.]'), '');
    return double.tryParse(cleaned) ?? 0.0;
  }

  static String _capitalizeCategory(String input) {
    if (input.isEmpty) return 'Genel';
    return input
        .split(' ')
        .map((word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }

  static String _inferWantApiCategory(
    String name,
    String tagline,
    Map<String, String> specs,
  ) {
    final text = '$name $tagline ${specs.keys.join(' ')}'.toLowerCase();
    if (text.contains('iphone')) return 'Telefon';
    if (text.contains('macbook') || text.contains('imac')) return 'Bilgisayar';
    if (text.contains('ipad')) return 'Tablet';
    if (text.contains('watch')) return 'Akıllı Saat';
    if (text.contains('vision')) return 'Gözlük & VR';
    if (text.contains('airpods') || text.contains('homepod')) {
      return 'Ses & Kulaklık';
    }
    return 'Teknoloji';
  }
}