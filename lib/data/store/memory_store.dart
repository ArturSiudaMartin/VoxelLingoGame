import 'key_value_store.dart';

/// In-memory store used by tests and by the web build.
///
/// path_provider has no web implementation, so running `flutter run -d chrome`
/// for a quick look falls back to this. State lasts for the session only —
/// fine for development, and web isn't a shipping target for the MVP.
class MemoryStore implements KeyValueStore {
  final Map<String, Map<String, dynamic>> _data = {};

  @override
  Future<void> init() async {}

  @override
  Future<Map<String, dynamic>?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, Map<String, dynamic> value) async {
    _data[key] = value;
  }

  @override
  Future<void> delete(String key) async => _data.remove(key);

  @override
  Future<List<String>> keys() async => _data.keys.toList();
}
