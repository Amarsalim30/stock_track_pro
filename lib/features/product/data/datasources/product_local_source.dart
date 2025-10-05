import 'package:hive/hive.dart';
import '../models/product.dart';
import '../../../../core/hive_service.dart';

class ProductLocalSource {
  final String boxName = 'products'; // unified with main.dart

  /// Save all products to Hive
  Future<void> cache(List<Product> items) async {
    final box = await HiveService.openBox(boxName);
    await box.put('cached', items);
  }

  /// Retrieve all products from local storage
  Future<List<Product>> getAll() async {
    final box = await HiveService.openBox(boxName);
    return box.get('cached', defaultValue: <Product>[]).cast<Product>();
  }

  /// Add a product
  Future<void> add(Product item) async {
    final items = await getAll();
    items.add(item);
    await cache(items);
  }

  /// Update a product by ID
  Future<void> update(Product item) async {
    final items = await getAll();
    final index = items.indexWhere((e) => e.id == item.id);
    if (index != -1) {
      items[index] = item;
    } else {
      items.add(item);
    }
    await cache(items);
  }

  /// Delete a product by ID
  Future<void> delete(String id) async {
    final items = await getAll();
    items.removeWhere((e) => e.id == id);
    await cache(items);
  }
}
