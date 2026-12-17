import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/catalog.dart';
import '../../models/product.dart';
import '../../services/catalog_service.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';

class AdminProductsScreen extends StatelessWidget {
  const AdminProductsScreen({super.key});

  Future<void> _seed(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final count = await context.read<CatalogService>().seedDefaults(
        catalogSeed,
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            count == 0
                ? 'The catalog already has products.'
                : 'Seeded $count starter products.',
          ),
        ),
      );
    } on CatalogFailure catch (failure) {
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  Future<void> _toggleActive(
    BuildContext context,
    Product product,
    bool active,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<CatalogService>().setActive(product.id, active);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            active
                ? '${product.name} is visible to customers.'
                : '${product.name} is hidden from customers.',
          ),
        ),
      );
    } on CatalogFailure catch (failure) {
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalogService = context.read<CatalogService>();
    return Scaffold(
      appBar: AppBar(title: const Text('Products')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const AdminProductFormScreen(),
          ),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Add product'),
      ),
      body: SafeArea(
        child: StreamBuilder<List<Product>>(
          stream: catalogService.watchAllProducts(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Could not load products. Check your connection.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            final products = snapshot.data ?? const <Product>[];
            if (products.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.inventory_2_outlined, size: 64),
                      const SizedBox(height: 12),
                      const Text(
                        'The Firestore catalog is empty.',
                        style: TextStyle(fontSize: 18),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Seed the 20 starter products, then edit them.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () => _seed(context),
                        icon: const Icon(Icons.cloud_upload_outlined),
                        label: const Text('Seed starter catalog'),
                      ),
                    ],
                  ),
                ),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
              itemCount: products.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final product = products[index];
                return ListTile(
                  leading: CircleAvatar(
                    child: Icon(
                      product.active
                          ? Icons.check
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                  title: Text(product.name),
                  subtitle: Text(
                    '${formatMoney(product.price)} per ${product.unit} • '
                    '${product.category} • hidden weight '
                    '${formatQuantity(product.weightKg)} kg',
                  ),
                  trailing: Switch(
                    value: product.active,
                    onChanged: (value) =>
                        _toggleActive(context, product, value),
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AdminProductFormScreen(product: product),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class AdminProductFormScreen extends StatefulWidget {
  const AdminProductFormScreen({super.key, this.product});

  final Product? product;

  @override
  State<AdminProductFormScreen> createState() => _AdminProductFormScreenState();
}

class _AdminProductFormScreenState extends State<AdminProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _priceController;
  late final TextEditingController _unitController;
  late final TextEditingController _categoryController;
  late final TextEditingController _weightController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _nameController = TextEditingController(text: product?.name ?? '');
    _priceController = TextEditingController(
      text: product == null ? '' : product.price.toString(),
    );
    _unitController = TextEditingController(text: product?.unit ?? '');
    _categoryController = TextEditingController(
      text: product?.category ?? '',
    );
    _weightController = TextEditingController(
      text: product == null ? '' : product.weightKg.toString(),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _unitController.dispose();
    _categoryController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_formKey.currentState?.validate() != true) {
      return;
    }
    setState(() {
      _saving = true;
    });
    final service = context.read<CatalogService>();
    final messenger = ScaffoldMessenger.of(context);
    final existing = widget.product;
    final product = Product(
      id: existing?.id ?? '',
      name: _nameController.text.trim(),
      price: double.parse(_priceController.text.trim()),
      unit: _unitController.text.trim(),
      category: _categoryController.text.trim().isEmpty
          ? 'Other'
          : _categoryController.text.trim(),
      weightKg: double.parse(_weightController.text.trim()),
      active: existing?.active ?? true,
    );

    try {
      if (existing == null) {
        await service.addProduct(product);
      } else {
        await service.updateProduct(product);
      }
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            existing == null ? 'Product added.' : 'Product updated.',
          ),
        ),
      );
    } on CatalogFailure catch (failure) {
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.product != null;
    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Edit product' : 'Add product')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _nameController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) =>
                      Validators.requiredText(value, message: 'Name is required.'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _priceController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Price (Rs.)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) =>
                      Validators.positiveDecimal(value, label: 'Price'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _unitController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Unit',
                    hintText: 'kg, dozen, liter, packet',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => Validators.requiredText(
                    value,
                    message: 'Unit is required.',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _categoryController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    hintText: 'Fruits, Dairy, Pantry...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _weightController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Hidden shipping weight per unit (kg)',
                    helperText:
                        'Customers never see this; it is used for the weight '
                        'surcharge.',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) =>
                      Validators.positiveDecimal(value, label: 'Weight'),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(_saving ? 'Saving...' : 'Save product'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
