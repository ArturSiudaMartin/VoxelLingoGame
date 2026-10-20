/// Minimal document store.
///
/// Everything the app persists goes through this interface, and every value is
/// a plain JSON map. That's the whole point: adding Firebase/DynamoDB later is
/// a new implementation of this file, not a rewrite of the app. Nothing above
/// this layer knows where the bytes live.
abstract class KeyValueStore {
  Future<void> init();

  Future<Map<String, dynamic>?> read(String key);

  Future<void> write(String key, Map<String, dynamic> value);

  Future<void> delete(String key);

  Future<List<String>> keys();
}

/// Keys used by the app. Collected here so it's obvious what a sync layer
/// would have to carry.
class StoreKeys {
  const StoreKeys._();

  /// Index of registered accounts: email -> credential record.
  static const credentials = 'credentials';

  /// Id of the account currently signed in.
  static const session = 'session';

  static String profile(String userId) => 'profile_$userId';

  static String progress(String userId) => 'progress_$userId';
}
