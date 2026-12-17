/// Platform browser bridge for `ThemeCubit` on non-browser (VM/SSR) targets.
class ThemeBrowserBridge() {
  /// Reads a raw string value from browser storage (returns `null` on VM/SSR).
  String? readStorage(String key) => null;

  /// Writes a raw string value to browser storage (no-op on VM/SSR).
  void writeStorage(String key, String value) {}

  /// Removes a key from browser storage (no-op on VM/SSR).
  void removeStorage(String key) {}

  /// Lists all keys currently stored in browser storage (empty on VM/SSR).
  List<String> listStorageKeys() => const [];

  /// Returns whether the host prefers a dark color scheme (defaults to `true`
  /// on VM/SSR).
  bool prefersDark() => true;

  /// Applies [resolvedTheme] (`'dark'` or `'light'`) to the document root
  /// (no-op on VM/SSR).
  void applyTheme(String resolvedTheme) {}

  /// Registers a listener for OS color-scheme changes (no-op on VM/SSR).
  void registerSystemThemeListener(void Function(bool prefersDark) onChanged) {}

  /// Unregisters the OS color-scheme change listener (no-op on VM/SSR).
  void unregisterSystemThemeListener() {}
}
