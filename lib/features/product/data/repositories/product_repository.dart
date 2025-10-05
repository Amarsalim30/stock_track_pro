import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:hive/hive.dart';
import '../datasources/product_remote_source.dart';
import '../datasources/product_local_source.dart';
import '../models/product.dart';

enum SyncStatus { success, offline, failed }

class ProductRepository {
  final ProductRemoteSource remote;
  final ProductLocalSource local;
  final Connectivity _connectivity = Connectivity();

  final List<Product> _pendingAdds = [];
  final List<Product> _pendingUpdates = [];
  final List<String> _pendingDeletes = [];

  late Box _queueBox;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _isSyncing = false;

  ProductRepository(this.remote, this.local);

  Future<void> init() async {
    _queueBox = await Hive.openBox('sync_queue');
    await _loadPendingQueues();

    _connectivitySub = _connectivity.onConnectivityChanged.listen((results) async {
      final hasConnection = results.any((r) => r != ConnectivityResult.none);
      if (hasConnection) await _trySync();
    });
  }

  Future<void> _loadPendingQueues() async {
    final adds = _queueBox.get('adds', defaultValue: []);
    final updates = _queueBox.get('updates', defaultValue: []);
    final deletes = _queueBox.get('deletes', defaultValue: []);

    _pendingAdds.addAll(List<Map>.from(adds)
        .map((m) => Product.fromMap(Map<String, dynamic>.from(m))));
    _pendingUpdates.addAll(List<Map>.from(updates)
        .map((m) => Product.fromMap(Map<String, dynamic>.from(m))));
    _pendingDeletes.addAll(List<String>.from(deletes));
  }

  Future<void> _savePendingQueues() async {
    if (!_queueBox.isOpen) return;
    await _queueBox.put('adds', _pendingAdds.map((p) => p.toMap()).toList());
    await _queueBox.put('updates', _pendingUpdates.map((p) => p.toMap()).toList());
    await _queueBox.put('deletes', _pendingDeletes);
  }

  Future<List<Product>> getAll() async {
    final connection = await _connectivity.checkConnectivity();
    final online = connection != ConnectivityResult.none;
    if (online) {
      try {
        final items = await remote.getAll();
        await local.cache(items);
        return items;
      } catch (e) {
        print('⚠️ Remote failed, using cache: $e');
        return await local.getAll();
      }
    } else {
      return await local.getAll();
    }
  }

  Future<SyncStatus> add(Product item) async {
    try {
      await remote.add(item);
      await local.add(item);
      return SyncStatus.success;
    } catch (e) {
      await local.add(item);
      _queueAdd(item);
      return SyncStatus.offline;
    }
  }

  Future<SyncStatus> update(Product item) async {
    try {
      await remote.update(item);
      await local.update(item);
      return SyncStatus.success;
    } catch (e) {
      await local.update(item);
      _queueUpdate(item);
      return SyncStatus.offline;
    }
  }

  Future<SyncStatus> delete(String id) async {
    try {
      await remote.delete(id);
      await local.delete(id);
      return SyncStatus.success;
    } catch (e) {
      await local.delete(id);
      _queueDelete(id);
      return SyncStatus.offline;
    }
  }

  void _queueAdd(Product item) {
    if (!_pendingAdds.any((p) => p.id == item.id)) {
      _pendingAdds.add(item);
      _savePendingQueues();
    }
  }

  void _queueUpdate(Product item) {
    _pendingUpdates.removeWhere((p) => p.id == item.id);
    _pendingUpdates.add(item);
    _savePendingQueues();
  }

  void _queueDelete(String id) {
    _pendingAdds.removeWhere((p) => p.id == id);
    _pendingUpdates.removeWhere((p) => p.id == id);
    if (!_pendingDeletes.contains(id)) {
      _pendingDeletes.add(id);
      _savePendingQueues();
    }
  }

  Future<void> _trySync() async {
    if (_isSyncing) return;
    _isSyncing = true;
    try {
      await _syncPending();
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> _syncPending() async {
    for (final item in List<Product>.from(_pendingAdds)) {
      try {
        await remote.add(item);
        _pendingAdds.remove(item);
        print('✅ Synced add: ${item.name}');
      } catch (_) {}
    }

    for (final item in List<Product>.from(_pendingUpdates)) {
      try {
        await remote.update(item);
        _pendingUpdates.remove(item);
        print('✅ Synced update: ${item.name}');
      } catch (_) {}
    }

    for (final id in List<String>.from(_pendingDeletes)) {
      try {
        await remote.delete(id);
        _pendingDeletes.remove(id);
        print('✅ Synced delete: $id');
      } catch (_) {}
    }

    await _savePendingQueues();
  }

  void dispose() {
    _connectivitySub?.cancel();
    _savePendingQueues();
  }
}
