#!/bin/bash
# Usage: ./mk_feature.sh feature_name
# Example: ./mk_feature.sh product

FEATURE=$1
if [ -z "$FEATURE" ]; then
  echo "Usage: ./mk_feature.sh feature_name"
  exit 1
fi

# Convert snake_case → PascalCase (works in Git Bash)
CLASSNAME=$(echo "$FEATURE" | sed -r 's/(^|_)([a-z])/\U\2/g')

BASE="lib/features/$FEATURE"
mkdir -p "$BASE/data/datasources" "$BASE/data/models" "$BASE/data/repositories"
mkdir -p "$BASE/application" "$BASE/presentation/screens" "$BASE/presentation/widgets"
mkdir -p lib/core

# ---------------------------------------------------------------------
# CORE SERVICES (only create if missing)
# ---------------------------------------------------------------------

if [ ! -f "lib/core/firebase_service.dart" ]; then
cat <<'CORE' > lib/core/firebase_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class FirebaseService {
  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;
  FirebaseService._internal();

  final FirebaseFirestore firestore = FirebaseFirestore.instance;

  CollectionReference getCollection(String name) => firestore.collection(name);
}
CORE
fi

if [ ! -f "lib/core/hive_service.dart" ]; then
cat <<'CORE' > lib/core/hive_service.dart
import 'package:hive_flutter/hive_flutter.dart';

class HiveService {
  static Future<void> init() async => await Hive.initFlutter();
  static Future<Box> openBox(String name) async => await Hive.openBox(name);
}
CORE
fi

# ---------------------------------------------------------------------
# MODEL
# ---------------------------------------------------------------------
cat <<EOF > "$BASE/data/models/${FEATURE}.dart"
import 'package:json_annotation/json_annotation.dart';
import 'package:hive/hive.dart';

part '${FEATURE}.g.dart';

@HiveType(typeId: 0)
@JsonSerializable()
class ${CLASSNAME} {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String name;

  @HiveField(2)
  final double price;

  ${CLASSNAME}({
    required this.id,
    required this.name,
    required this.price,
  });

  factory ${CLASSNAME}.fromJson(Map<String, dynamic> json) => _\$${CLASSNAME}FromJson(json);
  Map<String, dynamic> toJson() => _\$${CLASSNAME}ToJson(this);
}
EOF

# ---------------------------------------------------------------------
# REMOTE SOURCE
# ---------------------------------------------------------------------
cat <<EOF > "$BASE/data/datasources/${FEATURE}_remote_source.dart"
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/${FEATURE}.dart';
import '../../../../core/firebase_service.dart';

class ${CLASSNAME}RemoteSource {
  final _collection = FirebaseService().getCollection('${FEATURE}s');

  Future<List<${CLASSNAME}>> getAll() async {
    final snapshot = await _collection.get();
    return snapshot.docs
        .map((d) => ${CLASSNAME}.fromJson({...d.data() as Map<String, dynamic>, 'id': d.id}))
        .toList();
  }

  Future<void> add(${CLASSNAME} item) async => await _collection.add(item.toJson());
  Future<void> update(${CLASSNAME} item) async => await _collection.doc(item.id).update(item.toJson());
  Future<void> delete(String id) async => await _collection.doc(id).delete();
}
EOF

# ---------------------------------------------------------------------
# LOCAL SOURCE
# ---------------------------------------------------------------------
cat <<EOF > "$BASE/data/datasources/${FEATURE}_local_source.dart"
import 'package:hive/hive.dart';
import '../models/${FEATURE}.dart';
import '../../../../core/hive_service.dart';

class ${CLASSNAME}LocalSource {
  final String boxName = '${FEATURE}_box';

  Future<void> cache(List<${CLASSNAME}> items) async {
    final box = await HiveService.openBox(boxName);
    await box.put('cached', items.map((e) => e.toJson()).toList());
  }

  Future<List<${CLASSNAME}>> getAll() async {
    final box = await HiveService.openBox(boxName);
    final cached = box.get('cached', defaultValue: []);
    return (cached as List)
        .map((json) => ${CLASSNAME}.fromJson(Map<String, dynamic>.from(json)))
        .toList();
  }

  Future<void> add(${CLASSNAME} item) async {
    final items = await getAll();
    items.add(item);
    await cache(items);
  }

