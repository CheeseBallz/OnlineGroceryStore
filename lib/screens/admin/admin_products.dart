import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/product.dart';
import '../../services/catalog_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/category_style.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../../widgets/app_card.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/pill_segmented_control.dart';
import '../../widgets/product_image.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/state_views.dart';

enum _ProductFilter { all, visible, hidden }

/// Admin catalog manager for adding, editing, searching, and hiding products.
class AdminProductsScreen extends StatefulWidget {
  const AdminProductsScreen({super.key});

  @override
  State<AdminProductsScreen> createState() => _AdminProductsScreenState();
}

/// Shared confirmation dialog before permanently deleting a catalog item.
Future<bool> _confirmDeleteProduct(
  BuildContext context,
  Product product,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Delete product?'),
      content: Text(
        'Remove "${product.name}" permanently? Past orders keep their saved '
        'item details. If this is the last product in its category, the '
        'category will disappear automatically.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

class _AdminProductsScreenState extends State<AdminProductsScreen> {
  bool _busy = false;
  late final Stream<List<Product>> _productsStream;
  late final TextEditingController _searchController;
  _ProductFilter _filter = _ProductFilter.all;
  String _query = '';
  // Normally collapsed categories; while searching, groups auto-expand unless
  // the admin manually collapses one.
  final Set<String> _expandedCategories = <String>{};
  final Set<String> _collapsedDuringSearch = <String>{};

  @override
  void initState() {
    super.initState();
    _productsStream = context.read<CatalogService>().watchAllProducts();
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesQuery(Product product) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) {
      return true;
    }
    return product.name.toLowerCase().contains(query) ||
        product.category.toLowerCase().contains(query) ||
        product.unit.toLowerCase().contains(query);
  }

  bool _matchesFilter(Product product) {
    switch (_filter) {
      case _ProductFilter.all:
        return true;
      case _ProductFilter.visible:
        return product.active;
      case _ProductFilter.hidden:
        return !product.active;
    }
  }

  bool get _isSearching => _query.trim().isNotEmpty;

  bool _isCategoryExpanded(String category) {
    return _isSearching
        ? !_collapsedDuringSearch.contains(category)
        : _expandedCategories.contains(category);
  }

  void _updateQuery(String value) {
    setState(() {
      _query = value;
      _collapsedDuringSearch.clear();
    });
  }

  void _updateFilter(_ProductFilter value) {
    setState(() {
      _filter = value;
      _collapsedDuringSearch.clear();
    });
  }

  void _toggleCategory(String category) {
    setState(() {
      if (_isSearching) {
        if (_collapsedDuringSearch.contains(category)) {
          _collapsedDuringSearch.remove(category);
        } else {
          _collapsedDuringSearch.add(category);
        }
      } else if (_expandedCategories.contains(category)) {
        _expandedCategories.remove(category);
      } else {
        _expandedCategories.add(category);
      }
    });
  }

  void _setAllCategoriesExpanded(
    List<_ProductCategoryGroup> groups,
    bool expanded,
  ) {
    setState(() {
      if (_isSearching) {
        _collapsedDuringSearch.clear();
        if (!expanded) {
          _collapsedDuringSearch.addAll(groups.map((group) => group.name));
        }
      } else if (expanded) {
        _expandedCategories.addAll(groups.map((group) => group.name));
      } else {
        _expandedCategories.removeAll(groups.map((group) => group.name));
      }
    });
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _filter = _ProductFilter.all;
      _collapsedDuringSearch.clear();
    });
  }

  Future<void> _toggleActive(
    BuildContext context,
    Product product,
    bool active,
  ) async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<CatalogService>().setActive(product.id, active);
      if (!mounted) {
        return;
      }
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
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not change the product status.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  /// Confirms and deletes a product; empty categories vanish automatically.
  Future<void> _deleteProduct(BuildContext context, Product product) async {
    if (_busy) {
      return;
    }
    final confirmed = await _confirmDeleteProduct(context, product);
    if (!confirmed || !context.mounted) {
      return;
    }
    setState(() {
      _busy = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<CatalogService>().deleteProduct(product.id);
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(content: Text('${product.name} deleted.')),
      );
    } on CatalogFailure catch (failure) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not delete the product.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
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
          stream: _productsStream,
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
              return const AppEmptyState(
                icon: Icons.inventory_2_outlined,
                title: 'No products yet',
                message: 'Tap Add product to create your first catalog item.',
              );
            }

            final visibleCount = products
                .where((product) => product.active)
                .length;
            final hiddenCount = products.length - visibleCount;
            final searched = products
                .where(_matchesQuery)
                .toList(growable: false);
            final filtered = searched
                .where(_matchesFilter)
                .toList(growable: false);
            final hasActiveFilters =
                _query.trim().isNotEmpty || _filter != _ProductFilter.all;
            final groups = filtered.isEmpty
                ? const <_ProductCategoryGroup>[]
                : _groupProducts(filtered);
            final allExpanded =
                groups.isNotEmpty &&
                groups.every((group) => _isCategoryExpanded(group.name));

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Column(
                    children: [
                      TextField(
                        controller: _searchController,
                        onChanged: _updateQuery,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Search products or categories',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 20,
                          ),
                          suffixIcon: _query.trim().isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  onPressed: () {
                                    _searchController.clear();
                                    _updateQuery('');
                                  },
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 19,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      PillSegmentedControl<_ProductFilter>(
                        segments: [
                          PillSegment(
                            value: _ProductFilter.all,
                            label: 'All (${products.length})',
                          ),
                          PillSegment(
                            value: _ProductFilter.visible,
                            label: 'Visible ($visibleCount)',
                          ),
                          PillSegment(
                            value: _ProductFilter.hidden,
                            label: 'Hidden ($hiddenCount)',
                          ),
                        ],
                        selected: _filter,
                        onChanged: _updateFilter,
                        height: 44,
                        padding: const EdgeInsets.all(4),
                      ),
                    ],
                  ),
                ),
                if (groups.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${filtered.length} '
                            '${filtered.length == 1 ? 'product' : 'products'} '
                            'in ${groups.length} '
                            '${groups.length == 1 ? 'category' : 'categories'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textSecondary,
                                ),
                          ),
                        ),
                        TextButton(
                          key: const ValueKey('products-toggle-all-categories'),
                          onPressed: () =>
                              _setAllCategoriesExpanded(groups, !allExpanded),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.forest,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            minimumSize: const Size(0, 30),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                            textStyle: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          child: Text(
                            allExpanded ? 'Collapse all' : 'Expand all',
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: filtered.isEmpty
                      ? AppEmptyState(
                          icon: Icons.search_off_rounded,
                          title: 'No matching products',
                          message: hasActiveFilters
                              ? 'Try a different search or filter.'
                              : 'Products in this view will appear here.',
                          actionLabel: hasActiveFilters
                              ? 'Clear filters'
                              : null,
                          onAction: hasActiveFilters ? _clearFilters : null,
                        )
                      : ListView(
                          key: const PageStorageKey<String>(
                            'admin-products-list',
                          ),
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 104),
                          children: [
                            for (final group in groups)
                              _ProductCategorySection(
                                group: group,
                                expanded: _isCategoryExpanded(group.name),
                                enabled: !_busy,
                                onToggleExpanded: () =>
                                    _toggleCategory(group.name),
                                onProductTap: (product) => Navigator.of(context)
                                    .push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => AdminProductFormScreen(
                                          product: product,
                                        ),
                                      ),
                                    ),
                                onProductToggle: (product, value) =>
                                    _toggleActive(context, product, value),
                                onProductDelete: (product) =>
                                    _deleteProduct(context, product),
                              ),
                          ],
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ProductCategoryGroup {
  const _ProductCategoryGroup({required this.name, required this.products});

  final String name;
  final List<Product> products;
}

