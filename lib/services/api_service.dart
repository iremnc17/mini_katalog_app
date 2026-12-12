import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/product.dart';

enum CatalogSource {
  wantApi,
  fakeStore,
  dummyJson,
  allCombined,
}

class ApiService {
  static const String wantApiUrl = 'https://wantapi.com/products.php';
  static const String wantBannerUrl = 'https://wantapi.com/assets/banner.png';
  static const String fakeStoreUrl = 'https://fakestoreapi.com/products';
  static const String dummyJsonUrl = 'https://dummyjson.com/products';

  static const Duration _timeout = Duration(seconds: 10);

  Future<List<Product>> fetchProducts({
    CatalogSource source = CatalogSource.allCombined,
  }) async {
    switch (source) {
      case CatalogSource.wantApi:
        return _fetchWantApi();
      case CatalogSource.fakeStore:
        return _fetchFakeStore();
      case CatalogSource.dummyJson:
        return _fetchDummyJson();
      case CatalogSource.allCombined:
        return _fetchCombined();
    }
  }

  Future<List<Product>> _fetchCombined() async {
    final results = await Future.wait([
      _fetchWantApi().catchError((_) => _fallbackWantApi()),
      _fetchDummyJson().catchError((_) => _fallbackDummyJson()),
      _fetchFakeStore().catchError((_) => const <Product>[]),
    ]);

    final merged = <Product>[
      ...results[0],
      ...results[1],
      ...results[2],
    ];

    return merged.isNotEmpty
        ? merged
        : [..._fallbackWantApi(), ..._fallbackDummyJson()];
  }

  Future<List<Product>> _fetchWantApi() async {
    try {
      final response = await http
          .get(Uri.parse(wantApiUrl), headers: {'Accept': 'application/json'})
          .timeout(_timeout);

      if (response.statusCode != 200) {
        return _fallbackWantApi();
      }

      final decoded = jsonDecode(response.body);
      List<dynamic> rawList = const [];

      if (decoded is Map && decoded['data'] is List) {
        rawList = decoded['data'] as List<dynamic>;
      } else if (decoded is List) {
        rawList = decoded;
      }

      final products = rawList
          .whereType()
          .map((item) => Product.fromWantApiJson(Map<String, dynamic>.from(item)))
          .where((p) => p.name.isNotEmpty)
          .toList();

      return products.isNotEmpty ? products : _fallbackWantApi();
    } catch (_) {
      return _fallbackWantApi();
    }
  }

