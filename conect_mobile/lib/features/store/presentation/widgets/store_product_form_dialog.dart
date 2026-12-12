import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// Responsive admin form for creating a product or editing its catalogue data
/// and variants. Existing variants are retained unless explicitly deactivated.
class StoreProductFormDialog extends StatefulWidget {
  const StoreProductFormDialog({super.key, this.product});

  final Map<String, dynamic>? product;

  @override
  State<StoreProductFormDialog> createState() => _StoreProductFormDialogState();
}

class _StoreProductFormDialogState extends State<StoreProductFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _category;
  late final TextEditingController _description;
  late final TextEditingController _minQuantity;
  late final TextEditingController _maxQuantity;
  late final TextEditingController _lowStock;
  late final List<_VariantFields> _variants;
  final _picker = ImagePicker();
  XFile? _imageFile;
  Uint8List? _imageBytes;
  late String _imageUrl;
  late bool _active;
  late Set<String> _allowedRoles;

  @override
  void initState() {
    super.initState();
    final p = widget.product ?? {};
    _name = TextEditingController(text: '${p['name'] ?? ''}');
    _category = TextEditingController(text: '${p['category'] ?? 'Uniform'}');
    _description = TextEditingController(text: '${p['description'] ?? ''}');
    _minQuantity = TextEditingController(text: '${p['minQuantity'] ?? 1}');
    _maxQuantity = TextEditingController(text: '${p['maxQuantity'] ?? 20}');
    _lowStock = TextEditingController(text: '${p['lowStockThreshold'] ?? 5}');
    final urls = p['imageUrls'];
    _imageUrl = urls is List && urls.isNotEmpty ? '${urls.first}' : '';
    _active = p['isActive'] != false;
    _allowedRoles = (p['allowedRoles'] is List
            ? (p['allowedRoles'] as List).map((e) => '$e')
            : const ['PARENT', 'TEACHER', 'STUDENT'])
        .toSet();
    final rows = p['variants'] is List
        ? (p['variants'] as List).whereType<Map>().toList()
        : const <Map>[];
    _variants = rows.isEmpty
        ? [_VariantFields()]
        : rows.map((row) => _VariantFields.fromMap(row)).toList();
  }

  @override
  void dispose() {
    _name.dispose();
    _category.dispose();
    _description.dispose();
    _minQuantity.dispose();
    _maxQuantity.dispose();
    _lowStock.dispose();
    for (final row in _variants) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImage() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 88,
      maxWidth: 1800,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _imageFile = file;
      _imageBytes = bytes;
    });
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (int.parse(_minQuantity.text) > int.parse(_maxQuantity.text)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'Maximum quantity must be at least the minimum quantity.')),
      );
      return;
    }
    if (_allowedRoles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one customer type.')),
      );
      return;
    }
    Navigator.of(context).pop(<String, dynamic>{
      'name': _name.text.trim(),
      'category': _category.text.trim(),
      'description': _description.text.trim(),
      'minQuantity': int.parse(_minQuantity.text),
      'maxQuantity': int.parse(_maxQuantity.text),
      'lowStockThreshold': int.parse(_lowStock.text),
      'isActive': _active,
      'allowedRoles': _allowedRoles.toList(),
      'imageUrls': _imageUrl.isEmpty ? <String>[] : <String>[_imageUrl],
      'variants': _variants.map((row) => row.toMap()).toList(),
      '_imageFile': _imageFile,
      '_imageBytes': _imageBytes,
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final theme = Theme.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * .72;
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
      title: Row(children: [
        Icon(Icons.inventory_2_outlined, color: theme.colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p == null ? 'Add store product' : 'Edit product details'),
              const SizedBox(height: 3),
              Text(
                'Enter product information, image and pricing.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ]),
      actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      content: SizedBox(
        width: 520,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Form(
            key: _formKey,
            child: ListView(
              shrinkWrap: true,
              children: [
                _sectionHeading(context, 'Product details'),
                _field(_name, 'Product name'),
                _pairedFields(
                  _field(_category, 'Category'),
                  _field(_description, 'Description', required: false),
                ),
                const SizedBox(height: 4),
                Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  _imagePreview(),
                  const SizedBox(width: 14),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickImage,
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: Text(_imageFile == null
                          ? (_imageUrl.isEmpty
                              ? 'Choose product image'
                              : 'Change image')
                          : 'Change selected image'),
                    ),
                  ),
                ]),
                const SizedBox(height: 18),
                _sectionHeading(context, 'Order settings'),
                _pairedFields(
                  _field(_minQuantity, 'Minimum quantity', number: true),
                  _field(_maxQuantity, 'Maximum quantity', number: true),
                ),
                _field(_lowStock, 'Low stock warning at', number: true),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Published in store'),
                  value: _active,
                  onChanged: (value) => setState(() => _active = value),
                ),
                Text('Available to', style: theme.textTheme.titleSmall),
                Wrap(
                  spacing: 4,
                  children: [
                    _roleChip('PARENT', 'Parents'),
                    _roleChip('TEACHER', 'Teachers'),
                    _roleChip('STUDENT', 'Students'),
                  ],
                ),
                const SizedBox(height: 18),
                Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Expanded(child: _sectionHeading(context, 'Sizes and prices')),
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _variants.add(_VariantFields())),
                    icon: const Icon(Icons.add),
                    label: const Text('Add variant'),
                  ),
                ]),
                ..._variants
                    .asMap()
                    .entries
                    .map((entry) => _variantCard(entry.key, entry.value)),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel')),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.check_rounded),
          label: Text(p == null ? 'Save product' : 'Save changes'),
        ),
      ],
    );
  }

  Widget _sectionHeading(BuildContext context, String title) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 10),
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.primary,
              ),
        ),
      );

  Widget _pairedFields(Widget first, Widget second) => LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 430) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [first, second],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: first),
              const SizedBox(width: 12),
              Expanded(child: second),
            ],
          );
        },
      );

  Widget _imagePreview() {
    final image = _imageBytes != null
        ? Image.memory(_imageBytes!, fit: BoxFit.cover)
        : _imageUrl.isNotEmpty
            ? Image.network(_imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.broken_image_outlined))
            : const Icon(Icons.inventory_2_outlined, size: 30);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 76,
        height: 76,
        alignment: Alignment.center,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: image,
      ),
    );
  }

  Widget _roleChip(String key, String label) {
    final theme = Theme.of(context);
    final selected = _allowedRoles.contains(key);
    return FilterChip(
        label: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : theme.colorScheme.onSurface,
          ),
        ),
        selected: selected,
        selectedColor: theme.colorScheme.primary,
        checkmarkColor: Colors.white,
        onSelected: (selected) => setState(() {
          selected ? _allowedRoles.add(key) : _allowedRoles.remove(key);
        }),
      );
  }

  Widget _variantCard(int index, _VariantFields row) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            Row(children: [
              Expanded(
                  child: Text('Variant ${index + 1}',
                      style: Theme.of(context).textTheme.titleSmall)),
              if (_variants.length > 1 && row.id == null)
                IconButton(
                  tooltip: 'Remove variant',
                  onPressed: () =>
                      setState(() => _variants.removeAt(index).dispose()),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
            ]),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Variant available for ordering'),
              value: row.isActive,
              onChanged: (value) => setState(() => row.isActive = value),
            ),
            _field(row.label, 'Display label'),
            _pairedFields(
              _field(row.size, 'Size', required: false),
              _field(row.color, 'Color', required: false),
            ),
            _pairedFields(
              _field(row.sku, 'SKU', required: false),
              _field(row.price, 'Price (₹)', number: true),
            ),
            _field(row.stock, 'Available stock', number: true),
          ]),
        ),
      );

  Widget _field(TextEditingController controller, String label,
      {bool required = true, bool number = false, int lines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: controller,
        maxLines: lines,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        validator: (value) {
          final text = value?.trim() ?? '';
          if (required && text.isEmpty) return 'Required';
          if (number && text.isNotEmpty) {
            final parsed = num.tryParse(text);
            if (parsed == null || parsed < 0) return 'Enter a valid amount';
            if (label != 'Price (₹)' && parsed != parsed.roundToDouble()) {
              return 'Use a whole number';
            }
          }
          return null;
        },
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Theme.of(context)
              .colorScheme
              .surfaceContainerHighest
              .withValues(alpha: .32),
          errorMaxLines: 2,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          border: const OutlineInputBorder(),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: Theme.of(context).colorScheme.primary,
              width: 1.5,
            ),
          ),
          isDense: true,
        ),
      ),
    );
  }
}