List<_ProductCategoryGroup> _groupProducts(List<Product> products) {
  final grouped = <String, List<Product>>{};
  for (final product in products) {
    final rawCategory = product.category.trim();
    final category = rawCategory.isEmpty ? 'Other' : rawCategory;
    grouped.putIfAbsent(category, () => <Product>[]).add(product);
  }

  final groups = <_ProductCategoryGroup>[
    for (final entry in grouped.entries)
      _ProductCategoryGroup(
        name: entry.key,
        products: List<Product>.of(
          entry.value,
        )..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
      ),
  ];

  groups.sort((a, b) {
    final aIsOther = a.name.toLowerCase() == 'other';
    final bIsOther = b.name.toLowerCase() == 'other';
    if (aIsOther != bIsOther) {
      return aIsOther ? 1 : -1;
    }
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return groups;
}

class _ProductCategorySection extends StatelessWidget {
  const _ProductCategorySection({
    required this.group,
    required this.expanded,
    required this.enabled,
    required this.onToggleExpanded,
    required this.onProductTap,
    required this.onProductToggle,
    required this.onProductDelete,
  });

  final _ProductCategoryGroup group;
  final bool expanded;
  final bool enabled;
  final VoidCallback onToggleExpanded;
  final ValueChanged<Product> onProductTap;
  final void Function(Product product, bool active) onProductToggle;
  final ValueChanged<Product> onProductDelete;

  @override
  Widget build(BuildContext context) {
    final visibleCount = group.products
        .where((product) => product.active)
        .length;
    final hiddenCount = group.products.length - visibleCount;
    return Padding(
      key: ValueKey('product-section-${group.name}'),
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ProductCategoryHeader(
            key: ValueKey('product-category-${group.name}'),
            category: group.name,
            productCount: group.products.length,
            visibleCount: visibleCount,
            hiddenCount: hiddenCount,
            expanded: expanded,
            onTap: onToggleExpanded,
          ),
          if (expanded) ...[
            const SizedBox(height: 8),
            for (final product in group.products)
              _ProductAdminCard(
                product: product,
                enabled: enabled,
                onTap: () => onProductTap(product),
                onToggle: (value) => onProductToggle(product, value),
                onDelete: () => onProductDelete(product),
              ),
          ],
        ],
      ),
    );
  }
}

