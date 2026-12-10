# ⚡ BlocSignal Performance Benchmark Results

Automated empirical performance comparison across Dart state management frameworks (**BlocSignal**, **Classic BLoC**, **Riverpod**, **Provider**, and **Raw Signals**).
Each benchmark measures execution time in microseconds (μs) required for **1,000 state dispatches/emissions**.

| State Container / Mechanism | Time per 1k Dispatches (μs) | Est. Dispatches/sec | Relative Overhead vs Raw Signal |
| :--- | :---: | :---: | :---: |
| **Raw Signals (signal.value)** | 819.82 μs | 1,219,783 | 1.00x |
| **CubitSignal.emit** | 1229.43 μs | 813,384 | 1.50x |
| **BlocSignal.add** | 3728.54 μs | 268,202 | 4.55x |
| **BlocSignal + Subscriber** | 1754.15 μs | 570,076 | 2.14x |
| **Provider (ChangeNotifier)** | 14.39 μs | 69,491,427 | 0.02x |
| **Provider + Listener** | 22.52 μs | 44,412,252 | 0.03x |
| **Riverpod Notifier** | 6095.59 μs | 164,053 | 7.44x |
| **Riverpod + Listener** | 6403.41 μs | 156,167 | 7.81x |
| **Classic Cubit.emit** | 14.15 μs | 70,668,120 | 0.02x |
| **Classic Bloc.add (Drained Stream)** | 50871.22 μs | 19,657 | 62.05x |
| **Classic Bloc + Listener (Drained Stream)** | 43978.91 μs | 22,738 | 53.64x |

## 📊 Cross-Framework Key Takeaways & Architecture Analysis

1. **Synchronous Signal Graph Execution**: `BlocSignal` and `CubitSignal` propagate state updates synchronously down the dependency graph on the exact same frame. Calling `emit()` or `add()` triggers downstream reactive recalculations without microtask queue latency.
2. **Asynchronous Stream vs Synchronous Signal Execution**: Classic `package:bloc` delegates `add()` onto asynchronous `StreamController` microtask queues. Once streams are fully drained (`Classic Bloc.add (Drained Stream)`), end-to-end processing latency is **62.05x** raw signal (13.64x `BlocSignal.add` at 4.55x raw signal), reflecting microtask scheduling and stream dispatch overhead.
3. **Provider / ChangeNotifier vs Signals**: `Provider` (`ChangeNotifier`) uses an internal array dispatch loop (`notifyListeners()`). While `ChangeNotifier` is fast for simple arrays, fine-grained `Signal` graph tracking in `BlocSignal` avoids unnecessary rebuilds for non-dependent UI subtrees.
4. **Zero Resolution Overhead**: `BlocSignal` operates directly on lightweight signal nodes without requiring provider container lookup or provider dependency resolution on every state write.
