import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../parent/presentation/providers/parent_dashboard_provider.dart';
import '../../../../shared/widgets/admin/admin_scaffold.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../widgets/store_product_form_dialog.dart';

/// School Store landing page shared by school admins, parents, teachers and students.
class StorePage extends ConsumerStatefulWidget {
  const StorePage({super.key, required this.role});
  final String role;

  @override
  ConsumerState<StorePage> createState() => _StorePageState();
}

class _StorePageState extends ConsumerState<StorePage> {
  final GlobalKey<ScaffoldState> _storeScaffoldKey =
      GlobalKey<ScaffoldState>();
  final Dio _dio = DioClient.instance.client;
  final Map<String, int> _cart = {};
  final Map<String, String> _cartItemIds = {};
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _orders = [];
  bool _loading = true;
  bool _showOrders = false;
  bool _initialCartRequested = false;
  bool _needsLogin = false;
  String? _selectedChild;
  String? _error;
  final Map<String, String> _selectedVariantByProduct = {};

  bool get _isAdmin => widget.role == 'ADMIN';
  bool get _isParent => widget.role == 'PARENT';
  bool get _isTeacher => widget.role == 'TEACHER';
  bool get _canOrder => _isParent;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  num? _number(dynamic value) {
    if (value is num) return value;
    if (value is String) return num.tryParse(value.trim());
    return null;
  }

  List<Map<String, dynamic>> _list(dynamic value) {
    final raw = value is Map ? (value['data'] ?? value['items']) : value;
    return raw is List ? raw.whereType<Map>().map(_map).toList() : [];
  }

