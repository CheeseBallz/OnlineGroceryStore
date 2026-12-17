import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/catalog_provider.dart';
import '../widgets/cart_badge_button.dart';
import '../widgets/product_tile.dart';

class SearchAddScreen extends StatefulWidget {
  const SearchAddScreen({super.key});

  @override
  State<SearchAddScreen> createState() => _SearchAddScreenState();
}

class _SearchAddScreenState extends State<SearchAddScreen> {
  final _searchController = TextEditingController();
  List<Product> _results = const <Product>[];
  bool _hasSearched = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _search() {
    final rawQuery = _searchController.text.trim();
    if (rawQuery.isEmpty) {
      setState(() {
        _hasSearched = false;
        _results = const <Product>[];
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter an item name to search.')),
      );
      return;
    }

    final query = rawQuery.toLowerCase();
    final products = context.read<CatalogProvider>().products;
    final matches = products
        .where(
          (product) =>
              product.name.toLowerCase().contains(query) ||
              product.category.toLowerCase().contains(query),
        )
        .toList();

    setState(() {
      _hasSearched = true;
      _results = matches;
    });
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Search & Add'),
        actions: const [CartBadgeButton()],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(
                children: [
                  TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _search(),
                    decoration: const InputDecoration(
                      labelText: 'Item name or category',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: catalog.isLoading ? null : _search,
                      icon: const Icon(Icons.search),
                      label: const Text('Search'),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _buildResults(context, catalog)),
          ],
        ),
      ),
    );
  }

  Widget _buildResults(BuildContext context, CatalogProvider catalog) {
    if (catalog.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (catalog.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(catalog.errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: catalog.refresh,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (!_hasSearched) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Search the Firestore catalog by name or category, for example '
            '"apple", "Dairy" or "mil".\n'
            'Matching is case-insensitive.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    if (_results.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.search_off, size: 56),
              SizedBox(height: 12),
              Text('Item not found', style: TextStyle(fontSize: 18)),
              SizedBox(height: 4),
              Text('Try a different name or category.'),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _results.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        return ProductTile(product: _results[index]);
      },
    );
  }
}
