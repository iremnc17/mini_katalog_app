import 'package:flutter/material.dart';
import 'models/product.dart';
import 'services/api_service.dart';
import 'services/storage_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MiniKatalogApp());
}

class MiniKatalogApp extends StatelessWidget {
  const MiniKatalogApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seedColor = Color(0xFF4F46E5);
    return MaterialApp(
      title: 'Mini Katalog',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seedColor,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF6F7FB),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFE6E8F0)),
          ),
        ),
      ),
      home: const KatalogHomePage(),
    );
  }
}

String? _formatOriginalPrice(Product product) {
  final discount = product.discountPercentage;
  if (discount == null ||
      discount < 1.0 ||
      discount >= 99.0 ||
      product.price <= 0) {
    return null;
  }
  final original = product.price / (1.0 - (discount / 100.0));
  return '\$${original.toStringAsFixed(2)}';
}

class KatalogHomePage extends StatefulWidget {
  const KatalogHomePage({super.key});

  @override
  State<KatalogHomePage> createState() => _KatalogHomePageState();
}

class _KatalogHomePageState extends State<KatalogHomePage> {
  final ApiService _apiService = ApiService();
  final StorageService _storageService = StorageService();
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _catalogScrollController = ScrollController();
  final GlobalKey _gridSectionKey = GlobalKey();

  static const double _premiumDiscountRate = 0.15;

  int _currentTab = 0;
  bool _isLoading = true;
  String? _errorMessage;
  CatalogSource _selectedSource = CatalogSource.allCombined;
  String _selectedCategory = 'Tümü';
  bool _onlyDiscounted = false;
  String _searchQuery = '';

  List<Product> _products = [];
  List<Product> _favorites = [];
  List<CartItem> _cart = [];
  List<OrderRecord> _orders = [];
  UserAccountState _account = UserAccountState.defaultAccount();

  @override
  void initState() {
    super.initState();
    _initApp();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _catalogScrollController.dispose();
    super.dispose();
  }

  Future<void> _initApp() async {
    final savedSource = await _storageService.loadSelectedSource();
    final savedFavorites = await _storageService.loadFavorites();
    final savedCart = await _storageService.loadCart();
    final savedOrders = await _storageService.loadOrders();
    final savedAccount = await _storageService.loadAccount();

    if (!mounted) return;
    setState(() {
      _selectedSource = savedSource;
      _favorites = savedFavorites;
      _cart = savedCart;
      _orders = savedOrders;
      _account = savedAccount;
    });

    await _loadProducts(source: savedSource);
  }

