import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
import 'package:bloc_signals_replay/bloc_signals_replay.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:fic_shopping_cart_example/src/cubit/cart_pricing_mixin.dart';
import 'package:fic_shopping_cart_example/src/cubit/shopping_cart_state.dart';
import 'package:fic_shopping_cart_example/src/models/cart_item.dart';
import 'package:signals_core/signals_core.dart';

/// An enterprise-ready shopping cart cubit that combines:
/// 1. Fast Immutable Collections ([IMap]) for true value equality and O(1) mutations.
/// 2. [HydratedMixin] for offline state persistence.
/// 3. [ReplayMixin] for uncorruptible time-travel undo and redo.
/// 4. [CartPricingMixin] for domain-specific pricing calculations and [computed] signals.
///
/// ```dart
/// final cubit = ShoppingCartCubit();
/// cubit.addItem(const CartItem(id: '1', title: 'Widget', price: 9.99));
/// print(cubit.subtotal.value); // 9.99
/// cubit.undo();
/// print(cubit.isCartEmpty.value); // true
/// ```
class ShoppingCartCubit extends HydratedCubitSignal<ShoppingCartState>
    with ReplayMixin<ShoppingCartState>, CartPricingMixin {
  /// Creates a [ShoppingCartCubit] with an empty cart.
  ShoppingCartCubit({
    HydratedStorage? storageOverride,
    int? undoLimit,
  })  : _storageOverride = storageOverride,
        super(
          initialState: (
            items: const IMap.empty(),
            promoCode: null,
            isCheckingOut: false,
          ),
        ) {
    if (undoLimit != null) {
      limit = undoLimit;
    }
  }

  final HydratedStorage? _storageOverride;

  @override
  HydratedStorage? get storageOverride => _storageOverride;

  /// Adds an item to the cart or increments its quantity if already present.
  void addItem(CartItem item) {
    final existing = value.items[item.id];
    final updatedItem = existing != null
        ? existing.copyWith(quantity: existing.quantity + item.quantity)
        : item;

    emit(
      (
        items: value.items.add(item.id, updatedItem),
        promoCode: value.promoCode,
        isCheckingOut: value.isCheckingOut,
      ),
    );
  }

  /// Updates the quantity of a specific item. Removes the item if quantity <= 0.
  void updateQuantity(String itemId, int newQuantity) {
    if (newQuantity <= 0) {
      removeItem(itemId);
      return;
    }

    final existing = value.items[itemId];
    if (existing == null || existing.quantity == newQuantity) return;

    emit(
      (
        items: value.items.add(
          itemId,
          existing.copyWith(quantity: newQuantity),
        ),
        promoCode: value.promoCode,
        isCheckingOut: value.isCheckingOut,
      ),
    );
  }

  /// Removes an item from the cart completely.
  void removeItem(String itemId) {
    if (!value.items.containsKey(itemId)) return;

    emit(
      (
        items: value.items.remove(itemId),
        promoCode: value.promoCode,
        isCheckingOut: value.isCheckingOut,
      ),
    );
  }

  /// Clears all items and active promo codes from the cart.
  void clearCart() {
    if (value.items.isEmpty && value.promoCode == null) return;

    emit(
      (
        items: const IMap.empty(),
        promoCode: null,
        isCheckingOut: false,
      ),
    );
  }

  /// Applies or clears a promotional discount code.
  void applyPromoCode(String? code) {
    final cleanCode = code?.trim();
    final effectiveCode =
        cleanCode == null || cleanCode.isEmpty ? null : cleanCode;
    if (value.promoCode == effectiveCode) return;

    emit(
      (
        items: value.items,
        promoCode: effectiveCode,
        isCheckingOut: value.isCheckingOut,
      ),
    );
  }

  /// Initiates or completes a checkout flow.
  void setCheckingOut(bool isCheckingOut) {
    if (value.isCheckingOut == isCheckingOut) return;

    emit(
      (
        items: value.items,
        promoCode: value.promoCode,
        isCheckingOut: isCheckingOut,
      ),
    );
  }

  @override
  Map<String, dynamic>? toJson(ShoppingCartState state) {
    return {
      'promoCode': state.promoCode,
      'items': state.items.unlock.map(
        (key, item) => MapEntry(key, item.toJson()),
      ),
    };
  }

  @override
  ShoppingCartState? fromJson(dynamic json) {
    if (json case {'items': final Map<String, dynamic> rawItems}) {
      final restoredItems = <String, CartItem>{};

      for (final MapEntry(:key, :value) in rawItems.entries) {
        final parsed = CartItem.fromJson(value);
        if (parsed != null) {
          restoredItems[key] = parsed;
        }
      }

      final promoCode = switch (json) {
        {'promoCode': final String promo} => promo,
        _ => null,
      };

      return (
        items: restoredItems.lock,
        promoCode: promoCode,
        isCheckingOut: false,
      );
    }
    return null;
  }
}
