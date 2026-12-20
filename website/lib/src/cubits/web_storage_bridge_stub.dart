/// Platform browser storage bridge for non-browser (VM/SSR) targets.
class WebStorageBridge() {
  /// Reads a raw string value from browser storage (returns `null` on VM/SSR).
  String? readStorage(String key) => null;

  /// Writes a raw string value to browser storage (no-op on VM/SSR).
  void writeStorage(String key, String value) {}

  /// Removes a key from browser storage (no-op on VM/SSR).
  void removeStorage(String key) {}

  /// Lists all keys currently stored in browser storage (empty on VM/SSR).
  List<String> listStorageKeys() => const [];
}