  Future<void> _loadProducts() async {
    setState(() {
      _loading = true;
      _error = null;
      _needsLogin = false;
      _showOrders = false;
    });
    try {
      final response = await _dio
          .get(_isAdmin ? '/store/admin/products' : '/store/products');
      if (!mounted) return;
      setState(() {
        _products = _list(response.data);
        _loading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = DioClient.handleError(e).toString();
        _needsLogin = e.response?.statusCode == 401;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _loadOrders() async {
    setState(() {
      _loading = true;
      _error = null;
      _needsLogin = false;
      _showOrders = true;
    });
    try {
      final response = await _dio.get('/store/orders');
      if (!mounted) return;
      setState(() {
        _orders = _list(response.data);
        _loading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = DioClient.handleError(e).toString();
        _needsLogin = e.response?.statusCode == 401;
        _loading = false;
      });
    }
  }

  Future<void> _cancelOrder(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel this order?'),
        content: const Text(
          'This will cancel the order and return the reserved items to stock.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep order'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Cancel order'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _dio.post('/store/orders/$id/cancel');
      if (!mounted) return;
      _message('Order cancelled.');
      await _loadOrders();
    } on DioException catch (e) {
      if (mounted) _message(DioClient.handleError(e).toString());
    }
  }

  Future<void> _createOrder() async {
    final childId = _selectedChild;
    if (childId == null) {
      _message('Select the student first.');
      return;
    }
    if (_cart.isEmpty) {
      _message('Add items to your cart first.');
      return;
    }
    try {
      await _dio.post('/store/orders', data: {
        'childId': childId,
        'items': _cart.entries
            .map((e) => {'variantId': e.key, 'quantity': e.value})
            .toList(),
      });
      if (!mounted) return;
      setState(() {
        _cart.clear();
        _cartItemIds.clear();
      });
      _message('Order placed. The school will review it.');
      await _loadOrders();
    } on DioException catch (e) {
      _message(DioClient.handleError(e).toString());
    }
  }

  Future<void> _loadCartForChild(String childId) async {
    try {
      final response =
          await _dio.get('/store/cart', queryParameters: {'childId': childId});
      final data = _map(response.data is Map
          ? (response.data['data'] ?? response.data)
          : response.data);
      final items =
          (data['items'] as List? ?? []).whereType<Map>().map(_map).toList();
      if (!mounted || _selectedChild != childId) return;
      setState(() {
        _cart.clear();
        _cartItemIds.clear();
        for (final item in items) {
          final variantId = '${item['variantId']}';
          _cart[variantId] = (_number(item['quantity']) ?? 0).toInt();
          _cartItemIds[variantId] = '${item['id']}';
        }
      });
    } on DioException catch (e) {
      _message(DioClient.handleError(e).toString());
    }
  }

  Future<void> _addCartQuantity(String variantId) async {
    final childId = _selectedChild;
    if (childId == null) {
      _message('Select the student first.');
      return;
    }
    try {
      final response = await _dio.post('/store/cart/items',
          data: {'childId': childId, 'variantId': variantId, 'quantity': 1});
      final item = _map(response.data is Map
          ? (response.data['data'] ?? response.data)
          : response.data);
      if (!mounted) return;
      setState(() {
        _cart[variantId] =
            (_number(item['quantity']) ?? ((_cart[variantId] ?? 0) + 1))
                .toInt();
        _cartItemIds[variantId] = '${item['id']}';
      });
    } on DioException catch (e) {
      _message(DioClient.handleError(e).toString());
    }
  }

  Future<void> _removeCartQuantity(String variantId) async {
    final itemId = _cartItemIds[variantId];
    if (itemId == null) {
      setState(() => _cart.remove(variantId));
      return;
    }
    final current = _cart[variantId] ?? 0;
    try {
      if (current <= 1) {
        await _dio.delete('/store/cart/items/$itemId');
        if (mounted) {
          setState(() {
            _cart.remove(variantId);
            _cartItemIds.remove(variantId);
          });
        }
      } else {
        await _dio.patch('/store/cart/items/$itemId',
            data: {'quantity': current - 1});
        if (mounted) setState(() => _cart[variantId] = current - 1);
      }
    } on DioException catch (e) {
      _message(DioClient.handleError(e).toString());
    }
  }

  Future<void> _createProduct() async {
    final form = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const StoreProductFormDialog(),
    );
    if (form == null) return;
    try {
      await _saveProductImage(form);
      await _dio.post('/store/admin/products', data: form);
      _message('Product added to the school store.');
      await _loadProducts();
    } on DioException catch (e) {
      _message(DioClient.handleError(e).toString());
    }
  }

  Future<void> _saveProductImage(Map<String, dynamic> form) async {
    final image = form.remove('_imageFile') as XFile?;
    final bytes = form.remove('_imageBytes');
    if (image == null || bytes is! List<int>) return;
    final extension = image.name.split('.').last.toLowerCase();
    final subtype = switch (extension) {
      'png' => 'png',
      'webp' => 'webp',
      _ => 'jpeg',
    };
    final response = await _dio.post(
      '/store/admin/upload-image',
      data: FormData.fromMap({
        'file': MultipartFile.fromBytes(
          bytes,
          filename: image.name,
          contentType: MediaType('image', subtype),
        ),
      }),
    );
    final uploaded = _map(response.data);
    final url = uploaded['publicUrl']?.toString();
    if (url == null || url.isEmpty) {
      throw DioException(
        requestOptions: RequestOptions(path: '/store/admin/upload-image'),
        message: 'Image upload did not return a public URL.',
      );
    }
    form['imageUrls'] = [url];
  }

  Future<void> _updateOrder(String id, String status) async {
    try {
      await _dio.patch('/store/admin/orders/$id', data: {'status': status});
      _message('Order updated.');
      await _loadOrders();
    } on DioException catch (e) {
      _message(DioClient.handleError(e).toString());
    }
  }

  Future<void> _adjustStock(Map<String, dynamic> variant) async {
    final delta = TextEditingController();
    final reason = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('Adjust stock'),
              content: Form(
                  key: formKey,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('Current stock: ${variant['stockQuantity'] ?? 0}'),
                    const SizedBox(height: 12),
                    _input(delta, 'Change (+ add, − remove)', number: true),
                    _input(reason, 'Reason'),
                  ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () {
                      if (formKey.currentState!.validate()) {
                        Navigator.pop(context, true);
                      }
                    },
                    child: const Text('Save'))
              ],
            ));
    if (accepted != true) return;
    try {
      await _dio.post('/store/admin/variants/${variant['id']}/stock',
          data: {'delta': int.parse(delta.text), 'reason': reason.text.trim()});
      _message('Stock updated.');
      await _loadProducts();
    } on DioException catch (e) {
      _message(DioClient.handleError(e).toString());
    } on FormatException {
      _message('Enter a whole number for the stock change.');
    }
  }

