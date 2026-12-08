<table border="0">
  <tr>
    <td width="230" align="center" valign="middle">
      <img src="https://raw.githubusercontent.com/RandalSchwartz/BlocSignal/main/assets/logo.png" width="210" alt="bloc_signals_test" />
    </td>
    <td valign="middle">
      <h1>⚡ bloc_signals_test</h1>
      <p><strong><em>"With the rigor of BLoC and the flex and speed of Signals"</em></strong></p>
      <p>
        Declarative unit testing utilities for <a href="https://pub.dev/packages/bloc_signals">bloc_signals</a> 
        and <code>CubitSignal</code> instances.
      </p>
    </td>
  </tr>
</table>

`bloc_signals_test` provides `blocSignalTest`, a declarative helper tailored specifically for synchronous reactive signal state propagation, state de-duplication, and observer isolation.

---

## 🌐 Ecosystem Packages

The `BlocSignal` monorepo consists of 14 modular packages:

| Package                          | Version                                                                                                                        | Pub Points                                                                                                                                                   | Description                                                              |
| :------------------------------- | :----------------------------------------------------------------------------------------------------------------------------- | :----------------------------------------------------------------------------------------------------------------------------------------------------------- | :----------------------------------------------------------------------- |
| **`bloc_signals`**               | [![pub](https://img.shields.io/pub/v/bloc_signals.svg)](https://pub.dev/packages/bloc_signals)                                 | [![pub points](https://img.shields.io/pub/points/bloc_signals?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals/score)                 | Core pure Dart reactive state primitives bridging BLoC & Signals         |
| **`bloc_signals_flutter`**       | [![pub](https://img.shields.io/pub/v/bloc_signals_flutter.svg)](https://pub.dev/packages/bloc_signals_flutter)                 | [![pub points](https://img.shields.io/pub/points/bloc_signals_flutter?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_flutter/score) | Flutter UI bindings, providers, builders, listeners & selectors          |
| **`bloc_signals_bloc`**          | [![pub](https://img.shields.io/pub/v/bloc_signals_bloc.svg)](https://pub.dev/packages/bloc_signals_bloc)                       | [![pub points](https://img.shields.io/pub/points/bloc_signals_bloc?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_bloc/score)       | Classic BLoC 8/9 interop adapters & bidirectional event bridges          |
| **`bloc_signals_jaspr`**         | [![pub](https://img.shields.io/pub/v/bloc_signals_jaspr.svg)](https://pub.dev/packages/bloc_signals_jaspr)                     | [![pub points](https://img.shields.io/pub/points/bloc_signals_jaspr?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_jaspr/score)     | Jaspr web component integration and state binding for BlocSignal         |
| **`bloc_signals_riverpod`**      | [![pub](https://img.shields.io/pub/v/bloc_signals_riverpod.svg)](https://pub.dev/packages/bloc_signals_riverpod)               | [![pub points](https://img.shields.io/pub/points/bloc_signals_riverpod?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_riverpod/score) | Bidirectional Riverpod 3 interop adapters & provider extensions          |
| **`bloc_signals_hydrate`**       | [![pub](https://img.shields.io/pub/v/bloc_signals_hydrate.svg)](https://pub.dev/packages/bloc_signals_hydrate)                 | [![pub points](https://img.shields.io/pub/points/bloc_signals_hydrate?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_hydrate/score) | Automated synchronous local state persistence & hydration                |
| **`bloc_signals_replay`**        | [![pub](https://img.shields.io/pub/v/bloc_signals_replay.svg)](https://pub.dev/packages/bloc_signals_replay)                   | [![pub points](https://img.shields.io/pub/points/bloc_signals_replay?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_replay/score)   | Undo & redo state history tracking for CubitSignal and BlocSignal        |
| **`bloc_signals_otel`**          | [![pub](https://img.shields.io/pub/v/bloc_signals_otel.svg)](https://pub.dev/packages/bloc_signals_otel)                       | [![pub points](https://img.shields.io/pub/points/bloc_signals_otel?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_otel/score)       | OpenTelemetry tracing and span generation for state transitions          |
| **`bloc_signals_devtools`**      | [![pub](https://img.shields.io/pub/v/bloc_signals_devtools.svg)](https://pub.dev/packages/bloc_signals_devtools)               | [![pub points](https://img.shields.io/pub/points/bloc_signals_devtools?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_devtools/score) | Dedicated Flutter DevTools extension UI for inspecting BlocSignal containers             |
| **`bloc_signals_test`**          | [![pub](https://img.shields.io/pub/v/bloc_signals_test.svg)](https://pub.dev/packages/bloc_signals_test)                       | [![pub points](https://img.shields.io/pub/points/bloc_signals_test?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_test/score)       | Declarative unit testing utilities (`blocSignalTest`)                    |
| **`bloc_signals_lint`**          | [![pub](https://img.shields.io/pub/v/bloc_signals_lint.svg)](https://pub.dev/packages/bloc_signals_lint)                       | [![pub points](https://img.shields.io/pub/points/bloc_signals_lint?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_lint/score)       | Custom analyzer lint rules & automated IDE quick-fixes                   |
| **`bloc_signals_genui`**         | [![pub](https://img.shields.io/pub/v/bloc_signals_genui.svg)](https://pub.dev/packages/bloc_signals_genui)                     | [![pub points](https://img.shields.io/pub/points/bloc_signals_genui?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_genui/score)     | Pure-Dart A2UI streaming state machine & Generative UI runtime adapter   |
| **`bloc_signals_genui_flutter`** | [![pub](https://img.shields.io/pub/v/bloc_signals_genui_flutter.svg)](https://pub.dev/packages/bloc_signals_genui_flutter)     | [![pub points](https://img.shields.io/pub/points/bloc_signals_genui_flutter?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_genui_flutter/score) | Declarative Flutter surface containers & A2UI catalog widget adapters    |
| **`bloc_signals_genui_jaspr`**   | [![pub](https://img.shields.io/pub/v/bloc_signals_genui_jaspr.svg)](https://pub.dev/packages/bloc_signals_genui_jaspr)         | [![pub points](https://img.shields.io/pub/points/bloc_signals_genui_jaspr?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_genui_jaspr/score)     | Declarative Jaspr web components & DOM catalog adapters for A2UI         |

---

## ⚡ Key Features

- 🎯 **Declarative Assertions**: Verify emitted states in exact order using `expect`, seed initial states with `seed`, and assert derived signals with `expectComputed`.
- ⏱️ **Async & Virtual-Time Support**: Await asynchronous event handlers or timers using `wait`, or opt into `fakeAsync: true` with `elapse()` and `flushMicrotasks()` for zero-wall-clock-latency timer testing.
- ⏭️ **State Skipping**: Skip initial emissions using `skip`.
- 🚨 **Error Testing**: Verify exceptions reported to `onError`, rethrown `Error` subtypes (for example `StateError` or `ArgumentError`), and direct `CubitSignal` method throws using `errors`.
- 📡 **Telemetry Matchers**: Assert telemetry records with `expectTelemetry` and `isTelemetry(..., metadata: ...)` supporting literal values, `Matcher` predicates, and collection matchers.
- 🧹 **Automatic Cleanup**: Guarantees observer restoration and `bloc.close()` post-test.

---

## 🚀 Getting Started

Add `bloc_signals_test` to your `pubspec.yaml`:

```yaml
dev_dependencies:
  bloc_signals_test: ^1.1.1
  test: ^1.24.0
```

---

## 💡 Quick Examples

### 1. Cubit Unit Test (`blocSignalTest`)

```dart
import 'package:bloc_signals_test/bloc_signals_test.dart';
import 'package:test/test.dart';

void main() {
  group('CounterCubit', () {
    blocSignalTest<CounterCubit, int>(
      'emits [1] when increment is called',
      build: CounterCubit.new,
      act: (cubit) => cubit.increment(),
      expect: () => [1],
    );
    blocSignalTest<CounterCubit, int>(
      'emits [11] when seeded and asserts computed signals',
      build: CounterCubit.new,
      seed: () => 10,
      act: (cubit) => cubit.increment(),
      expect: () => [11],
      expectComputed: (cubit) => {
        cubit.doubled: greaterThanOrEqualTo(22),
      },
    );
  });
}
```

### 2. Async Event Bloc Test (`wait` & `errors`)

```dart
blocSignalTest<DataBloc, DataState>(
  'emits [DataLoading, DataLoaded] when FetchData succeeds',
  build: () => DataBloc(repository: mockRepo),
  act: (bloc) => bloc.add(FetchData()),
  wait: const Duration(milliseconds: 100),
  expect: () => [
    const DataLoading(),
    const DataLoaded('sample_data'),
  ],
);
```

### 3. Virtual-Time Testing (`fakeAsync`, `elapse`, & `flushMicrotasks`)

Pass `fakeAsync: true` to run `build`, `act`, and `wait` inside a `FakeAsync` zone so timers and delays complete instantaneously without wall-clock waiting:

```dart
blocSignalTest<SearchBloc, SearchState>(
  'debounces search queries in virtual time',
  build: SearchBloc.new,
  act: (bloc) {
    bloc.add(QueryChanged('da'));
    elapse(const Duration(milliseconds: 200));
    bloc.add(QueryChanged('dart'));
    elapse(const Duration(milliseconds: 300));
  },
  fakeAsync: true,
  expect: () => [const SearchResults('dart')],
);
```

Use `wait: const Duration(...)` with `fakeAsync: true` to advance the virtual clock after `act`, or call `flushMicrotasks()` inside `act` to drain microtasks without advancing virtual time.

### 4. Mocking & Faking for Widget & Golden Tests

In `BlocSignal`, `cubit.state` is a reactive `ReadonlySignal<S>` (which `BlocSignalBuilder`, `BlocSignalListener`, `BlocSignalSelector`, and `context.select` subscribe to inside reactive effects and computeds), while `cubit.value` (and `cubit.stateValue`) returns the raw `S` snapshot. Attempting to stub `when(() => cubit.state).thenReturn(MyLoadedState())` with `mocktail` will fail because `MyLoadedState` is not a `ReadonlySignal<MyState>`.

#### Idiomatic Fake (Recommended)

Because `CubitSignal` and `BlocSignal` are streamless and propagate state synchronously in the same frame, the cleanest pattern for widget and golden tests is either seeding a real container via `initialState:` or creating a lightweight `Fake` class:

```dart
class FakeUserCubit extends CubitSignal<UserState> implements UserCubit {
  FakeUserCubit({super.initialState = const UserInitial()});

  void emitState(UserState newState) => emit(newState);

  @override
  Future<void> refresh() async {}
}

// In testWidgets:
final fakeCubit = FakeUserCubit(initialState: const UserLoading());
addTearDown(fakeCubit.close);

await tester.pumpWidget(
  MaterialApp(
    home: BlocSignalProvider<UserCubit>.value(
      value: fakeCubit,
      child: const UserProfileView(),
    ),
  ),
);

fakeCubit.emitState(const UserLoaded('Alice'));
await tester.pump();
```

#### Stubbing with `mocktail` and a Backing `signal<S>()`

When you need `mocktail` verification (for example, `verify(() => mockCubit.refresh()).called(1)`), back `mockCubit.state` with a real `signal<S>()`, register a fallback state value for `equals(any(), any())`, and dispose the backing signal in `close()` via `addTearDown(mockCubit.close)`:

```dart
class MockUserCubit extends Mock implements UserCubit {}

// In main():
setUpAll(() => registerFallbackValue(const UserInitial()));

// In testWidgets:
final mockCubit = MockUserCubit();
final stateSignal = signal<UserState>(const UserInitial());
addTearDown(mockCubit.close);

when(() => mockCubit.state).thenReturn(stateSignal);
when(() => mockCubit.value).thenAnswer((_) => stateSignal.value);
when(() => mockCubit.stateValue).thenAnswer((_) => stateSignal.value);
when(() => mockCubit.equals(any(), any())).thenAnswer(
  (inv) => inv.positionalArguments[0] == inv.positionalArguments[1],
);
when(() => mockCubit.isClosed).thenReturn(false);
when(() => mockCubit.close()).thenAnswer((_) async => stateSignal.dispose());

// Trigger reactive widget rebuilds by mutating stateSignal.value:
stateSignal.value = const UserLoaded('Alice');
await tester.pump();
```

---

## 🤖 AI Coding Assistant Skill

This package is supported by an official pre-packaged [AI Coding Skill](https://github.com/RandalSchwartz/BlocSignal/tree/main/plugins/bloc-signals/skills/bloc-signals) representing unit testing patterns, observer isolation, and synchronous assertion guidelines for `BlocSignal`.

If you develop with AI coding assistants (such as Claude Code, Antigravity, Gemini, Cursor, or Codex), you can load the [`bloc-signals`](https://github.com/RandalSchwartz/BlocSignal/tree/main/plugins/bloc-signals/skills/bloc-signals) skill bundle to guide your assistant's code generation and analysis.

---

## 📜 License

MIT License. See [LICENSE](LICENSE) for details.
