import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/product.dart';
import 'api_service.dart';

class CartItem {
  final Product product;
  final int quantity;

  const CartItem({
    required this.product,
    required this.quantity,
  });

  double get lineTotal => product.price * quantity;

  CartItem copyWith({
    Product? product,
    int? quantity,
  }) {
    return CartItem(
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
    );
  }

  Map<String, dynamic> toJson() => {
        'product': product.toJson(),
        'quantity': quantity,
      };

  factory CartItem.fromJson(Map<String, dynamic> json) {
    final qty = json['quantity'] is int
        ? json['quantity'] as int
        : int.tryParse(json['quantity']?.toString() ?? '1') ?? 1;

    return CartItem(
      product: Product.fromStorageJson(
        Map<String, dynamic>.from(json['product'] as Map),
      ),
      quantity: qty < 1 ? 1 : qty,
    );
  }
}

class OrderRecord {
  final String orderId;
  final DateTime createdAt;
  final List<CartItem> items;
  final double subtotal;
  final double premiumDiscount;
  final double finalTotal;
  final int earnedPoints;

  const OrderRecord({
    required this.orderId,
    required this.createdAt,
    required this.items,
    required this.subtotal,
    required this.premiumDiscount,
    required this.finalTotal,
    required this.earnedPoints,
  });

  int get totalItemCount =>
      items.fold<int>(0, (sum, item) => sum + item.quantity);

  Map<String, dynamic> toJson() => {
        'orderId': orderId,
        'createdAt': createdAt.toIso8601String(),
        'items': items.map((e) => e.toJson()).toList(),
        'subtotal': subtotal,
        'premiumDiscount': premiumDiscount,
        'finalTotal': finalTotal,
        'earnedPoints': earnedPoints,
      };

  factory OrderRecord.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] is List ? json['items'] as List : const [];
    final parsedItems = <CartItem>[];
    for (final item in rawItems) {
      if (item is Map) {
        parsedItems.add(CartItem.fromJson(Map<String, dynamic>.from(item)));
      }
    }

    return OrderRecord(
      orderId: (json['orderId'] ?? 'SIP-0000').toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      items: parsedItems,
      subtotal: double.tryParse(json['subtotal']?.toString() ?? '0') ?? 0.0,
      premiumDiscount:
          double.tryParse(json['premiumDiscount']?.toString() ?? '0') ?? 0.0,
      finalTotal:
          double.tryParse(json['finalTotal']?.toString() ?? '0') ?? 0.0,
      earnedPoints:
          int.tryParse(json['earnedPoints']?.toString() ?? '0') ?? 0,
    );
  }
}

class UserAccountState {
  final String fullName;
  final String email;
  final bool isPremium;
  final int premiumPoints;

  const UserAccountState({
    required this.fullName,
    required this.email,
    required this.isPremium,
    required this.premiumPoints,
  });

  UserAccountState copyWith({
    String? fullName,
    String? email,
    bool? isPremium,
    int? premiumPoints,
  }) {
    return UserAccountState(
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      isPremium: isPremium ?? this.isPremium,
      premiumPoints: premiumPoints ?? this.premiumPoints,
    );
  }

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'email': email,
        'isPremium': isPremium,
        'premiumPoints': premiumPoints,
      };

  factory UserAccountState.fromJson(Map<String, dynamic> json) {
    return UserAccountState(
      fullName: (json['fullName'] ?? 'İrem İmancı').toString(),
      email: (json['email'] ?? 'irem@minikatalog.app').toString(),
      isPremium: json['isPremium'] is bool ? json['isPremium'] as bool : true,
      premiumPoints:
          int.tryParse(json['premiumPoints']?.toString() ?? '250') ?? 250,
    );
  }

  factory UserAccountState.defaultAccount() => const UserAccountState(
        fullName: 'İrem İmancı',
        email: 'irem@minikatalog.app',
        isPremium: true,
        premiumPoints: 250,
      );
}

class StorageService {
  static const String _favoritesKey = 'mini_katalog_favorites_v1';
  static const String _cartKey = 'mini_katalog_cart_v1';
  static const String _sourceKey = 'mini_katalog_source_v1';
  static const String _ordersKey = 'mini_katalog_orders_v1';
  static const String _accountKey = 'mini_katalog_account_v1';

  Future<List<Product>> loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final rawList = prefs.getStringList(_favoritesKey) ?? const [];
    final result = <Product>[];

    for (final item in rawList) {
      try {
        result.add(Product.decodeFromJson(item));
      } catch (_) {}
    }
    return result;
  }

  Future<void> saveFavorites(List<Product> favorites) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = favorites.map((p) => p.encodeToJson()).toList();
    await prefs.setStringList(_favoritesKey, encoded);
  }

  Future<List<CartItem>> loadCart() async {
    final prefs = await SharedPreferences.getInstance();
    final rawList = prefs.getStringList(_cartKey) ?? const [];
    final result = <CartItem>[];

    for (final item in rawList) {
      try {
        final decoded = jsonDecode(item);
        if (decoded is Map && decoded['product'] is Map) {
          result.add(CartItem.fromJson(Map<String, dynamic>.from(decoded)));
        }
      } catch (_) {}
    }
    return result;
  }

  Future<void> saveCart(List<CartItem> cartItems) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = cartItems.map((c) => jsonEncode(c.toJson())).toList();
    await prefs.setStringList(_cartKey, encoded);
  }

  Future<List<OrderRecord>> loadOrders() async {
    final prefs = await SharedPreferences.getInstance();
    final rawList = prefs.getStringList(_ordersKey) ?? const [];
    final result = <OrderRecord>[];

    for (final item in rawList) {
      try {
        final decoded = jsonDecode(item);
        if (decoded is Map) {
          result.add(OrderRecord.fromJson(Map<String, dynamic>.from(decoded)));
        }
      } catch (_) {}
    }
    return result;
  }

  Future<void> saveOrders(List<OrderRecord> orders) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = orders.map((o) => jsonEncode(o.toJson())).toList();
    await prefs.setStringList(_ordersKey, encoded);
  }

  Future<UserAccountState> loadAccount() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_accountKey);
    if (raw == null || raw.isEmpty) {
      return UserAccountState.defaultAccount();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return UserAccountState.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return UserAccountState.defaultAccount();
  }

  Future<void> saveAccount(UserAccountState account) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accountKey, jsonEncode(account.toJson()));
  }

  Future<CatalogSource> loadSelectedSource() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_sourceKey);
    switch (saved) {
      case 'wantApi':
        return CatalogSource.wantApi;
      case 'fakeStore':
        return CatalogSource.fakeStore;
      case 'dummyJson':
        return CatalogSource.dummyJson;
      case 'allCombined':
      default:
        return CatalogSource.allCombined;
    }
  }

  Future<void> saveSelectedSource(CatalogSource source) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sourceKey, source.name);
  }
}