  Future<void> delete(String id) async {
    final items = await getAll();
    items.removeWhere((e) => e.id == id);
    await cache(items);
  }
}
EOF

# ---------------------------------------------------------------------
# REPOSITORY
# ---------------------------------------------------------------------
cat <<EOF > "$BASE/data/repositories/${FEATURE}_repository.dart"
import '../datasources/${FEATURE}_remote_source.dart';
import '../datasources/${FEATURE}_local_source.dart';
import '../models/${FEATURE}.dart';

class ${CLASSNAME}Repository {
  final ${CLASSNAME}RemoteSource remote;
  final ${CLASSNAME}LocalSource local;

  ${CLASSNAME}Repository(this.remote, this.local);

  Future<List<${CLASSNAME}>> getAll() async {
    try {
      final items = await remote.getAll();
      await local.cache(items);
      return items;
    } catch (_) {
      return await local.getAll();
    }
  }

  Future<void> add(${CLASSNAME} item) async {
    await remote.add(item);
    await local.add(item);
  }

  Future<void> delete(String id) async {
    await remote.delete(id);
    await local.delete(id);
  }
}
EOF

# ---------------------------------------------------------------------
# CONTROLLER
# ---------------------------------------------------------------------
cat <<EOF > "$BASE/application/${FEATURE}_controller.dart"
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/repositories/${FEATURE}_repository.dart';
import '../data/datasources/${FEATURE}_remote_source.dart';
import '../data/datasources/${FEATURE}_local_source.dart';
import '../data/models/${FEATURE}.dart';

final ${FEATURE}RepositoryProvider = Provider<${CLASSNAME}Repository>((ref) {
  return ${CLASSNAME}Repository(${CLASSNAME}RemoteSource(), ${CLASSNAME}LocalSource());
});

final ${FEATURE}ControllerProvider =
    AsyncNotifierProvider<${CLASSNAME}Controller, List<${CLASSNAME}>>(
  ${CLASSNAME}Controller.new,
);

class ${CLASSNAME}Controller extends AsyncNotifier<List<${CLASSNAME}>> {
  late final ${CLASSNAME}Repository _repo;

  @override
  Future<List<${CLASSNAME}>> build() async {
    _repo = ref.watch(${FEATURE}RepositoryProvider);
    return _repo.getAll();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async => _repo.getAll());
  }

  Future<void> add(${CLASSNAME} p) async {
    await _repo.add(p);
    await refresh();
  }

  Future<void> delete(String id) async {
    await _repo.delete(id);
    await refresh();
  }
}
EOF
# ---------------------------------------------------------------------
# UI SCREEN
# ---------------------------------------------------------------------
cat <<EOF > "$BASE/presentation/screens/${FEATURE}_list_screen.dart"
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/${FEATURE}_controller.dart';
import '../../data/models/${FEATURE}.dart';

class ${CLASSNAME}ListScreen extends ConsumerWidget {
  const ${CLASSNAME}ListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(${FEATURE}ControllerProvider);
    final controller = ref.read(${FEATURE}ControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text('${CLASSNAME} List')),
      body: state.when(
        data: (items) => ListView.builder(
          itemCount: items.length,
          itemBuilder: (_, i) {
            final p = items[i];
            return ListTile(
              title: Text(p.name),
              subtitle: Text('Price: \$\${p.price}'),
              trailing: IconButton(
                icon: const Icon(Icons.delete),
                onPressed: () => controller.delete(p.id),
              ),
            );
          },
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, st) => Center(child: Text('Error: \$err')),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          controller.add(${CLASSNAME}(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            name: 'New ${CLASSNAME}',
            price: 10.0,
          ));
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
EOF


# ---------------------------------------------------------------------
# WIDGET
# ---------------------------------------------------------------------
cat <<EOF > "$BASE/presentation/widgets/${FEATURE}_card.dart"
import 'package:flutter/material.dart';

class ${CLASSNAME}Card extends StatelessWidget {
  final String title;
  const ${CLASSNAME}Card({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Text(title),
      ),
    );
  }
}
EOF

# ---------------------------------------------------------------------
# BUILD
# ---------------------------------------------------------------------
echo "Running build_runner for json_serializable..."
flutter pub run build_runner build --delete-conflicting-outputs
echo "✅ Full feature '$FEATURE' created successfully (Hive + Firebase + json_serializable)"