  Future<void> _loadProducts({CatalogSource? source}) async {
    final targetSource = source ?? _selectedSource;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _selectedSource = targetSource;
      _selectedCategory = 'Tümü';
      _onlyDiscounted = false;
    });

    await _storageService.saveSelectedSource(targetSource);

    try {
      final items = await _apiService.fetchProducts(source: targetSource);
      if (!mounted) return;
      setState(() {
        _products = items;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Ürünler yüklenirken bir sorun oluştu: $e';
        _isLoading = false;
      });
    }
  }

  bool _isFavorite(Product product) =>
      _favorites.any((item) => item.uniqueKey == product.uniqueKey);

  Future<void> _toggleFavorite(Product product) async {
    final exists = _isFavorite(product);
    final updated = List<Product>.from(_favorites);
    if (exists) {
      updated.removeWhere((item) => item.uniqueKey == product.uniqueKey);
    } else {
      updated.insert(0, product);
    }

    setState(() => _favorites = updated);
    await _storageService.saveFavorites(updated);

    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          exists
              ? '${product.name} favorilerden çıkarıldı.'
              : '${product.name} favorilere eklendi.',
        ),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  Future<void> _addToCart(Product product) async {
    final updated = List<CartItem>.from(_cart);
    final index = updated.indexWhere(
      (item) => item.product.uniqueKey == product.uniqueKey,
    );

    if (index >= 0) {
      updated[index] = updated[index].copyWith(
        quantity: updated[index].quantity + 1,
      );
    } else {
      updated.add(CartItem(product: product, quantity: 1));
    }

    setState(() => _cart = updated);
    await _storageService.saveCart(updated);

    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${product.name} sepete eklendi.'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  Future<void> _updateCartQuantity(String uniqueKey, int delta) async {
    final updated = List<CartItem>.from(_cart);
    final index =
        updated.indexWhere((item) => item.product.uniqueKey == uniqueKey);
    if (index < 0) return;

    final nextQty = updated[index].quantity + delta;
    if (nextQty <= 0) {
      updated.removeAt(index);
    } else {
      updated[index] = updated[index].copyWith(quantity: nextQty);
    }

    setState(() => _cart = updated);
    await _storageService.saveCart(updated);
  }

  Future<void> _clearCartOnly() async {
    setState(() => _cart = []);
    await _storageService.saveCart([]);
  }

  Future<void> _completeOrder() async {
    if (_cart.isEmpty) return;

    final subtotal = _cartSubtotal;
    final discount = _premiumDiscountAmount;
    final finalAmount = _cartFinalTotal;
    final earned = _estimatedEarnedPoints;

    final newOrder = OrderRecord(
      orderId:
          'MK-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      createdAt: DateTime.now(),
      items: List<CartItem>.from(_cart),
      subtotal: subtotal,
      premiumDiscount: discount,
      finalTotal: finalAmount,
      earnedPoints: earned,
    );

    final updatedOrders = [newOrder, ..._orders];
    final updatedAccount = _account.copyWith(
      premiumPoints: _account.premiumPoints + earned,
    );

    setState(() {
      _orders = updatedOrders;
      _account = updatedAccount;
      _cart = [];
    });

    await _storageService.saveOrders(updatedOrders);
    await _storageService.saveAccount(updatedAccount);
    await _storageService.saveCart([]);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Siparişiniz oluşturuldu! +$earned Premium Puan kazandınız.',
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _togglePremiumMembership(bool value) async {
    final updated = _account.copyWith(isPremium: value);
    setState(() => _account = updated);
    await _storageService.saveAccount(updated);
  }

  Future<void> _editAccountDialog() async {
    final nameCtrl = TextEditingController(text: _account.fullName);
    final emailCtrl = TextEditingController(text: _account.email);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hesap Bilgilerini Düzenle'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Ad Soyad',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: emailCtrl,
              decoration: const InputDecoration(
                labelText: 'E-posta',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final updated = _account.copyWith(
        fullName: nameCtrl.text.trim().isEmpty
            ? _account.fullName
            : nameCtrl.text.trim(),
        email: emailCtrl.text.trim().isEmpty
            ? _account.email
            : emailCtrl.text.trim(),
      );
      setState(() => _account = updated);
      await _storageService.saveAccount(updated);
    }

    nameCtrl.dispose();
    emailCtrl.dispose();
  }

  void _jumpToDiscountedProducts() {
    setState(() {
      _selectedCategory = 'Tümü';
      _onlyDiscounted = true;
    });
    final ctx = _gridSectionKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
    }
  }

  List<String> get _categories {
    final set = <String>{'Tümü'};
    for (final p in _products) {
      if (p.category.trim().isNotEmpty) {
        set.add(p.category.trim());
      }
    }
    return set.toList();
  }

  List<Product> get _discountedProducts {
    final list = _products
        .where((p) => (p.discountPercentage ?? 0) >= 8.0)
        .toList()
      ..sort(
        (a, b) => (b.discountPercentage ?? 0)
            .compareTo(a.discountPercentage ?? 0),
      );
    return list;
  }

  List<Product> get _recommendedProducts {
    final list = List<Product>.from(_products)
      ..sort(
        (a, b) => _effectiveRating(b).compareTo(_effectiveRating(a)),
      );
    return list.take(8).toList();
  }

  List<Product> get _filteredProducts {
    return _products.where((p) {
      final matchesCategory =
          _selectedCategory == 'Tümü' || p.category == _selectedCategory;
      final matchesDiscount =
          !_onlyDiscounted || (p.discountPercentage ?? 0) >= 8.0;
      return matchesCategory &&
          matchesDiscount &&
          p.matchesSearch(_searchQuery);
    }).toList();
  }

  int get _cartTotalCount =>
      _cart.fold<int>(0, (sum, item) => sum + item.quantity);

  double get _cartSubtotal =>
      _cart.fold<double>(0.0, (sum, item) => sum + item.lineTotal);

  double get _premiumDiscountAmount =>
      _account.isPremium ? _cartSubtotal * _premiumDiscountRate : 0.0;

  double get _cartFinalTotal =>
      (_cartSubtotal - _premiumDiscountAmount).clamp(0.0, double.infinity);

  int get _estimatedEarnedPoints =>
      (_cartFinalTotal * (_account.isPremium ? 10 : 3)).round();

  static double _effectiveRating(Product p) {
    if (p.ratingRate != null && p.ratingRate! > 0) return p.ratingRate!;
    return 4.6 + ((p.id % 4) * 0.1);
  }

  Future<void> _openProductDetail(Product product) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ProductDetailPage(
          product: product,
          effectiveRating: _effectiveRating(product),
          isFavorite: () => _isFavorite(product),
          onToggleFavorite: () => _toggleFavorite(product),
          onAddToCart: () => _addToCart(product),
        ),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildCatalogTab(),
      _buildFavoritesTab(),
      _buildCartTab(),
      _buildAccountTab(),
    ];

    final titles = [
      'Mini Katalog',
      'Favorilerim (${_favorites.length})',
      'Sepetim ($_cartTotalCount)',
      'Hesabım',
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Text(
              titles[_currentTab],
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (_account.isPremium) ...[
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.workspace_premium,
                        size: 13, color: Colors.white),
                    SizedBox(width: 3),
                    Text(
                      'PREMIUM',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        centerTitle: false,
        actions: [
          if (_currentTab == 0)
            IconButton(
              tooltip: 'Yenile',
              onPressed: () => _loadProducts(),
              icon: const Icon(Icons.refresh_rounded),
            ),
          if (_currentTab == 2 && _cart.isNotEmpty)
            IconButton(
              tooltip: 'Sepeti Temizle',
              onPressed: _clearCartOnly,
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: pages[_currentTab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentTab,
        onDestinationSelected: (idx) => setState(() => _currentTab = idx),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront),
            label: 'Katalog',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _favorites.isNotEmpty,
              label: Text('${_favorites.length}'),
              child: const Icon(Icons.favorite_border),
            ),
            selectedIcon: Badge(
              isLabelVisible: _favorites.isNotEmpty,
              label: Text('${_favorites.length}'),
              child: const Icon(Icons.favorite),
            ),
            label: 'Favoriler',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _cartTotalCount > 0,
              label: Text('$_cartTotalCount'),
              child: const Icon(Icons.shopping_bag_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: _cartTotalCount > 0,
              label: Text('$_cartTotalCount'),
              child: const Icon(Icons.shopping_bag),
            ),
            label: 'Sepet',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Hesabım',
          ),
        ],
      ),
    );
  }

  Widget _buildCatalogTab() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off_rounded, size: 48),
              const SizedBox(height: 12),
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => _loadProducts(),
                icon: const Icon(Icons.refresh),
                label: const Text('Tekrar Dene'),
              ),
            ],
          ),
        ),
      );
    }

    final items = _filteredProducts;
    final discounted = _discountedProducts;
    final recommended = _recommendedProducts;

    return RefreshIndicator(
      onRefresh: () => _loadProducts(),
      child: ListView(
        controller: _catalogScrollController,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _buildPromoBanner(),
          const SizedBox(height: 14),
          TextField(
            controller: _searchController,
            onChanged: (val) => setState(() => _searchQuery = val),
            decoration: InputDecoration(
              hintText: 'Ürün, marka veya kategori ara (ör: rimel, ruj)...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE6E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE6E8F0)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return FilterChip(
                    avatar: const Icon(Icons.local_offer_rounded,
                        size: 16, color: Colors.deepOrange),
                    label: const Text('İndirimliler'),
                    selected: _onlyDiscounted,
                    onSelected: (val) => setState(() => _onlyDiscounted = val),
                  );
                }
                final cat = _categories[index - 1];
                final selected = !_onlyDiscounted && cat == _selectedCategory;
                return ChoiceChip(
                  label: Text(cat),
                  selected: selected,
                  onSelected: (_) => setState(() {
                    _onlyDiscounted = false;
                    _selectedCategory = cat;
                  }),
                );
              },
            ),
          ),
          if (_searchQuery.trim().isEmpty &&
              _selectedCategory == 'Tümü' &&
              !_onlyDiscounted) ...[
            if (discounted.isNotEmpty) ...[
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.local_fire_department_rounded,
                          color: Colors.deepOrange, size: 20),
                      SizedBox(width: 6),
                      Text(
                        'İndirimli Fırsat Ürünleri',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: _jumpToDiscountedProducts,
                    child: const Text('Tüm İndirimliler →'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 226,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: discounted.take(8).length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final product = discounted[index];
                    return SizedBox(
                      width: 160,
                      child: _ProductGridCard(
                        product: product,
                        effectiveRating: _effectiveRating(product),
                        isFavorite: _isFavorite(product),
                        onTap: () => _openProductDetail(product),
                        onToggleFavorite: () => _toggleFavorite(product),
                        onAddToCart: () => _addToCart(product),
                      ),
                    );
                  },
                ),
              ),
            ],
            if (recommended.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Row(
                children: [
                  Icon(Icons.auto_awesome_rounded,
                      color: Color(0xFF4F46E5), size: 19),
                  SizedBox(width: 6),
                  Text(
                    'Sizin İçin Önerilenler',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 226,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: recommended.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final product = recommended[index];
                    return SizedBox(
                      width: 160,
                      child: _ProductGridCard(
                        product: product,
                        effectiveRating: _effectiveRating(product),
                        isFavorite: _isFavorite(product),
                        onTap: () => _openProductDetail(product),
                        onToggleFavorite: () => _toggleFavorite(product),
                        onAddToCart: () => _addToCart(product),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
          const SizedBox(height: 18),
          Row(
            key: _gridSectionKey,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _onlyDiscounted
                    ? 'İndirimli Ürünler (${items.length})'
                    : '${items.length} ürün listeleniyor',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              if (_selectedCategory != 'Tümü' ||
                  _searchQuery.isNotEmpty ||
                  _onlyDiscounted)
                TextButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() {
                      _selectedCategory = 'Tümü';
                      _onlyDiscounted = false;
                      _searchQuery = '';
                    });
                  },
                  child: const Text('Filtreleri Sıfırla'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Text('Aramanızla eşleşen ürün bulunamadı.'),
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.58,
              ),
              itemBuilder: (context, index) {
                final product = items[index];
                return _ProductGridCard(
                  product: product,
                  effectiveRating: _effectiveRating(product),
                  isFavorite: _isFavorite(product),
                  onTap: () => _openProductDetail(product),
                  onToggleFavorite: () => _toggleFavorite(product),
                  onAddToCart: () => _addToCart(product),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildPromoBanner() {
    return Container(
      height: 138,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF312E81), Color(0xFF4F46E5), Color(0xFF0EA5E9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Opacity(
              opacity: 0.28,
              child: Image.network(
                ApiService.wantBannerUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'GIFT STORE • İNDİRİM GÜNLERİ',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Seçili Ürünlerde Büyük İndirim!',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 30,
                    child: FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF312E81),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: _jumpToDiscountedProducts,
                      icon: const Icon(Icons.local_offer, size: 15),
                      label: const Text(
                        'İndirimli Ürünlere Git',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFavoritesTab() {
    if (_favorites.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.favorite_border, size: 54, color: Colors.grey),
              SizedBox(height: 12),
              Text(
                'Henüz favori ürününüz yok.',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              SizedBox(height: 6),
              Text(
                'Beğendiğiniz ürünlerin kalp ikonuna basarak buraya ekleyebilirsiniz.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _favorites.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final product = _favorites[index];
        return Card(
          child: ListTile(
            onTap: () => _openProductDetail(product),
            contentPadding: const EdgeInsets.all(10),
            leading: _ProductThumb(imageUrl: product.image, size: 60),
            title: Text(
              product.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              '★ ${_effectiveRating(product).toStringAsFixed(1)} • ${product.category} • ${product.formattedPrice}',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Sepete Ekle',
                  onPressed: () => _addToCart(product),
                  icon: const Icon(Icons.add_shopping_cart_rounded),
                ),
                IconButton(
                  tooltip: 'Favoriden Çıkar',
                  onPressed: () => _toggleFavorite(product),
                  icon: const Icon(Icons.favorite, color: Colors.redAccent),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCartTab() {
    if (_cart.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.shopping_bag_outlined, size: 54, color: Colors.grey),
              SizedBox(height: 12),
              Text(
                'Sepetiniz şu an boş.',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              SizedBox(height: 6),
              Text(
                'Katalogdan veya favorilerden ürün ekleyerek alışverişe başlayın.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        if (_account.isPremium)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFEF3C7), Color(0xFFFDE68A)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFF59E0B)),
            ),
            child: Row(
              children: [
                const Icon(Icons.workspace_premium,
                    color: Color(0xFFB45309), size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Premium üyeye özel sepette %15 indirim uygulandı! (\$${_premiumDiscountAmount.toStringAsFixed(2)} kazanç + $_estimatedEarnedPoints Puan)',
                    style: const TextStyle(
                      color: Color(0xFF78350F),
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFEEF2FF),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFC7D2FE)),
            ),
            child: Row(
              children: [
                const Icon(Icons.stars_rounded, color: Color(0xFF4F46E5)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Premium üye olarak bu sepette \$${(_cartSubtotal * _premiumDiscountRate).toStringAsFixed(2)} ekstra indirim kazanın!',
                    style: const TextStyle(
                      color: Color(0xFF312E81),
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => _togglePremiumMembership(true),
                  child: const Text('Aktif Et'),
                ),
              ],
            ),
          ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            itemCount: _cart.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = _cart[index];
              final product = item.product;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      _ProductThumb(imageUrl: product.image, size: 64),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              product.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Birim: ${product.formattedPrice}  •  Ara: \$${item.lineTotal.toStringAsFixed(2)}',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          IconButton.filledTonal(
                            visualDensity: VisualDensity.compact,
                            onPressed: () =>
                                _updateCartQuantity(product.uniqueKey, -1),
                            icon: const Icon(Icons.remove, size: 18),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              '${item.quantity}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          IconButton.filledTonal(
                            visualDensity: VisualDensity.compact,
                            onPressed: () =>
                                _updateCartQuantity(product.uniqueKey, 1),
                            icon: const Icon(Icons.add, size: 18),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Color(0xFFE6E8F0))),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Ara Toplam',
                    style: TextStyle(color: Colors.grey.shade700),
                  ),
                  Text(
                    '\$${_cartSubtotal.toStringAsFixed(2)}',
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      decoration: _account.isPremium
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                ],
              ),
              if (_account.isPremium) ...[
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Premium Üye İndirimi (%15)',
                      style: TextStyle(
                        color: Color(0xFFB45309),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '-\$${_premiumDiscountAmount.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: Color(0xFFB45309),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Ödenecek Tutar',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '\$${_cartFinalTotal.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _completeOrder,
                  icon: const Icon(Icons.check_circle_outline),
                  label: Text(
                    'Siparişi Tamamla (+$_estimatedEarnedPoints Puan)',
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAccountTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor:
                      Theme.of(context).colorScheme.primaryContainer,
                  child: Text(
                    _account.fullName.isNotEmpty
                        ? _account.fullName[0].toUpperCase()
                        : 'Ü',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _account.fullName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _account.email,
                        style: TextStyle(
                          color: Colors.grey.shade700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Profili Düzenle',
                  onPressed: _editAccountDialog,
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              colors: [Color(0xFF1E1B4B), Color(0xFF4338CA)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.workspace_premium,
                          color: Color(0xFFFBBF24), size: 24),
                      SizedBox(width: 8),
                      Text(
                        'Mini Katalog Premium',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  Switch(
                    value: _account.isPremium,
                    activeThumbColor: const Color(0xFFFBBF24),
                    onChanged: _togglePremiumMembership,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Biriken Premium Puanınız',
                        style: TextStyle(color: Colors.white70, fontSize: 12.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_account.premiumPoints} Puan',
                        style: const TextStyle(
                          color: Color(0xFFFBBF24),
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _account.isPremium
                          ? 'Sepette %15 İndirim Aktif'
                          : 'Üyelik Pasif',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Sipariş Geçmişim (${_orders.length})',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (_orders.isNotEmpty)
              Text(
                'Toplam ${_orders.length} sipariş',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (_orders.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(Icons.receipt_long_outlined,
                      size: 44, color: Colors.grey.shade500),
                  const SizedBox(height: 10),
                  const Text(
                    'Henüz tamamlanmış siparişiniz yok.',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Sepet sekmesinden sipariş verdiğinizde burada görüntülenecektir.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          ..._orders.map((order) {
            final dateStr =
                '${order.createdAt.day.toString().padLeft(2, '0')}.${order.createdAt.month.toString().padLeft(2, '0')}.${order.createdAt.year} '
                '${order.createdAt.hour.toString().padLeft(2, '0')}:${order.createdAt.minute.toString().padLeft(2, '0')}';

            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Sipariş #${order.orderId}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'Tamamlandı',
                            style: TextStyle(
                              color: Color(0xFF15803D),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$dateStr • ${order.totalItemCount} ürün',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                    const Divider(height: 16),
                    ...order.items.map(
                      (ci) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${ci.product.name} (x${ci.quantity})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            Text(
                              '\$${ci.lineTotal.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '+${order.earnedPoints} Premium Puan',
                          style: const TextStyle(
                            color: Color(0xFFB45309),
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                        Text(
                          'Ödenen: \$${order.finalTotal.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _ProductGridCard extends StatelessWidget {
  final Product product;
  final double effectiveRating;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;
  final VoidCallback onAddToCart;

  const _ProductGridCard({
    required this.product,
    required this.effectiveRating,
    required this.isFavorite,
    required this.onTap,
    required this.onToggleFavorite,
    required this.onAddToCart,
  });

  @override
  Widget build(BuildContext context) {
    final discount = product.discountPercentage ?? 0;
    final hasDiscount = discount >= 8.0;
    final originalPriceText = _formatOriginalPrice(product);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: _ProductThumb(imageUrl: product.image),
                    ),
                    if (hasDiscount)
                      Positioned(
                        top: 4,
                        left: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.deepOrange,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '%${discount.round()}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Material(
                        color: Colors.white.withValues(alpha: 0.92),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: onToggleFavorite,
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Icon(
                              isFavorite
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              size: 17,
                              color: isFavorite
                                  ? Colors.redAccent
                                  : Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      product.category.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.primary,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                  const Icon(Icons.star_rounded,
                      color: Colors.amber, size: 15),
                  const SizedBox(width: 2),
                  Text(
                    effectiveRating.toStringAsFixed(1),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (originalPriceText != null)
                        Text(
                          originalPriceText,
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                            decoration: TextDecoration.lineThrough,
                            height: 1.1,
                          ),
                        ),
                      Text(
                        product.formattedPrice,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14.5,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                  InkWell(
                    onTap: onAddToCart,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.add_shopping_cart,
                        size: 16,
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductThumb extends StatelessWidget {
  final String imageUrl;
  final double? size;

  const _ProductThumb({
    required this.imageUrl,
    this.size,
  });

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFF0F2F8),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.inventory_2_outlined, color: Colors.grey),
    );

    if (imageUrl.isEmpty) return placeholder;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: size,
        height: size,
        color: const Color(0xFFF8F9FC),
        child: Image.network(
          imageUrl,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => placeholder,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            );
          },
        ),
      ),
    );
  }
}

class ProductDetailPage extends StatefulWidget {
  final Product product;
  final double effectiveRating;
  final bool Function() isFavorite;
  final Future<void> Function() onToggleFavorite;
  final Future<void> Function() onAddToCart;

  const ProductDetailPage({
    super.key,
    required this.product,
    required this.effectiveRating,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onAddToCart,
  });

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final gallery = product.galleryImages.isNotEmpty
        ? product.galleryImages
        : [product.image];
    final originalPriceText = _formatOriginalPrice(product);
    final fav = widget.isFavorite();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          product.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: fav ? 'Favoriden Çıkar' : 'Favorilere Ekle',
            onPressed: () async {
              await widget.onToggleFavorite();
              if (mounted) setState(() {});
            },
            icon: Icon(
              fav ? Icons.favorite : Icons.favorite_border,
              color: fav ? Colors.redAccent : null,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        children: [
          SizedBox(
            height: 230,
            child: PageView.builder(
              itemCount: gallery.length,
              itemBuilder: (_, idx) => _ProductThumb(imageUrl: gallery[idx]),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Chip(label: Text(product.category)),
              const SizedBox(width: 8),
              if (product.brand != null) Chip(label: Text(product.brand!)),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (originalPriceText != null)
                    Text(
                      originalPriceText,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade500,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                  Text(
                    product.formattedPrice,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            product.name,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (product.tagline.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              product.tagline,
              style: TextStyle(
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            product.description,
            style: const TextStyle(height: 1.45),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.star_rounded, color: Colors.amber, size: 22),
              const SizedBox(width: 4),
              Text(
                '${widget.effectiveRating.toStringAsFixed(1)} / 5.0',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (product.stock != null) ...[
                const SizedBox(width: 16),
                Text('Stok: ${product.stock}'),
              ],
              if (product.availabilityStatus != null) ...[
                const SizedBox(width: 12),
                Text(
                  product.availabilityStatus!,
                  style: TextStyle(color: Colors.grey.shade700),
                ),
              ],
            ],
          ),
          if (product.specs.isNotEmpty) ...[
            const SizedBox(height: 18),
            const Text(
              'Özellikler',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            ...product.specs.entries.map(
              (e) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      e.key,
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                    Flexible(
                      child: Text(
                        e.value,
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (product.shippingInformation != null ||
              product.warrantyInformation != null ||
              product.returnPolicy != null) ...[
            const SizedBox(height: 16),
            if (product.shippingInformation != null)
              Text('Kargo: ${product.shippingInformation}'),
            if (product.warrantyInformation != null)
              Text('Garanti: ${product.warrantyInformation}'),
            if (product.returnPolicy != null)
              Text('İade: ${product.returnPolicy}'),
          ],
          if (product.reviews.isNotEmpty) ...[
            const SizedBox(height: 18),
            const Text(
              'Kullanıcı Yorumları',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            ...product.reviews.map(
              (rev) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            rev.reviewerName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text('★ ${rev.rating}'),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(rev.comment),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: Row(
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  await widget.onToggleFavorite();
                  if (mounted) setState(() {});
                },
                icon: Icon(
                  fav ? Icons.favorite : Icons.favorite_border,
                  color: fav ? Colors.redAccent : null,
                ),
                label: Text(fav ? 'Favoride' : 'Favorile'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    await widget.onAddToCart();
                    if (context.mounted) {
                      Navigator.of(context).pop();
                    }
                  },
                  icon: const Icon(Icons.add_shopping_cart),
                  label: const Text('Sepete Ekle'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}