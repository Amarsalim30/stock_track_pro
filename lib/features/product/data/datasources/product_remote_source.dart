import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/product.dart';
import '../../../../core/firebase_service.dart';

class ProductRemoteSource {
  final _collection = FirebaseService().getCollection('products');

  Future<List<Product>> getAll() async {
    final snapshot = await _collection.get();
    return snapshot.docs
        .map((d) => Product.fromJson({...d.data() as Map<String, dynamic>, 'id': d.id}))
        .toList();
  }

  Future<void> add(Product item) async {
    await _collection.add(item.toJson());
  }

  Future<void> update(Product item) async {
    await _collection.doc(item.id).update(item.toJson());
  }

  Future<void> delete(String id) async {
    await _collection.doc(id).delete();
  }
}
