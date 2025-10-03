#!/bin/bash

# Usage: ./make_feature.sh feature_name
# Example: ./make_feature.sh product

FEATURE=$1

if [ -z "$FEATURE" ]; then
  echo "Usage: ./make_feature.sh feature_name"
  exit 1
fi

# Capitalize first letter for class names
CLASSNAME="$(tr '[:lower:]' '[:upper:]' <<< ${FEATURE:0:1})${FEATURE:1}"

BASE="lib/features/$FEATURE"

mkdir -p $BASE/data/models
mkdir -p $BASE/data/repositories
mkdir -p $BASE/application
mkdir -p $BASE/presentation/screens
mkdir -p $BASE/presentation/widgets

# --- Entity (Freezed) ---
cat > $BASE/data/models/${FEATURE}.dart <<EOF
import 'package:freezed_annotation/freezed_annotation.dart';

part '${FEATURE}.freezed.dart';
part '${FEATURE}.g.dart';

@freezed
class $CLASSNAME with _\$$CLASSNAME {
  const factory $CLASSNAME({
    required String id,
    required String name,
    required double price,
  }) = _${CLASSNAME};

  factory $CLASSNAME.fromJson(Map<String, dynamic> json) =>
      _\$${CLASSNAME}FromJson(json);
}
EOF

# --- Repository (Single File) ---
cat > $BASE/data/repositories/${FEATURE}_repository.dart <<EOF
import '../models/${FEATURE}.dart';

class ${CLASSNAME}Repository {
  Future<List<$CLASSNAME>> getAll() async {
    // TODO: replace with Firebase/REST/Hive call
    return [
      $CLASSNAME(id: "1", name: "Sample $CLASSNAME", price: 9.99),
    ];
  }

  Future<$CLASSNAME?> getById(String id) async {
    return $CLASSNAME(id: id, name: "Item \$id", price: 19.99);
  }
}
EOF

# --- Application (Riverpod State + Controller) ---
cat > $BASE/application/${FEATURE}_state.dart <<EOF
import 'package:freezed_annotation/freezed_annotation.dart';
import '../data/models/${FEATURE}.dart';

part '${FEATURE}_state.freezed.dart';

@freezed
class ${CLASSNAME}State with _\$${CLASSNAME}State {
  const factory ${CLASSNAME}State.initial() = _Initial;
  const factory ${CLASSNAME}State.loading() = _Loading;
  const factory ${CLASSNAME}State.loaded(List<$CLASSNAME> items) = _Loaded;
  const factory ${CLASSNAME}State.error(String message) = _Error;
}
EOF

cat > $BASE/application/${FEATURE}_controller.dart <<EOF
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/repositories/${FEATURE}_repository.dart';
import '${FEATURE}_state.dart';

class ${CLASSNAME}Controller extends StateNotifier<${CLASSNAME}State> {
  final ${CLASSNAME}Repository repository;

  ${CLASSNAME}Controller(this.repository)
      : super(const ${CLASSNAME}State.initial());

  Future<void> fetchAll() async {
    state = const ${CLASSNAME}State.loading();
    try {
      final items = await repository.getAll();
      state = ${CLASSNAME}State.loaded(items);
    } catch (e, st) {
      // TODO: log error and stacktrace
      state = ${CLASSNAME}State.error(e.toString());
    }
  }
}

final ${FEATURE}RepositoryProvider = Provider<${CLASSNAME}Repository>(
  (ref) => ${CLASSNAME}Repository(),
);

final ${FEATURE}ControllerProvider =
    StateNotifierProvider.autoDispose<${CLASSNAME}Controller, ${CLASSNAME}State>(
  (ref) => ${CLASSNAME}Controller(ref.watch(${FEATURE}RepositoryProvider)),
);
EOF

# --- Presentation ---
cat > $BASE/presentation/screens/${FEATURE}_list_screen.dart <<EOF
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/${FEATURE}_controller.dart';
import '../../application/${FEATURE}_state.dart';

class ${CLASSNAME}ListScreen extends ConsumerWidget {
  const ${CLASSNAME}ListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(${FEATURE}ControllerProvider);

    return Scaffold(
      appBar: AppBar(title: Text('${CLASSNAME} List')),
      body: state.when(
        initial: () => const Center(child: Text('No data yet')),
        loading: () => const Center(child: CircularProgressIndicator()),
        loaded: (items) => ListView.builder(
          itemCount: items.length,
          itemBuilder: (_, i) => ListTile(title: Text(items[i].name)),
        ),
        error: (msg) => Center(child: Text('Error: \$msg')),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () =>
            ref.read(${FEATURE}ControllerProvider.notifier).fetchAll(),
        child: const Icon(Icons.refresh),
      ),
    );
  }
}
EOF

cat > $BASE/presentation/screens/${FEATURE}_detail_screen.dart <<EOF
import 'package:flutter/material.dart';

class ${CLASSNAME}DetailScreen extends StatelessWidget {
  const ${CLASSNAME}DetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${CLASSNAME} Detail')),
      body: const Center(child: Text('Details here')),
    );
  }
}
EOF

cat > $BASE/presentation/widgets/${FEATURE}_card.dart <<EOF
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

# --- Run build_runner automatically ---
echo "Running build_runner to generate Freezed & JSON code..."
dart run build_runner build --delete-conflicting-outputs

echo "✅ Feature '$FEATURE' created with ONE repository, Freezed + Riverpod (modern)"