  Future<List<Product>> _fetchFakeStore() async {
    try {
      final response = await http
          .get(Uri.parse(fakeStoreUrl), headers: {'Accept': 'application/json'})
          .timeout(_timeout);

      if (response.statusCode != 200) {
        return const [];
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! List) return const [];

      return decoded
          .whereType()
          .map((item) => Product.fromFakeStoreJson(Map<String, dynamic>.from(item)))
          .where((p) => p.name.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<Product>> _fetchDummyJson() async {
    try {
      final response = await http
          .get(Uri.parse(dummyJsonUrl), headers: {'Accept': 'application/json'})
          .timeout(_timeout);

      if (response.statusCode != 200) {
        return _fallbackDummyJson();
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['products'] is! List) {
        return _fallbackDummyJson();
      }

      final rawList = decoded['products'] as List<dynamic>;
      final products = rawList
          .whereType()
          .map((item) => Product.fromDummyJson(Map<String, dynamic>.from(item)))
          .where((p) => p.name.isNotEmpty)
          .toList();

      return products.isNotEmpty ? products : _fallbackDummyJson();
    } catch (_) {
      return _fallbackDummyJson();
    }
  }

  List<Product> _fallbackWantApi() {
    const sampleItems = [
      {
        'id': 1,
        'name': 'iPhone 17 Pro',
        'tagline': 'A19 Pro chip. Titanium design. Camera Control.',
        'description':
            'Flagship smartphone with titanium frame, A19 Pro processor, and pro camera system.',
        'price': '\$999',
        'currency': 'USD',
        'image': 'https://wantapi.com/assets/iphone17pro.png',
        'specs': {
          'chip': 'A19 Pro',
          'display': '6.3-inch Super Retina XDR',
          'camera': '48MP Fusion camera system',
        },
      },
      {
        'id': 2,
        'name': 'MacBook Pro 16"',
        'tagline': 'M4 Max performance. Up to 24-hour battery.',
        'description':
            'Pro laptop designed for heavy workflows, creative suites, and all-day battery life.',
        'price': '\$2,499',
        'currency': 'USD',
        'image': 'https://wantapi.com/assets/macbookpro16.png',
        'specs': {
          'chip': 'M4 Max',
          'display': '16.2-inch Liquid Retina XDR',
          'battery': 'Up to 24 hours',
        },
      },
      {
        'id': 3,
        'name': 'iPad Air 13"',
        'tagline': 'M2 power. Liquid Retina display. Apple Pencil Pro.',
        'description':
            'Thin and light iPad with large Liquid Retina display and Apple Pencil Pro support.',
        'price': '\$799',
        'currency': 'USD',
        'image': 'https://wantapi.com/assets/ipadair.png',
        'specs': {
          'chip': 'M2',
          'display': '13-inch Liquid Retina',
          'support': 'Apple Pencil Pro',
        },
      },
    ];

    return sampleItems.map((e) => Product.fromWantApiJson(e)).toList();
  }

  List<Product> _fallbackDummyJson() {
    const sampleDummy = [
      {
        'id': 1,
        'title': 'Essence Mascara Lash Princess',
        'description':
            'The Essence Mascara Lash Princess is a popular mascara known for its volumizing and lengthening effects.',
        'category': 'beauty',
        'price': 9.99,
        'discountPercentage': 10.48,
        'rating': 2.56,
        'stock': 99,
        'tags': ['beauty', 'mascara'],
        'brand': 'Essence',
        'sku': 'BEA-ESS-ESS-001',
        'warrantyInformation': '1 week warranty',
        'shippingInformation': 'Ships in 3-5 business days',
        'availabilityStatus': 'In Stock',
        'returnPolicy': 'No return policy',
        'images': [
          'https://cdn.dummyjson.com/product-images/beauty/essence-mascara-lash-princess/1.webp',
        ],
        'thumbnail':
            'https://cdn.dummyjson.com/product-images/beauty/essence-mascara-lash-princess/thumbnail.webp',
      },
      {
        'id': 6,
        'title': 'Calvin Klein CK One',
        'description':
            'CK One by Calvin Klein is a classic unisex fragrance, known for its fresh and clean scent.',
        'category': 'fragrances',
        'price': 49.99,
        'discountPercentage': 1.89,
        'rating': 4.37,
        'stock': 29,
        'tags': ['fragrances', 'perfumes'],
        'brand': 'Calvin Klein',
        'sku': 'FRA-CAL-CAL-006',
        'warrantyInformation': '1 week warranty',
        'shippingInformation': 'Ships overnight',
        'availabilityStatus': 'In Stock',
        'returnPolicy': '90 days return policy',
        'images': [
          'https://cdn.dummyjson.com/product-images/fragrances/calvin-klein-ck-one/1.webp',
        ],
        'thumbnail':
            'https://cdn.dummyjson.com/product-images/fragrances/calvin-klein-ck-one/thumbnail.webp',
      },
      {
        'id': 16,
        'title': 'Apple',
        'description':
            'Fresh and crisp apples, perfect for snacking or incorporating into various recipes.',
        'category': 'groceries',
        'price': 1.99,
        'discountPercentage': 12.62,
        'rating': 4.19,
        'stock': 8,
        'tags': ['fruits'],
        'sku': 'GRO-BRD-APP-016',
        'warrantyInformation': '3 year warranty',
        'shippingInformation': 'Ships in 2 weeks',
        'availabilityStatus': 'In Stock',
        'returnPolicy': '90 days return policy',
        'images': [
          'https://cdn.dummyjson.com/product-images/groceries/apple/1.webp',
        ],
        'thumbnail':
            'https://cdn.dummyjson.com/product-images/groceries/apple/thumbnail.webp',
      },
    ];

    return sampleDummy.map((e) => Product.fromDummyJson(e)).toList();
  }
}