class _VariantFields {
  _VariantFields({
    this.id,
    String label = 'Standard',
    String size = '',
    String color = '',
    String sku = '',
    String price = '',
    String stock = '0',
    this.isActive = true,
  })  : label = TextEditingController(text: label),
        size = TextEditingController(text: size),
        color = TextEditingController(text: color),
        sku = TextEditingController(text: sku),
        price = TextEditingController(text: price),
        stock = TextEditingController(text: stock);

  factory _VariantFields.fromMap(Map row) => _VariantFields(
        id: row['id']?.toString(),
        label: '${row['label'] ?? row['size'] ?? 'Standard'}',
        size: '${row['size'] ?? ''}',
        color: '${row['color'] ?? ''}',
        sku: '${row['sku'] ?? ''}',
        price: '${row['unitPrice'] ?? ''}',
        stock: '${row['stockQuantity'] ?? 0}',
        isActive: row['isActive'] != false,
      );

  final String? id;
  final TextEditingController label;
  final TextEditingController size;
  final TextEditingController color;
  final TextEditingController sku;
  final TextEditingController price;
  final TextEditingController stock;
  bool isActive;

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'label': label.text.trim(),
        'size': size.text.trim(),
        'color': color.text.trim(),
        'sku': sku.text.trim(),
        'unitPrice': double.parse(price.text),
        'stockQuantity': int.parse(stock.text),
        'isActive': isActive,
      };

  void dispose() {
    label.dispose();
    size.dispose();
    color.dispose();
    sku.dispose();
    price.dispose();
    stock.dispose();
  }
}