  Future<void> _editProduct(Map<String, dynamic> product) async {
    final form = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => StoreProductFormDialog(product: product),
    );
    if (form == null) return;
    try {
      await _saveProductImage(form);
      await _dio.patch('/store/admin/products/${product['id']}', data: form);
      _message('Product details saved.');
      await _loadProducts();
    } on DioException catch (e) {
      _message(DioClient.handleError(e).toString());
    }
  }

  Future<void> _toggleProduct(Map<String, dynamic> product) async {
    try {
      final active = product['isActive'] == true;
      await _dio.patch('/store/admin/products/${product['id']}',
          data: {'isActive': !active});
      _message(active
          ? 'Product hidden from the school catalogue.'
          : 'Product published to the school catalogue.');
      await _loadProducts();
    } on DioException catch (e) {
      _message(DioClient.handleError(e).toString());
    }
  }

  Future<void> _deleteProduct(Map<String, dynamic> product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete product?'),
        content: Text(
          'Delete “${product['name'] ?? 'this product'}” from the school store? Products linked to order history or parent carts cannot be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _dio.delete('/store/admin/products/${product['id']}');
      _message('Product deleted.');
      await _loadProducts();
    } on DioException catch (e) {
      _message(DioClient.handleError(e).toString());
    }
  }

  Future<void> _distribute(
      Map<String, dynamic> order, Map<String, dynamic> item) async {
    final remaining = (_number(item['quantity']) ?? 0).toInt() -
        (_number(item['distributedQuantity']) ?? 0).toInt();
    if (remaining <= 0) return;
    try {
      await _dio.post('/store/teacher/orders/${order['id']}/distribute',
          data: {'itemId': item['id'], 'quantity': 1});
      _message('One item marked as distributed.');
      await _loadOrders();
    } on DioException catch (e) {
      _message(DioClient.handleError(e).toString());
    }
  }

  Widget _input(TextEditingController controller, String label,
          {bool required = true, bool number = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
            controller: controller,
            keyboardType: number
                ? const TextInputType.numberWithOptions(decimal: true)
                : TextInputType.text,
            validator: required
                ? (v) => v == null || v.trim().isEmpty ? 'Required' : null
                : null,
            decoration: InputDecoration(
                labelText: label,
                border: const OutlineInputBorder(),
                isDense: true)),
      );

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _signInAgain() async {
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final children = _isParent ? ref.watch(parentChildrenProvider) : null;
    return Scaffold(
      key: _isAdmin ? null : _storeScaffoldKey,
      drawer: _isAdmin ? null : const AppDrawer(),
      backgroundColor: t.background,
      appBar: AppBar(
        toolbarHeight: 76,
        backgroundColor: t.header,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Open menu',
          onPressed: () {
            if (_isAdmin) {
              AdminScaffold.scaffoldKey.currentState?.openDrawer();
            } else {
              _storeScaffoldKey.currentState?.openDrawer();
            }
          },
          icon: const Icon(Icons.menu_rounded, color: Colors.white),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_isAdmin ? 'School Store Management' : 'School Store',
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w700)),
            Text(
              _isAdmin
                  ? 'Products, stock and orders'
                  : _isTeacher
                      ? 'Assigned class orders and distribution'
                      : _isParent
                          ? 'School essentials for your child'
                          : 'Browse school approved products',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          if (_isAdmin)
            IconButton(
                tooltip: 'Add product',
                onPressed: _createProduct,
                icon: const Icon(Icons.add_box_outlined, color: Colors.white)),
          IconButton(
              tooltip: 'My orders',
              onPressed: _loadOrders,
              icon:
                  const Icon(Icons.receipt_long_outlined, color: Colors.white)),
          IconButton(
              tooltip: 'Refresh',
              onPressed: _showOrders ? _loadOrders : _loadProducts,
              icon: const Icon(Icons.refresh, color: Colors.white)),
        ],
      ),
      body: Column(children: [
        if (_isParent && !_showOrders)
          children!.when(
              data: (items) => _childSelector(items, t),
              loading: () => const LinearProgressIndicator(),
              error: (_, __) =>
                  _hint('Could not load linked students. Try again.')),
        if (!_isAdmin)
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [
                _pill('Products', !_showOrders, () {
                  setState(() => _showOrders = false);
                  _loadProducts();
                }, t),
                const SizedBox(width: 8),
                _pill('My orders', _showOrders, _loadOrders, t),
                const Spacer(),
                if (_canOrder)
                  Text('${_cart.values.fold<int>(0, (a, b) => a + b)} items',
                      style: TextStyle(color: t.textSecondary)),
              ])),
        if (_isAdmin)
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [
                _pill('Products', !_showOrders, _loadProducts, t),
                const SizedBox(width: 8),
                _pill('Orders', _showOrders, _loadOrders, t)
              ])),
        if (_isParent && !_showOrders && _cart.isNotEmpty)
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                      onPressed: _createOrder,
                      icon: const Icon(Icons.shopping_bag_outlined),
                      label: Text(
                          'Place order · ${_cart.values.fold<int>(0, (a, b) => a + b)} items')))),
        Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? _errorPanel(_error!)
                    : _showOrders
                        ? _orderList(t)
                        : _productList(t)),
      ]),
    );
  }

  Widget _childSelector(List<Map<String, dynamic>> children, ThemeTokens t) {
    final valid =
        children.where((c) => (c['id'] ?? c['userId']) != null).toList();
    if (valid.isEmpty) {
      return _hint(
          'No linked student accounts were found. Contact the school to connect a student.');
    }
    _selectedChild ??= (valid.first['id'] ?? valid.first['userId']).toString();
    if (!_initialCartRequested) {
      _initialCartRequested = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedChild != null) {
          _loadCartForChild(_selectedChild!);
        }
      });
    }
    return Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: DropdownButtonFormField<String>(
          initialValue: _selectedChild,
          decoration: const InputDecoration(
              labelText: 'Ordering for',
              prefixIcon: Icon(Icons.child_care),
              border: OutlineInputBorder(),
              isDense: true),
          items: valid.map((c) {
            final id = (c['id'] ?? c['userId']).toString();
            final name = c['name'] ?? c['student']?['name'] ?? 'Student';
            return DropdownMenuItem(value: id, child: Text('$name'));
          }).toList(),
          onChanged: (value) {
            setState(() {
              _selectedChild = value;
              _cart.clear();
              _cartItemIds.clear();
            });
            if (value != null) _loadCartForChild(value);
          },
        ));
  }

  Widget _productList(ThemeTokens t) {
    if (_products.isEmpty) {
      return _empty(
          'No store products yet',
          _isAdmin
              ? 'Add a product and its sizes to publish it to your school.'
              : 'Your school has not published any store items yet.');
    }
    return LayoutBuilder(builder: (context, constraints) {
      final compact = constraints.maxWidth < 420;
      final wide = constraints.maxWidth >= 1000;
      return RefreshIndicator(
        onRefresh: _loadProducts,
        child: GridView.builder(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
          itemCount: _products.length,
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 300,
            mainAxisExtent: wide ? 475 : (compact ? 330 : 365),
            crossAxisSpacing: 12,
            mainAxisSpacing: 14,
          ),
          itemBuilder: (context, index) => _productCard(
            _products[index],
            t,
            imageHeight: wide ? 280 : (compact ? 150 : 210),
          ),
        ),
      );
    });
  }

  Widget _productCard(
    Map<String, dynamic> product,
    ThemeTokens t, {
    required double imageHeight,
  }) {
    final allVariants = (product['variants'] as List? ?? [])
        .whereType<Map>()
        .map(_map)
        .toList();
    final variants = allVariants.where((v) => v['isActive'] != false).toList();
    final choices = variants.isEmpty && _isAdmin ? allVariants : variants;
    final productId = '${product['id']}';
    final selectedId = _selectedVariantByProduct[productId];
    Map<String, dynamic>? selected;
    for (final variant in choices) {
      if ('${variant['id']}' == selectedId) {
        selected = variant;
        break;
      }
    }
    selected ??= choices.isEmpty ? null : choices.first;
    final name = '${product['name'] ?? 'Product'}';
    final selectedVariantId = selected == null ? '' : '${selected['id']}';
    final stock = (_number(selected?['stockQuantity']) ?? 0).toInt();
    final quantity = _cart[selectedVariantId] ?? 0;
    final prices = choices
        .map((variant) => _number(variant['unitPrice'])?.toDouble())
        .whereType<double>()
        .toList();
    final startingPrice = prices.isEmpty
        ? null
        : prices.reduce((a, b) => a < b ? a : b);
    final priceLabel = startingPrice == null
        ? 'Unavailable'
        : '${choices.length > 1 ? 'From ' : ''}₹${startingPrice.toStringAsFixed(startingPrice.truncateToDouble() == startingPrice ? 0 : 2)}';

    return Card(
      clipBehavior: Clip.antiAlias,
      color: t.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              _productImage(product, t, height: imageHeight),
              if (_isAdmin)
                Positioned(
                  right: 4,
                  top: 4,
                  child: Material(
                    color: Colors.white.withValues(alpha: .94),
                    shape: const CircleBorder(),
                    child: PopupMenuButton<String>(
                      tooltip: 'Manage product',
                      padding: EdgeInsets.zero,
                      icon: Icon(Icons.more_vert, color: t.textPrimary),
                      onSelected: (value) {
                        if (value == 'edit') _editProduct(product);
                        if (value == 'toggle') _toggleProduct(product);
                        if (value == 'delete') _deleteProduct(product);
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                            value: 'edit', child: Text('Edit details')),
                        PopupMenuItem(
                          value: 'toggle',
                          child: Text(product['isActive'] == true
                              ? 'Hide from catalogue'
                              : 'Publish to catalogue'),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text(
                            'Delete product',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textSecondary,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(priceLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: t.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 21)),
                  if (choices.length > 1)
                    SizedBox(
                      height: 28,
                      child: DropdownButton<String>(
                        value: selectedVariantId,
                        isExpanded: true,
                        dropdownColor: t.surface,
                        iconEnabledColor: t.primary,
                        style: TextStyle(
                            color: t.textSecondary, fontSize: 11),
                        underline: const SizedBox.shrink(),
                        items: choices
                            .map((v) => DropdownMenuItem(
                                  value: '${v['id']}',
                                  child: Text(
                                      '${v['label'] ?? v['size'] ?? 'Standard'} · ₹${v['unitPrice'] ?? 0}',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: t.textSecondary,
                                          fontSize: 11)),
                                ))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() =>
                                _selectedVariantByProduct[productId] = value);
                          }
                        },
                      ),
                    )
                  else if (selected != null)
                    Text(
                      '${selected['label'] ?? selected['size'] ?? 'Standard'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.textSecondary, fontSize: 11),
                    ),
                  const Spacer(),
                  if (selected == null)
                    Text('No available options',
                        style: TextStyle(color: t.textSecondary, fontSize: 11))
                  else if (_isAdmin)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                      Text('Stock $stock',
                          style: TextStyle(
                              color: t.textSecondary, fontSize: 11)),
                      IconButton(
                        tooltip: 'Adjust stock',
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints.tightFor(
                            width: 30, height: 28),
                        onPressed: () => _adjustStock(selected!),
                        icon: Icon(Icons.inventory_2_outlined,
                            color: t.primary, size: 18),
                      ),
                    ])
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: stock > 0
                              ? const Color(0xFFE8F7EF)
                              : const Color(0xFFFCEAEA),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          stock > 0 ? '$stock in stock' : 'Out of stock',
                          style: TextStyle(
                            color: stock > 0
                                ? const Color(0xFF168653)
                                : Colors.red.shade700,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (_canOrder && stock > 0)
                        quantity == 0
                            ? FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: t.primary,
                                  foregroundColor: Colors.white,
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 7),
                                  minimumSize: const Size(0, 34),
                                ),
                                onPressed: () =>
                                    _addCartQuantity(selectedVariantId),
                                icon: const Icon(Icons.add_shopping_cart,
                                    size: 15),
                                label: const Text('Add to cart',
                                    style: TextStyle(fontSize: 11)),
                              )
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Remove one',
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints.tightFor(
                                        width: 30, height: 30),
                                    onPressed: () =>
                                        _removeCartQuantity(selectedVariantId),
                                    color: t.primary,
                                    icon: const Icon(
                                        Icons.remove_circle_outline,
                                        size: 18),
                                  ),
                                  Text('$quantity',
                                      style: TextStyle(
                                          color: t.textPrimary,
                                          fontWeight: FontWeight.w700)),
                                  IconButton(
                                    tooltip: 'Add one',
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints.tightFor(
                                        width: 30, height: 30),
                                    onPressed: quantity < stock
                                        ? () =>
                                            _addCartQuantity(selectedVariantId)
                                        : null,
                                    color: t.primary,
                                    disabledColor: t.textSecondary,
                                    icon: const Icon(
                                        Icons.add_circle_outline,
                                        size: 18),
                                  ),
                                ],
                              ),
                    ]),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _productImage(Map<String, dynamic> product, ThemeTokens t,
      {required double height}) {
    final urls = product['imageUrls'];
    final url = urls is List && urls.isNotEmpty ? urls.first.toString() : '';
    return SizedBox(
      width: double.infinity,
      height: height,
      child: ColoredBox(
        color: Colors.white,
        child: url.isEmpty
            ? Icon(Icons.checkroom_outlined,
                color: t.primary.withValues(alpha: .55), size: 48)
            : Image.network(url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Icon(
                    Icons.image_not_supported_outlined,
                    color: t.primary.withValues(alpha: .55),
                    size: 40)),
      ),
    );
  }

  Widget _quantityBadge(int quantity, ThemeTokens t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: t.primary.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          'Qty $quantity',
          style: TextStyle(
            color: t.primary,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      );

  Widget _orderList(ThemeTokens t) {
    if (_orders.isEmpty) {
      return _empty(
          'No orders found',
          _isAdmin
              ? 'New parent orders will appear here.'
              : 'Your school store orders will appear here.');
    }
    return RefreshIndicator(
        onRefresh: _loadOrders,
        child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _orders.length,
            itemBuilder: (context, i) {
              final o = _orders[i];
              final orderStatus = _isTeacher &&
                      o['paymentStatus'] == 'PAID' &&
                      o['status'] == 'PENDING'
                  ? 'READY_FOR_PICKUP'
                  : '${o['status'] ?? 'PENDING'}';
              final rawStatus = '${o['status'] ?? 'PENDING'}'.toUpperCase();
              final canParentCancel = _isParent &&
                  o['paymentStatus'] != 'PAID' &&
                  (rawStatus == 'PENDING' || rawStatus == 'APPROVED');
              final items = (o['items'] as List? ?? [])
                  .whereType<Map>()
                  .map(_map)
                  .toList();
              return Card(
                  color: t.surface,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15)),
                  child: Padding(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(
                                  child: Text(
                                      '${o['orderNumber'] ?? 'School Store order'}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700))),
                              _statusChip(orderStatus, t)
                            ]),
                            const SizedBox(height: 6),
                            Text(
                                'Payment: ${o['paymentStatus'] ?? 'UNPAID'}  ·  ₹${o['totalAmount'] ?? '0'}',
                                style: TextStyle(color: t.textSecondary)),
                            if (o['student'] is Map)
                              Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                      'Student: ${o['student']?['name'] ?? 'Student'}',
                                      style: TextStyle(
                                          color: t.textSecondary,
                                          fontSize: 12))),
                            if (o['student'] is Map)
                              _deliveryDetails(
                                  _map(o['student']), _map(o['guardian']), t),
                            const Divider(height: 18),
                            if ((o['payments'] as List? ?? []).isNotEmpty) ...[
                              ...((o['payments'] as List)
                                  .whereType<Map>()
                                  .map(_map)
                                  .map((pay) => Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Text(
                                          'Payment ${pay['method'] ?? ''} · ${pay['status'] ?? ''}${(pay['reference'] ?? '').toString().isNotEmpty ? ' · Ref ${pay['reference']}' : ''}',
                                          style: TextStyle(
                                              color: t.textSecondary,
                                              fontSize: 12))))),
                              const Divider(height: 10),
                            ],
                            ...items.map((item) {
                              final name = (item['productNameSnapshot'] ??
                                      item['product']?['name'] ??
                                      'Item')
                                  .toString();
                              final label =
                                  (item['variantSnapshot'] ?? '').toString();
                              final quantity =
                                  (_number(item['quantity']) ?? 0).toInt();
                              final handedOut = (_number(
                                          item['distributedQuantity']) ??
                                      0)
                                  .toInt();
                              final remaining =
                                  (quantity - handedOut).clamp(0, quantity);
                              return Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: t.surfaceAlt,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: t.border.withValues(alpha: .7),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            name,
                                            style: TextStyle(
                                              color: t.textPrimary,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        _quantityBadge(quantity, t),
                                      ],
                                    ),
                                    if (label.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        label,
                                        style: TextStyle(
                                          color: t.textSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                    if (_isTeacher) ...[
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              remaining == 0
                                                  ? 'All items handed out ($handedOut/$quantity)'
                                                  : 'Handed out $handedOut of $quantity',
                                              style: TextStyle(
                                                color: t.textSecondary,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          if (remaining > 0)
                                            TextButton.icon(
                                              onPressed: () =>
                                                  _distribute(o, item),
                                              icon: const Icon(
                                                Icons.local_shipping_outlined,
                                                size: 18,
                                              ),
                                              label: const Text('Deliver'),
                                            ),
                                        ],
                                      ),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(6),
                                        child: LinearProgressIndicator(
                                          value: quantity > 0
                                              ? handedOut / quantity
                                              : 0,
                                          minHeight: 5,
                                          backgroundColor: t.border,
                                          color: t.primary,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            }),
                            if (_isAdmin)
                              Wrap(spacing: 8, runSpacing: 4, children: [
                                PopupMenuButton<String>(
                                    onSelected: (v) =>
                                        _updateOrder('${o['id']}', v),
                                    itemBuilder: (_) => const [
                                          PopupMenuItem(
                                              value: 'APPROVED',
                                              child: Text('Approve')),
                                          PopupMenuItem(
                                              value: 'PROCESSING',
                                              child: Text('Processing')),
                                          PopupMenuItem(
                                              value: 'READY_FOR_PICKUP',
                                              child: Text('Ready for pickup')),
                                          PopupMenuItem(
                                              value: 'CANCELLED',
                                              child: Text('Cancel order'))
                                        ],
                                    child: OutlinedButton.icon(
                                        onPressed: null,
                                        icon: const Icon(Icons.edit_outlined),
                                        label: const Text('Update status'))),
                              ]),
                            if (_isParent &&
                                (canParentCancel ||
                                    (o['paymentStatus'] != 'PAID' &&
                                        rawStatus != 'CANCELLED')))
                              Align(
                                alignment: Alignment.centerRight,
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  alignment: WrapAlignment.end,
                                  children: [
                                    if (canParentCancel)
                                      TextButton.icon(
                                        onPressed: () =>
                                            _cancelOrder('${o['id']}'),
                                        icon: const Icon(
                                          Icons.cancel_outlined,
                                        ),
                                        label: const Text('Cancel order'),
                                        style: TextButton.styleFrom(
                                          foregroundColor: t.danger,
                                        ),
                                      ),
                                    if (o['paymentStatus'] != 'PAID' &&
                                        rawStatus != 'CANCELLED')
                                      TextButton.icon(
                                        onPressed: () =>
                                            _submitPayment('${o['id']}'),
                                        icon: const Icon(
                                          Icons.payment_outlined,
                                        ),
                                        label: const Text(
                                          'Submit payment details',
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                          ])));
            }));
  }

  Future<void> _submitPayment(String id) async {
    String method = 'CASH';
    final reference = TextEditingController();
    final ok = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, setState) => AlertDialog(
                    title: const Text('Payment details'),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      DropdownButtonFormField<String>(
                          initialValue: method,
                          decoration:
                              const InputDecoration(labelText: 'Method'),
                          items: const [
                            'CASH',
                            'BANK_TRANSFER',
                            'UPI',
                            'ONLINE'
                          ]
                              .map((m) => DropdownMenuItem(
                                  value: m,
                                  child: Text(m.replaceAll('_', ' '))))
                              .toList(),
                          onChanged: (v) =>
                              setState(() => method = v ?? 'CASH')),
                      const SizedBox(height: 12),
                      TextField(
                          controller: reference,
                          decoration: const InputDecoration(
                              labelText: 'Reference (optional)',
                              border: OutlineInputBorder())),
                      const SizedBox(height: 10),
                      const Text(
                        'Submitting records the payment and makes the order ready for class delivery. No admin approval is required.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Back')),
                      FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Submit'))
                    ])));
    if (ok != true) return;
    try {
      await _dio.post('/store/orders/$id/payment',
          data: {'method': method, 'reference': reference.text});
      _message('Payment recorded. The order is ready for class delivery.');
      await _loadOrders();
    } on DioException catch (e) {
      _message(DioClient.handleError(e).toString());
    }
  }

  Widget _deliveryDetails(Map<String, dynamic> student,
      Map<String, dynamic> guardian, ThemeTokens t) {
    final profile = _map(student['studentProfile']);
    final classroom = _map(profile['classRoom']);
    final className = (classroom['name'] ?? 'Class not assigned').toString();
    final section = classroom['section']?.toString();
    final classLabel = section == null || section.isEmpty
        ? className
        : '$className · Section $section';
    final fatherName =
        (profile['guardianName'] ?? guardian['name'] ?? 'Not provided')
            .toString();
    final phone =
        (profile['guardianPhone'] ?? guardian['phone'] ?? 'Not provided')
            .toString();
    final email =
        (profile['guardianEmail'] ?? guardian['email'] ?? 'Not provided')
            .toString();
    final address = (profile['address'] ?? 'Address not provided').toString();
    final rollNo = profile['rollNo']?.toString();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: t.primary.withValues(alpha: .045),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: t.primary.withValues(alpha: .12)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.local_shipping_outlined, color: t.primary, size: 19),
          const SizedBox(width: 8),
          Text('DELIVER TO STUDENT’S CLASS',
              style: TextStyle(
                  color: t.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                  letterSpacing: .35)),
        ]),
        const SizedBox(height: 8),
        Text('${student['name'] ?? 'Student'}',
            style: TextStyle(
                color: t.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 3),
        Text(
            '$classLabel${rollNo == null || rollNo.isEmpty ? '' : ' · Roll $rollNo'}',
            style: TextStyle(color: t.textSecondary, fontSize: 12)),
        const Divider(height: 18),
        _detailLine(
            Icons.family_restroom_outlined, 'Father / guardian', fatherName, t),
        _detailLine(Icons.phone_outlined, 'Phone', phone, t),
        _detailLine(Icons.email_outlined, 'Email', email, t),
        _detailLine(Icons.location_on_outlined, 'Address', address, t),
      ]),
    );
  }

  Widget _detailLine(
          IconData icon, String label, String value, ThemeTokens t) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 16, color: t.textSecondary),
          const SizedBox(width: 8),
          SizedBox(
              width: 112,
              child: Text(label,
                  style: TextStyle(color: t.textSecondary, fontSize: 12))),
          Expanded(
              child: Text(value,
                  style: TextStyle(
                      color: t.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500))),
        ]),
      );

  Widget _pill(String text, bool selected, VoidCallback onTap, ThemeTokens t) =>
      ChoiceChip(
        label: Row(mainAxisSize: MainAxisSize.min, children: [
          if (selected) ...[
            const Icon(Icons.check_rounded, size: 15, color: Colors.white),
            const SizedBox(width: 5),
          ],
          Text(text),
        ]),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => onTap(),
        selectedColor: t.primary,
        backgroundColor: t.surface,
        side: BorderSide(
          color: selected ? t.primary : t.border,
        ),
        labelStyle: TextStyle(
          color: selected ? Colors.white : t.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      );
  Widget _statusChip(String value, ThemeTokens t) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
          color: t.primary.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(20)),
      child: Text(value.replaceAll('_', ' '),
          style: TextStyle(
              color: t.primary, fontSize: 11, fontWeight: FontWeight.w700)));
  Widget _empty(String title, String message) => Center(
      child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.storefront_outlined,
                size: 48,
                color: Theme.of(context)
                    .colorScheme
                    .primary
                    .withValues(alpha: .45)),
            const SizedBox(height: 12),
            Text(title,
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant))
          ])));
  Widget _hint(String text) =>
      Padding(padding: const EdgeInsets.all(16), child: Text(text));
  Widget _errorPanel(String message) => Center(
      child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 40),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            if (_needsLogin)
              FilledButton.icon(
                  onPressed: _signInAgain,
                  icon: const Icon(Icons.login_rounded),
                  label: const Text('Sign in again'))
            else
              OutlinedButton.icon(
                  onPressed: _showOrders ? _loadOrders : _loadProducts,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'))
          ])));
}
