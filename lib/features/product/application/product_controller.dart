import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/repositories/product_repository.dart';
import '../data/datasources/product_remote_source.dart';
import '../data/datasources/product_local_source.dart';
import '../data/models/product.dart';

/// Repository provider
final productRepositoryProvider = Provider<ProductRepository>((ref) {
  final repo = ProductRepository(ProductRemoteSource(), ProductLocalSource());
  ref.onDispose(() => repo.dispose());
  return repo;
});

/// Product controller
class ProductController extends AsyncNotifier<List<Product>> {
  late final ProductRepository _repo;

  @override
  Future<List<Product>> build() async {
    _repo = ref.watch(productRepositoryProvider);
    await _repo.init();
    return _repo.getAll();
  }

  Future<void> add(Product p) async {
    final current = state.value ?? [];
    try {
      await _repo.add(p);
      state = AsyncData([...current, p]);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  Future<void> updateProduct(Product p) async {
    final current = state.value ?? [];
    try {
      await _repo.update(p);
      final updated = [
        for (final item in current) if (item.id == p.id) p else item,
      ];
      state = AsyncData(updated);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  Future<void> delete(String id) async {
    final current = state.value ?? [];
    try {
      await _repo.delete(id);
      final updated = current.where((e) => e.id != id).toList();
      state = AsyncData(updated);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _repo.getAll());
  }
}

final productControllerProvider =
AsyncNotifierProvider<ProductController, List<Product>>(ProductController.new);

/// Search query notifier
class SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String q) => state = q;
}

final searchQueryProvider =
NotifierProvider<SearchQueryNotifier, String>(SearchQueryNotifier.new);

/// Filtered products based on search query
final filteredProductsProvider = Provider<List<Product>>((ref) {
  final query = ref.watch(searchQueryProvider);
  final productsAsync = ref.watch(productControllerProvider);

  return productsAsync.maybeWhen(
    data: (products) {
      if (query.isEmpty) return products;
      final q = query.toLowerCase();
      return products.where((p) {
        return p.name.toLowerCase().contains(q) ||
            (p.barcode?.toLowerCase().contains(q) ?? false);
      }).toList();
    },
    orElse: () => [],
  );
});
