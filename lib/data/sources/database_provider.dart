import 'package:alchronos/app_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provider for the shared [AppDatabase] instance.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
