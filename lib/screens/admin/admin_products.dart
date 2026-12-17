import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/catalog.dart';
import '../../models/product.dart';
import '../../services/catalog_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../../widgets/app_card.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/product_image.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/state_views.dart';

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
      backgroundColor: AppColors.background,
      appBar: const GradientAppBar(title: 'Products'),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.leaf,
        foregroundColor: Colors.white,
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const AdminProductFormScreen(),
          ),
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add product'),
      ),
      body: SafeArea(
        top: false,
        child: StreamBuilder<List<Product>>(
          stream: catalogService.watchAllProducts(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const ListSkeleton(itemCount: 5, itemHeight: 108);
            }
            if (snapshot.hasError) {
              return const AppErrorState(
                message: 'Could not load products. Check your connection.',
              );
            }
            final products = snapshot.data ?? const <Product>[];
            if (products.isEmpty) {
              return AppEmptyState(
                emoji: '📦',
                title: 'The Firestore catalog is empty.',
                message: 'Seed the 20 starter products, then edit them.',
                actionLabel: 'Seed starter catalog',
                onAction: () => _seed(context),
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 104),
              itemCount: products.length,
              itemBuilder: (context, index) {
                final product = products[index];
                return _ProductAdminCard(
                  product: product,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AdminProductFormScreen(product: product),
                    ),
                  ),
                  onToggle: (value) => _toggleActive(context, product, value),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _ProductAdminCard extends StatelessWidget {
  const _ProductAdminCard({
    required this.product,
    required this.onTap,
    required this.onToggle,
  });

  final Product product;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          ProductImage(product: product, size: 58, radius: 16, padding: 4),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        product.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.charcoal,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: product.active
                            ? AppColors.successSoft
                            : AppColors.fieldFill,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        product.active ? 'Visible' : 'Hidden',
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: product.active
                              ? AppColors.success
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${formatMoney(product.price)} per ${product.unit}',
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.forestDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${product.category} • hidden weight '
                  '${formatQuantity(product.weightKg)} kg',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Switch(
            value: product.active,
            activeThumbColor: AppColors.leaf,
            activeTrackColor: AppColors.mint,
            onChanged: onToggle,
          ),
        ],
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
  late final TextEditingController _imageUrlController;
  late final TextEditingController _descriptionController;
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
    _categoryController = TextEditingController(text: product?.category ?? '');
    _weightController = TextEditingController(
      text: product == null ? '' : product.weightKg.toString(),
    );
    _imageUrlController = TextEditingController(text: product?.imageUrl ?? '');
    _descriptionController = TextEditingController(
      text: product?.description ?? '',
    );
    _imageUrlController.addListener(_refreshPreview);
    _categoryController.addListener(_refreshPreview);
    _nameController.addListener(_refreshPreview);
    _priceController.addListener(_refreshPreview);
    _unitController.addListener(_refreshPreview);
  }

  void _refreshPreview() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _imageUrlController.removeListener(_refreshPreview);
    _categoryController.removeListener(_refreshPreview);
    _nameController.removeListener(_refreshPreview);
    _priceController.removeListener(_refreshPreview);
    _unitController.removeListener(_refreshPreview);
    _nameController.dispose();
    _priceController.dispose();
    _unitController.dispose();
    _categoryController.dispose();
    _weightController.dispose();
    _imageUrlController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  String? _validateImageUrl(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return null;
    }
    if (text.startsWith('http://') ||
        text.startsWith('https://') ||
        text.startsWith('assets/')) {
      return null;
    }
    return 'Use an http(s) link or an assets/ path.';
  }

  Product _buildPreview() {
    final existing = widget.product;
    final categoryText = _categoryController.text.trim();
    final nameText = _nameController.text.trim();
    final unitText = _unitController.text.trim();
    return Product(
      id: existing?.id ?? '',
      name: nameText.isEmpty ? 'Product preview' : nameText,
      price: double.tryParse(_priceController.text.trim()) ?? 0,
      unit: unitText.isEmpty ? 'unit' : unitText,
      category: categoryText.isEmpty ? 'Other' : categoryText,
      weightKg: double.tryParse(_weightController.text.trim()) ?? 1,
      active: existing?.active ?? true,
      imageUrl: _imageUrlController.text.trim(),
      description: _descriptionController.text.trim(),
    );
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
      imageUrl: _imageUrlController.text.trim(),
      description: _descriptionController.text.trim(),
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
    final textTheme = Theme.of(context).textTheme;
    final preview = _buildPreview();
    final imageUrl = preview.imageUrl;
    final isSeeded = seedProductIds.contains(preview.id);
    final previewSource =
        imageUrl.startsWith('http://') ||
            imageUrl.startsWith('https://') ||
            imageUrl.startsWith('assets/')
        ? 'Showing the image URL you entered.'
        : isSeeded
        ? 'No image URL set — using the bundled photo for this starter '
              'product.'
        : 'No image URL set — showing the category tile instead.';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: GradientAppBar(title: isEdit ? 'Edit product' : 'Add product'),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: const BoxDecoration(
                              color: AppColors.mint,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.image_outlined,
                              size: 17,
                              color: AppColors.forest,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Live preview',
                              style: textTheme.titleSmall?.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.charcoal,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Center(
                        child: Container(
                          width: 148,
                          height: 148,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            gradient: AppColors.softMintGradient,
                            borderRadius: BorderRadius.circular(26),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: ProductImage(
                            product: preview,
                            width: 128,
                            height: 128,
                            radius: 20,
                            padding: 6,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        preview.name,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.charcoal,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${preview.category} • ${formatMoney(preview.price)} '
                        'per ${preview.unit}',
                        textAlign: TextAlign.center,
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        previewSource,
                        textAlign: TextAlign.center,
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 11.5,
                          height: 1.35,
                          color: AppColors.textHint,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: const BoxDecoration(
                              color: AppColors.mint,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.inventory_2_outlined,
                              size: 17,
                              color: AppColors.forest,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Product details',
                              style: textTheme.titleSmall?.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.charcoal,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _nameController,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Name',
                          prefixIcon: Icon(Icons.label_outline_rounded),
                        ),
                        validator: (value) => Validators.requiredText(
                          value,
                          message: 'Name is required.',
                        ),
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
                          prefixIcon: Icon(Icons.payments_outlined),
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
                          prefixIcon: Icon(Icons.straighten_rounded),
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
                          prefixIcon: Icon(Icons.category_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _imageUrlController,
                        keyboardType: TextInputType.url,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'Image URL (optional)',
                          hintText: 'https://... or assets/products/apple.png',
                          prefixIcon: Icon(Icons.link_rounded),
                          helperText:
                              'An http(s) link or assets/ path overrides the '
                              'bundled photo. Clear it to fall back to the '
                              'bundled photo or category tile.',
                          helperMaxLines: 3,
                        ),
                        validator: _validateImageUrl,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: const BoxDecoration(
                              color: AppColors.mint,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.notes_rounded,
                              size: 17,
                              color: AppColors.forest,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Description',
                              style: textTheme.titleSmall?.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.charcoal,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _descriptionController,
                        maxLines: 4,
                        maxLength: 300,
                        textInputAction: TextInputAction.newline,
                        decoration: const InputDecoration(
                          labelText: 'Description (optional)',
                          hintText:
                              'Short description shown on the product page.',
                          alignLabelWithHint: true,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: const BoxDecoration(
                              color: AppColors.mint,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.scale_outlined,
                              size: 17,
                              color: AppColors.forest,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Delivery weight',
                              style: textTheme.titleSmall?.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.charcoal,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _weightController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Hidden shipping weight per unit (kg)',
                          helperText:
                              'Customers never see this; it is used for the '
                              'weight surcharge.',
                          prefixIcon: Icon(Icons.scale_outlined),
                        ),
                        validator: (value) =>
                            Validators.positiveDecimal(value, label: 'Weight'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                GradientButton(
                  label: _saving ? 'Saving...' : 'Save product',
                  icon: Icons.save_outlined,
                  isLoading: _saving,
                  onPressed: _saving ? null : _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
