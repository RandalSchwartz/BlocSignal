import 'package:bloc_signals_jaspr/bloc_signals_jaspr.dart';
import 'package:blocsignal_website/src/cubits/navigation_browser_stub.dart'
    if (dart.library.js_interop) 'navigation_browser_web.dart';
import 'package:blocsignal_website/src/models/app_route.dart';

/// Cubit managing client-side navigation route state and browser history.
class NavigationCubit._(final NavigationBrowserBridge _browser)
    extends CubitSignal<AppRoute> {
  /// Creates a [NavigationCubit] initialized to the current URL route.
  factory() => NavigationCubit._(NavigationBrowserBridge());

  this : super(initialState: _browser.resolveCurrentRoute()) {
    _browser.registerListeners(_syncFromBrowser);
  }

  void _syncFromBrowser() {
    final next = _browser.resolveCurrentRoute();
    if (next != stateValue) {
      emit(next);
    }
  }

  /// Navigates to [targetRoute], pushing history state if in a browser.
  void navigate(AppRoute targetRoute) {
    if (stateValue == targetRoute) return;

    _browser.pushState(targetRoute.path);
    emit(targetRoute);
  }

  @override
  Future<void> close() async {
    _browser.unregisterListeners();
    await super.close();
  }
}