class _ProductCategoryHeader extends StatelessWidget {
  const _ProductCategoryHeader({
    super.key,
    required this.category,
    required this.productCount,
    required this.visibleCount,
    required this.hiddenCount,
    required this.expanded,
    required this.onTap,
  });

  final String category;
  final int productCount;
  final int visibleCount;
  final int hiddenCount;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final style = categoryStyleFor(category);
    final countSummary = hiddenCount == 0
        ? '$visibleCount visible'
        : visibleCount == 0
        ? '$hiddenCount hidden'
        : '$visibleCount visible · $hiddenCount hidden';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F0B1F10),
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: style.background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    style.initial,
                    style: textTheme.titleSmall?.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: style.foreground,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              category,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleSmall?.copyWith(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.charcoal,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.mint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$productCount',
                              style: textTheme.labelSmall?.copyWith(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.forestDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        countSummary,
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
                const SizedBox(width: 8),
                AnimatedRotation(
                  turns: expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  child: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 22,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductAdminCard extends StatelessWidget {
  const _ProductAdminCard({
    required this.product,
    required this.enabled,
    required this.onTap,
    required this.onToggle,
    required this.onDelete,
  });

  final Product product;
  final bool enabled;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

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
                  'Hidden weight ${formatQuantity(product.weightKg)} kg',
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
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Switch(
                value: product.active,
                activeThumbColor: AppColors.leaf,
                activeTrackColor: AppColors.mint,
                onChanged: enabled ? onToggle : null,
              ),
              IconButton(
                tooltip: 'Delete ${product.name}',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 34,
                  height: 30,
                ),
                padding: EdgeInsets.zero,
                onPressed: enabled ? onDelete : null,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: AppColors.error,
                ),
              ),
            ],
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

  String? _validateName(String? value) {
    final required = Validators.requiredText(
      value,
      message: 'Name is required.',
    );
    if (required != null) {
      return required;
    }
    if (value!.trim().length > 100) {
      return 'Name cannot exceed 100 characters.';
    }
    return null;
  }

  String? _validateUnit(String? value) {
    final required = Validators.requiredText(
      value,
      message: 'Unit is required.',
    );
    if (required != null) {
      return required;
    }
    if (value!.trim().length > 30) {
      return 'Unit cannot exceed 30 characters.';
    }
    return null;
  }

  String? _validateCategory(String? value) {
    if ((value?.trim().length ?? 0) > 50) {
      return 'Category cannot exceed 50 characters.';
    }
    return null;
  }

  String? _validatePrice(String? value) {
    final base = Validators.positiveDecimal(value, label: 'Price');
    if (base != null) {
      return base;
    }
    final parsed = double.tryParse(value!.trim());
    if (parsed == null || parsed > 1000000) {
      return 'Price cannot exceed Rs. 1,000,000.';
    }
    return null;
  }

  String? _validateWeight(String? value) {
    final base = Validators.positiveDecimal(value, label: 'Weight');
    if (base != null) {
      return base;
    }
    final parsed = double.tryParse(value!.trim());
    if (parsed == null || parsed > 1000) {
      return 'Weight cannot exceed 1000 kg.';
    }
    return null;
  }

  String? _validateImageUrl(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return null;
    }
    if (text.length > 500) {
      return 'Image URL cannot exceed 500 characters.';
    }
    if (text.startsWith('http://') || text.startsWith('https://')) {
      return null;
    }
    return 'Use an http:// or https:// link, or leave it blank.';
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
    if (_saving || _formKey.currentState?.validate() != true) {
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
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not save the product.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _deleteCurrentProduct() async {
    final existing = widget.product;
    if (existing == null || _saving) {
      return;
    }
    final confirmed = await _confirmDeleteProduct(context, existing);
    if (!confirmed || !mounted) {
      return;
    }
    setState(() {
      _saving = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<CatalogService>().deleteProduct(existing.id);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(content: Text('${existing.name} deleted.')),
      );
    } on CatalogFailure catch (failure) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not delete the product.')),
      );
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
    final previewSource =
        imageUrl.startsWith('http://') || imageUrl.startsWith('https://')
        ? 'Showing the image URL you entered.'
        : 'No image URL set — showing the category tile instead.';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: GradientAppBar(
        title: isEdit ? 'Edit product' : 'Add product',
        actions: [
          if (isEdit)
            IconButton(
              tooltip: 'Delete product',
              onPressed: _saving ? null : _deleteCurrentProduct,
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: Colors.white,
              ),
            ),
        ],
      ),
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
                        maxLength: 100,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Name',
                          prefixIcon: Icon(Icons.label_outline_rounded),
                        ),
                        validator: _validateName,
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
                        validator: _validatePrice,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _unitController,
                        maxLength: 30,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Unit',
                          hintText: 'kg, dozen, liter, packet',
                          prefixIcon: Icon(Icons.straighten_rounded),
                        ),
                        validator: _validateUnit,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _categoryController,
                        maxLength: 50,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                          hintText: 'Fruits, Dairy, Pantry...',
                          prefixIcon: Icon(Icons.category_outlined),
                        ),
                        validator: _validateCategory,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _imageUrlController,
                        maxLength: 500,
                        keyboardType: TextInputType.url,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'Image URL (optional)',
                          hintText: 'https://example.com/apple.png',
                          prefixIcon: Icon(Icons.link_rounded),
                          helperText:
                              'An http(s) link overrides the category tile. '
                              'Leave it blank to show the category tile.',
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
                        validator: _validateWeight,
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
