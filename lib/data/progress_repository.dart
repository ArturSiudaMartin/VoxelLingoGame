import 'models/progress.dart';
import 'store/key_value_store.dart';

/// Reads and writes the game state for one user.
///
/// An interface because there are two backings: SQLite on device (the real
/// one) and an in-memory store on web, where sqflite has no implementation.
abstract class ProgressRepository {
  Future<Progress> load(String userId);

  Future<void> save(String userId, Progress progress);
}

/// Document-store backing, used only by the web build and by tests that don't
/// care about persistence.
class KeyValueProgressRepository implements ProgressRepository {
  KeyValueProgressRepository(this._store);

  final KeyValueStore _store;

  @override
  Future<Progress> load(String userId) async {
    final raw = await _store.read(StoreKeys.progress(userId));
    if (raw == null) return Progress();
    return Progress.fromJson(raw);
  }

  @override
  Future<void> save(String userId, Progress progress) async {
    await _store.write(StoreKeys.progress(userId), progress.toJson());
  }
}
