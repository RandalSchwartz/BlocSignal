import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
import 'package:blocsignal_website/src/cubits/theme_browser_stub.dart'
    if (dart.library.js_interop) 'theme_browser_web.dart';
import 'package:blocsignal_website/src/cubits/web_local_storage_hydrated_storage.dart';
import 'package:meta/meta.dart';

/// User-selected theme preference mode.
enum ThemePreference() {
  /// Follow the operating system color-scheme preference.
  system,

  /// Force light mode regardless of operating system preference.
  light,

  /// Force dark mode regardless of operating system preference.
  dark,
}

/// Concrete visual theme applied to the document root.
enum ResolvedTheme() {
  /// Dark color palette.
  dark,

  /// Light color palette.
  light,
}

/// Immutable state snapshot managed by [ThemeCubit].
@immutable
class const ThemeState({
  required final ThemePreference preference,
  required final ResolvedTheme resolvedTheme,
}) {
  /// Creates a copy of this state with selectively updated fields.
  ThemeState copyWith({
    ThemePreference? preference,
    ResolvedTheme? resolvedTheme,
  }) => ThemeState(
    preference: preference ?? this.preference,
    resolvedTheme: resolvedTheme ?? this.resolvedTheme,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ThemeState &&
          other.preference == preference &&
          other.resolvedTheme == resolvedTheme;

  @override
  int get hashCode => Object.hash(preference, resolvedTheme);

  @override
  String toString() =>
      'ThemeState(preference: ${preference.name}, '
      'resolvedTheme: ${resolvedTheme.name})';
}

/// Hydrated cubit managing the website's color theme preference, persistence,
/// DOM synchronization, and OS `prefers-color-scheme` listener lifecycle.
class ThemeCubit._(final ThemeBrowserBridge _browser, HydratedStorage storage)
    extends HydratedCubitSignal<ThemeState> {
  /// Creates a [ThemeCubit] backed by browser `localStorage` and `matchMedia`.
  factory() {
    final browser = ThemeBrowserBridge();
    return ThemeCubit._(browser, WebLocalStorageHydratedStorage(browser));
  }

  /// Creates a [ThemeCubit] with explicit [browser] and [storage] dependencies
  /// for unit and component testing.
  @visibleForTesting
  factory withDependencies({
    required ThemeBrowserBridge browser,
    required HydratedStorage storage,
  }) => ThemeCubit._(browser, storage);

  this
    : super(
        initialState: ThemeState(
          preference: ThemePreference.system,
          resolvedTheme: _resolveSystemTheme(_browser),
        ),
        storage: storage,
      ) {
    _safeApplyTheme(stateValue.resolvedTheme);
    _safeRegisterListener();
  }

  static ResolvedTheme _resolveSystemTheme(ThemeBrowserBridge browser) {
    try {
      return browser.prefersDark() ? ResolvedTheme.dark : ResolvedTheme.light;
    } on Exception catch (_) {
      return ResolvedTheme.dark;
    }
  }

  @override
  String get storagePrefix => 'ThemeCubit';

  @override
  ThemeState? fromJson(dynamic json) {
    if (json is! Map) return null;
    final raw = json['preference'];
    if (raw is! String) return null;
    final preference = switch (raw) {
      'system' => ThemePreference.system,
      'light' => ThemePreference.light,
      'dark' => ThemePreference.dark,
      _ => null,
    };
    if (preference == null) return null;
    return ThemeState(
      preference: preference,
      resolvedTheme: _resolveForPreference(preference),
    );
  }

  @override
  Map<String, dynamic> toJson(ThemeState state) => <String, dynamic>{
    'preference': state.preference.name,
  };

  /// Computes the next [ThemePreference] that [cycleTheme] will transition to.
  ///
  /// The 3-state cycle guarantees an immediate visual change on the first click
  /// from [ThemePreference.system] while keeping all three modes reachable in
  /// three clicks for both dark and light OS defaults:
  /// - OS dark: `system (dark)` -> `light` -> `dark` -> `system (dark)`
  /// - OS light: `system (light)` -> `dark` -> `light` -> `system (light)`
  ThemePreference nextPreference() {
    final systemTheme = _resolveSystemTheme(_browser);
    return switch (stateValue.preference) {
      ThemePreference.system =>
        stateValue.resolvedTheme == ResolvedTheme.dark
            ? ThemePreference.light
            : ThemePreference.dark,
      ThemePreference.light =>
        systemTheme == ResolvedTheme.dark
            ? ThemePreference.dark
            : ThemePreference.system,
      ThemePreference.dark =>
        systemTheme == ResolvedTheme.light
            ? ThemePreference.light
            : ThemePreference.system,
    };
  }

  /// Sets the explicit [preference], persists it, and synchronizes the DOM.
  void setPreference(ThemePreference preference) {
    if (isClosed) return;
    final resolved = _resolveForPreference(preference);
    final nextState = ThemeState(
      preference: preference,
      resolvedTheme: resolved,
    );
    emit(nextState);
    _safeApplyTheme(resolved);
  }

  /// Advances the theme to [nextPreference].
  void cycleTheme() => setPreference(nextPreference());

  ResolvedTheme _resolveForPreference(ThemePreference preference) =>
      switch (preference) {
        ThemePreference.light => ResolvedTheme.light,
        ThemePreference.dark => ResolvedTheme.dark,
        ThemePreference.system => _resolveSystemTheme(_browser),
      };

  void _onSystemThemeChanged(bool prefersDark) {
    if (isClosed) return;
    if (stateValue.preference != ThemePreference.system) return;
    final resolved = prefersDark ? ResolvedTheme.dark : ResolvedTheme.light;
    if (stateValue.resolvedTheme == resolved) return;
    emit(stateValue.copyWith(resolvedTheme: resolved));
    _safeApplyTheme(resolved);
  }

  void _safeApplyTheme(ResolvedTheme resolved) {
    try {
      _browser.applyTheme(resolved.name);
    } on Exception catch (error, stackTrace) {
      onError(error, stackTrace);
    }
  }

  void _safeRegisterListener() {
    try {
      _browser.registerSystemThemeListener(_onSystemThemeChanged);
    } on Exception catch (error, stackTrace) {
      onError(error, stackTrace);
    }
  }

  @override
  Future<void> close() async {
    try {
      _browser.unregisterSystemThemeListener();
    } on Exception catch (error, stackTrace) {
      onError(error, stackTrace);
    }
    await super.close();
  }
}
