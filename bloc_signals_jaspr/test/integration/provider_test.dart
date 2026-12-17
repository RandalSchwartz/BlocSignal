// Characterization tests for the Jaspr `BlocSignalProvider`: which container a
// descendant sees, how many times it rebuilds, and when a `context.select`
// subscription is released.
//
// This package's provider is a line-by-line twin of the Flutter one and takes
// the same fixes, but it rides on different framework hooks --
// `deactivateDependent` rather than `removeDependent`, the binding's
// post-frame queue rather than `WidgetsBinding` -- against a pre-1.0
// dependency. Without a suite here, a jaspr bump silently restores whatever
// these pin and the Flutter suite cannot fail for it.
//
// The load-bearing assertions are selector *call* counts, not rendered output.
// A subscription that outlived its component checks nothing before recomputing
// its selector, so the only way to see it is to count how often the selector
// runs.

import 'package:bloc_signals_jaspr/bloc_signals_jaspr.dart';
import 'package:bloc_signals_jaspr/src/bloc_signal_provider.dart'
    show debugDisposeSelectSubscription;
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/jaspr_test.dart';

/// The container under test.
class CounterCubit extends CubitSignal<int> {
  /// Creates a counter starting at [initial].
  CounterCubit([int initial = 0]) : super(initialState: initial);

  /// Advances the counter by one.
  void increment() => emit(stateValue + 1);
}

class _ThemeCubit extends CubitSignal<String> {
  _ThemeCubit([String initial = 'light']) : super(initialState: initial);

  void toggle() => emit(stateValue == 'light' ? 'dark' : 'light');
}

/// One entry per build of whichever child is mounted.
final List<String> builds = <String>[];

/// How many times [counterOf] has been called since the last [setUp].
int selectorCalls = 0;

/// Reads the counter out of a container.
///
/// A top-level function rather than a closure written at the call site: two
/// closures written at the same site do not compare equal, so a call-site
/// closure makes the selector path rebind on every build and hides whatever a
/// test is trying to isolate.
int counterOf(CounterCubit bloc) {
  selectorCalls++;
  return bloc.stateValue;
}

/// Depends on the container's state through the selector path.
class SelectingChild extends StatelessComponent {
  /// Creates a [SelectingChild].
  const SelectingChild({super.key});

  @override
  Component build(BuildContext context) {
    builds.add('select:${context.select<CounterCubit, int>(counterOf)}');
    return const Component.empty();
  }
}

/// Selects on some builds and not others, which is what a component whose
/// layout depends on a flag does.
class MaybeSelectingChild extends StatelessComponent {
  /// Creates a [MaybeSelectingChild] that reads the counter iff [selecting].
  const MaybeSelectingChild({required this.selecting, super.key});

  /// Whether this build calls `context.select` at all.
  final bool selecting;

  @override
  Component build(BuildContext context) {
    if (!selecting) {
      builds.add('plain');
      return const Component.empty();
    }
    builds.add('select:${context.select<CounterCubit, int>(counterOf)}');
    return const Component.empty();
  }
}

/// Depends on the provider, so it rebuilds when the container is replaced.
class WatchingChild extends StatelessComponent {
  /// Creates a [WatchingChild].
  const WatchingChild({super.key});

  @override
  Component build(BuildContext context) {
    builds.add('watch:${context.watch<CounterCubit>().stateValue}');
    return const Component.empty();
  }
}

/// A parent that can be made to rebuild its subtree on demand.
///
/// Needed because `pumpComponent` is not Flutter's `pumpWidget`: it attaches a
/// brand-new root element every call and abandons the previous tree without
/// deactivating it, so a second `pumpComponent` never models a component
/// leaving the tree. Driving the change from inside one mounted tree does.
class Host extends StatefulComponent {
  /// Creates a [Host] rendering [childBuilder] for the current generation.
  const Host(this.childBuilder, {super.key});

  /// Builds the subtree for a given generation.
  final Component Function(int generation) childBuilder;

  @override
  State<Host> createState() => HostState();
}

/// The state behind [Host]; [bump] is what a test calls to force one rebuild.
class HostState extends State<Host> {
  /// The most recently mounted host, so a test can drive it.
  static HostState? current;

  /// How many times [bump] has been called.
  int generation = 0;

  @override
  void initState() {
    super.initState();
    current = this;
  }

  /// Rebuilds the subtree with the next generation number.
  void bump() => setState(() => generation++);

  @override
  Component build(BuildContext context) => component.childBuilder(generation);
}

/// Reads the container without registering any dependency.
class ReadingChild extends StatelessComponent {
  /// Creates a [ReadingChild].
  const ReadingChild({super.key});

  @override
  Component build(BuildContext context) {
    builds.add('read:${context.read<CounterCubit>().stateValue}');
    return const Component.empty();
  }
}

/// Depends on the container's state through `context.value`.
class ValueChild extends StatelessComponent {
  /// Creates a [ValueChild].
  const ValueChild({super.key});

  @override
  Component build(BuildContext context) {
    builds.add('value:${context.value<CounterCubit, int>()}');
    return const Component.empty();
  }
}

/// Mutates the bloc during `State.deactivate()`.
class DeactivateMutator extends StatefulComponent {
  /// Creates a [DeactivateMutator] that invokes [onDeactivate] on deactivate.
  const DeactivateMutator({required this.onDeactivate, super.key});

  /// Callback invoked during `deactivate()`.
  final void Function() onDeactivate;

  @override
  State<DeactivateMutator> createState() => _DeactivateMutatorState();
}

class _DeactivateMutatorState extends State<DeactivateMutator> {
  @override
  void deactivate() {
    component.onDeactivate();
    super.deactivate();
  }

  @override
  Component build(BuildContext context) => const Component.empty();
}

void main() {
  setUp(() {
    builds.clear();
    selectorCalls = 0;
  });

  group('a selecting child', () {
    testComponents('reads the container through the selector path',
        (tester) async {
      final handed = CounterCubit();
      addTearDown(handed.close);

      tester.pumpComponent(
        BlocSignalProvider<CounterCubit>.value(
          value: handed,
          child: const SelectingChild(),
        ),
      );
      await tester.pump();

      expect(builds, ['select:0']);

      handed.increment();
      await tester.pump();
      expect(builds, ['select:0', 'select:1']);
    });

    // Pins F23 in the Jaspr twin. There is no `deactivateDependent` hook and no
    // other unmount path for selector state; the trim runs on
    // `scheduleMicrotask` with no mounted check at all, and `_selectFinalizer`
    // is best-effort.
    testComponents(
        '(Issue #298: F23) cancels its subscription cleanly when it leaves the '
        'tree', (tester) async {
      final handed = CounterCubit();
      addTearDown(handed.close);

      tester.pumpComponent(
        Host(
          (generation) => BlocSignalProvider<CounterCubit>.value(
            value: handed,
            child: generation == 0
                ? const SelectingChild()
                : const Component.empty(),
          ),
        ),
      );
      await tester.pump();
      expect(builds, ['select:0']);

      HostState.current!.bump();
      await tester.pump();

      expect(
        handed.increment,
        returnsNormally,
        reason: 'the emission should be clean and not throw',
      );
      await tester.pump();
      expect(builds, ['select:0']);
    });

    // Pins F25 in the Jaspr twin.
    testComponents(
        '(Issue #298: F25) releases its subscription when component stops '
        'selecting', (tester) async {
      final handed = CounterCubit();
      addTearDown(handed.close);

      tester.pumpComponent(
        Host(
          (generation) => BlocSignalProvider<CounterCubit>.value(
            value: handed,
            child: MaybeSelectingChild(selecting: generation == 0),
          ),
        ),
      );
      await tester.pump();
      expect(builds, ['select:0']);

      HostState.current!.bump();
      await tester.pump();
      final callsBefore = selectorCalls;

      handed.increment();
      await tester.pump();
      expect(selectorCalls, callsBefore);

      handed.increment();
      await tester.pump();
      expect(selectorCalls, callsBefore);
    });

    testComponents(
        '(Issue #327: R13) deterministically disposes selector subscription '
        'when root component is replaced via pumpComponent without relying on '
        'AssertionError', (tester) async {
      final handed = CounterCubit();
      addTearDown(handed.close);

      tester.pumpComponent(
        BlocSignalProvider<CounterCubit>.value(
          value: handed,
          child: const SelectingChild(),
        ),
      );
      await tester.pump();
      expect(builds, ['select:0']);

      // Replace the root tree directly without deactivating the previous root.
      tester.pumpComponent(const Component.empty());
      await tester.pump();

      final callsBefore = selectorCalls;
      handed.increment();
      await tester.pump();
      handed.increment();
      await tester.pump();

      expect(selectorCalls, callsBefore);
      expect(builds, ['select:0']);
    });

    testComponents(
        '(Issue #327: R13) deterministically disposes selector subscription '
        'when provider subtree unmounts', (tester) async {
      final handed = CounterCubit();
      addTearDown(handed.close);

      tester.pumpComponent(
        Host(
          (generation) => generation == 0
              ? BlocSignalProvider<CounterCubit>.value(
                  value: handed,
                  child: const SelectingChild(),
                )
              : const Component.empty(),
        ),
      );
      await tester.pump();
      expect(builds, ['select:0']);

      HostState.current!.bump();
      await tester.pump();
      final callsBefore = selectorCalls;

      handed.increment();
      await tester.pump();
      expect(selectorCalls, callsBefore);
      expect(builds, ['select:0']);
    });

    testComponents(
        '(Issue #327: R13) updates inherited element reference when ancestor '
        'provider element is replaced above GlobalKey child', (tester) async {
      final first = CounterCubit();
      final second = CounterCubit(10);
      addTearDown(first.close);
      addTearDown(second.close);

      const childKey = GlobalObjectKey('selecting_child_r13');

      tester.pumpComponent(
        Host(
          (generation) => generation == 0
              ? BlocSignalProvider<CounterCubit>.value(
                  key: const ValueKey('p1'),
                  value: first,
                  child: const SelectingChild(key: childKey),
                )
              : BlocSignalProvider<CounterCubit>.value(
                  key: const ValueKey('p2'),
                  value: second,
                  child: const SelectingChild(key: childKey),
                ),
        ),
      );
      await tester.pump();
      expect(builds, ['select:0']);

      HostState.current!.bump();
      await tester.pump();
      expect(builds, ['select:0', 'select:10']);

      second.increment();
      await tester.pump();
      expect(builds, ['select:0', 'select:10', 'select:11']);
    });

    testComponents(
        '(Issue #327: R13) preserves selector subscription when entire '
        'provider subtree is reparented via GlobalKey', (tester) async {
      final cubit = CounterCubit();
      addTearDown(cubit.close);

      const subtreeKey = GlobalObjectKey('provider_subtree_r13');
      final subtree = Component.element(
        tag: 'div',
        key: subtreeKey,
        children: [
          BlocSignalProvider<CounterCubit>.value(
            value: cubit,
            child: const SelectingChild(),
          ),
        ],
      );

      tester.pumpComponent(
        Host(
          (generation) => generation == 0
              ? Component.element(tag: 'div', children: [subtree])
              : Component.element(
                  tag: 'section',
                  children: [
                    Component.element(tag: 'div', children: [subtree]),
                  ],
                ),
        ),
      );
      await tester.pump();
      expect(builds, ['select:0']);
      expect(selectorCalls, 1);

      HostState.current!.bump();
      await tester.pump();
      expect(
        selectorCalls,
        1,
        reason: 'reparenting via GlobalKey must preserve the existing '
            'subscription without tearing down and re-evaluating the selector',
      );
      expect(builds, ['select:0', 'select:0']);

      cubit.increment();
      await tester.pump();
      expect(selectorCalls, 2);
      expect(builds, ['select:0', 'select:0', 'select:1']);
    });
  });

  group('a watching child', () {
    testComponents('rebuilds when the container instance is replaced',
        (tester) async {
      final first = CounterCubit();
      final second = CounterCubit(9);
      addTearDown(first.close);
      addTearDown(second.close);

      tester.pumpComponent(
        Host(
          (generation) => BlocSignalProvider<CounterCubit>.value(
            value: generation == 0 ? first : second,
            child: const WatchingChild(),
          ),
        ),
      );
      await tester.pump();
      expect(builds, ['watch:0']);

      HostState.current!.bump();
      await tester.pump();
      expect(builds, ['watch:0', 'watch:9']);
    });
  });

  group('a provider that creates its own container', () {
    testComponents('closes it when the provider leaves the tree',
        (tester) async {
      late CounterCubit created;

      tester.pumpComponent(
        Host(
          (generation) => generation == 0
              ? BlocSignalProvider<CounterCubit>(
                  create: (_) => created = CounterCubit(7),
                  lazy: false,
                  child: const ReadingChild(),
                )
              : const Component.empty(),
        ),
      );
      await tester.pump();
      expect(created.isClosed, isFalse);

      HostState.current!.bump();
      await tester.pump();

      expect(created.isClosed, isTrue);
    });

    testComponents('leaves a handed-in container open', (tester) async {
      final handed = CounterCubit();
      addTearDown(handed.close);

      tester.pumpComponent(
        Host(
          (generation) => generation == 0
              ? BlocSignalProvider<CounterCubit>.value(
                  value: handed,
                  child: const ReadingChild(),
                )
              : const Component.empty(),
        ),
      );
      await tester.pump();

      HostState.current!.bump();
      expect(handed.isClosed, isFalse);
    });

    testComponents(
      'lazily, does not rebuild a watching child when container did '
      'not change',
      (tester) async {
        tester.pumpComponent(
          Host(
            (_) => BlocSignalProvider<CounterCubit>(
              create: (_) => CounterCubit(),
              child: const WatchingChild(),
            ),
          ),
        );
        await tester.pump();
        expect(builds, ['watch:0']);

        HostState.current!.bump();
        await tester.pump();
        expect(builds, ['watch:0']);

        HostState.current!.bump();
        await tester.pump();
        expect(builds, ['watch:0']);
      },
    );

    testComponents(
        'lazily, does not rebuild a selecting child when container did '
        'not change', (tester) async {
      late CounterCubit cubit;
      tester.pumpComponent(
        Host(
          (_) => BlocSignalProvider<CounterCubit>(
            create: (_) => cubit = CounterCubit(),
            child: const SelectingChild(),
          ),
        ),
      );
      await tester.pump();
      expect(builds, ['select:0']);

      HostState.current!.bump();
      await tester.pump();
      expect(builds, ['select:0']);

      HostState.current!.bump();
      await tester.pump();
      expect(builds, ['select:0']);

      cubit.increment();
      await tester.pump();
      expect(builds, ['select:0', 'select:1']);
    });

    testComponents(
        '(Issue #298: F5) lazily, does not re-run a throwing factory on '
        'subsequent rebuilds', (tester) async {
      var factoryCalls = 0;
      tester.pumpComponent(
        Host(
          (_) => BlocSignalProvider<CounterCubit>(
            create: (_) {
              factoryCalls++;
              throw StateError('factory failed');
            },
            child: Builder(
              builder: (context) {
                expect(
                  () => context.watch<CounterCubit>(),
                  throwsA(isA<StateError>()),
                );
                return const Component.empty();
              },
            ),
          ),
        ),
      );
      await tester.pump();
      expect(factoryCalls, 1);

      HostState.current!.bump();
      await tester.pump();
      expect(factoryCalls, 1);
    });
  });

  group('(Issue #574: GlobalKey reparenting during sibling deactivate())', () {
    for (final probeFirst in [true, false]) {
      final orderLabel = probeFirst ? '[probe, mutator]' : '[mutator, probe]';

      testComponents(
          '(Issue #574: context.select) updates GlobalKey-reparented identical '
          'StatelessComponent when sibling deactivate() mutates bloc '
          '$orderLabel', (tester) async {
        final cubit = CounterCubit();
        addTearDown(cubit.close);

        final probeKey = GlobalObjectKey('issue_574_select_probe_$orderLabel');
        final probe = SelectingChild(key: probeKey);
        final mutator = DeactivateMutator(onDeactivate: cubit.increment);

        tester.pumpComponent(
          Host(
            (generation) => BlocSignalProvider<CounterCubit>.value(
              value: cubit,
              child: generation == 0
                  ? Component.element(
                      tag: 'div',
                      children:
                          probeFirst ? [probe, mutator] : [mutator, probe],
                    )
                  : Component.element(
                      tag: 'section',
                      children: [
                        Component.element(
                          tag: 'div',
                          children: [
                            if (generation == 1)
                              probe
                            else
                              SelectingChild(key: probeKey),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
        );
        await tester.pump();
        expect(builds, ['select:0']);

        HostState.current!.bump();
        await tester.pump();
        expect(builds, ['select:0', 'select:1']);

        // Unrelated ancestor rebuild with unchanged bloc, selector, and equals
        // must not re-evaluate the selector (_hasPendingUpdate was cleared).
        final callsAfterReconcile = selectorCalls;
        HostState.current!.bump();
        await tester.pump();
        expect(selectorCalls, callsAfterReconcile);
        expect(builds, ['select:0', 'select:1', 'select:1']);

        cubit.increment();
        await tester.pump();
        expect(builds, ['select:0', 'select:1', 'select:1', 'select:2']);
      });

      testComponents(
          '(Issue #574: context.value) updates GlobalKey-reparented identical '
          'StatelessComponent when sibling deactivate() mutates bloc '
          '$orderLabel', (tester) async {
        final cubit = CounterCubit();
        addTearDown(cubit.close);

        final probeKey = GlobalObjectKey('issue_574_value_probe_$orderLabel');
        final probe = ValueChild(key: probeKey);
        final mutator = DeactivateMutator(onDeactivate: cubit.increment);

        tester.pumpComponent(
          Host(
            (generation) => BlocSignalProvider<CounterCubit>.value(
              value: cubit,
              child: generation == 0
                  ? Component.element(
                      tag: 'div',
                      children:
                          probeFirst ? [probe, mutator] : [mutator, probe],
                    )
                  : Component.element(
                      tag: 'section',
                      children: [
                        Component.element(tag: 'div', children: [probe]),
                      ],
                    ),
            ),
          ),
        );
        await tester.pump();
        expect(builds, ['value:0']);

        HostState.current!.bump();
        await tester.pump();
        expect(builds, ['value:0', 'value:1']);

        cubit.increment();
        await tester.pump();
        expect(builds, ['value:0', 'value:1', 'value:2']);
      });
    }

    for (final probeFirst in [true, false]) {
      final orderLabel = probeFirst ? '[probe, mutator]' : '[mutator, probe]';

      testComponents(
          '(Issue #574: permanent unmount) disposes subscription in microtask '
          'when sibling deactivate() mutates bloc during permanent unmount '
          '$orderLabel', (tester) async {
        final cubit = CounterCubit();
        addTearDown(cubit.close);

        final mutator = DeactivateMutator(onDeactivate: cubit.increment);

        tester.pumpComponent(
          Host(
            (generation) => BlocSignalProvider<CounterCubit>.value(
              value: cubit,
              child: generation == 0
                  ? Component.element(
                      tag: 'div',
                      children: probeFirst
                          ? [const SelectingChild(), mutator]
                          : [mutator, const SelectingChild()],
                    )
                  : const Component.empty(),
            ),
          ),
        );
        await tester.pump();
        expect(builds, ['select:0']);
        expect(selectorCalls, 1);

        HostState.current!.bump();
        await tester.pump();
        expect(builds, ['select:0']);
        final callsAfterUnmount = selectorCalls;

        cubit.increment();
        await tester.pump();
        expect(builds, ['select:0']);
        expect(selectorCalls, callsAfterUnmount);
      });
    }

    testComponents(
        '(Issue #570: disposed slot reactivation) replaces disposed '
        '_SelectSubscription slot when element rebuilds under the same '
        'provider', (tester) async {
      final cubit = CounterCubit();
      addTearDown(cubit.close);

      BuildContext? capturedContext;

      tester.pumpComponent(
        Host(
          (generation) => BlocSignalProvider<CounterCubit>.value(
            value: cubit,
            child: Builder(
              builder: (context) {
                capturedContext = context;
                builds.add(
                  'select:${context.select<CounterCubit, int>(counterOf)}',
                );
                return const Component.empty();
              },
            ),
          ),
        ),
      );
      await tester.pump();
      expect(builds, ['select:0']);

      // Simulate _SelectSubscription.dispose() while detached before
      // rebuilding under the same provider.
      debugDisposeSelectSubscription<CounterCubit>(capturedContext!);
      cubit.increment();
      await tester.pump();
      expect(builds, ['select:0']);

      // Rebuild the element under the same provider: must replace the disposed
      // slot, return fresh state (1), and keep listening for future updates.
      HostState.current!.bump();
      await tester.pump();
      expect(builds, ['select:0', 'select:1']);

      cubit.increment();
      await tester.pump();
      expect(builds, ['select:0', 'select:1', 'select:2']);
    });

    testComponents(
        '(Issue #570: GlobalKey reparenting) keeps subscription live when '
        'GlobalKey-reparented element reactivates in same build pass after '
        'sibling deactivate() emission', (tester) async {
      final cubit = CounterCubit();
      addTearDown(cubit.close);

      const probeKey = GlobalObjectKey('issue_570_jaspr_reparent');
      final mutator = DeactivateMutator(onDeactivate: cubit.increment);

      tester.pumpComponent(
        Host(
          (generation) => BlocSignalProvider<CounterCubit>.value(
            value: cubit,
            child: generation == 0
                ? Component.element(
                    tag: 'div',
                    children: [
                      const SelectingChild(key: probeKey),
                      mutator,
                    ],
                  )
                : const Component.element(
                    tag: 'section',
                    children: [
                      Component.element(
                        tag: 'div',
                        children: [SelectingChild(key: probeKey)],
                      ),
                    ],
                  ),
          ),
        ),
      );
      await tester.pump();
      expect(builds, ['select:0']);

      HostState.current!.bump();
      await tester.pump();
      expect(builds, ['select:0', 'select:1']);

      cubit.increment();
      await tester.pump();
      expect(builds, ['select:0', 'select:1', 'select:2']);
    });

    testComponents(
        '(Issue #570: SelectorThrewSlotUnchanged) leaves disposed slot '
        'unreplaced when selector throws and replaces it on subsequent '
        'non-throwing rebuild', (tester) async {
      final cubit = CounterCubit();
      addTearDown(cubit.close);

      BuildContext? capturedContext;
      var shouldThrow = false;

      int selectWithThrow(CounterCubit bloc) {
        selectorCalls++;
        if (shouldThrow) {
          throw StateError('selector failed');
        }
        return bloc.stateValue;
      }

      tester.pumpComponent(
        Host(
          (generation) => BlocSignalProvider<CounterCubit>.value(
            value: cubit,
            child: Builder(
              builder: (context) {
                capturedContext = context;
                final selected =
                    context.select<CounterCubit, int>(selectWithThrow);
                builds.add('select:$selected');
                return const Component.empty();
              },
            ),
          ),
        ),
      );
      await tester.pump();
      expect(builds, ['select:0']);

      debugDisposeSelectSubscription<CounterCubit>(capturedContext!);
      shouldThrow = true;
      HostState.current!.bump();
      await tester.pump();
      // `Builder` threw before reaching `builds.add(...)`, so `builds` stays
      // `['select:0']` while `selectorCalls` incremented to 2, proving the
      // rebuild aborted on throw under `jaspr_test`.
      expect(builds, ['select:0']);
      expect(selectorCalls, 2);

      // Disposed slot must remain unreplaced/uncorrupted: emissions do not
      // re-invoke the throwing selector.
      final callsAfterThrow = selectorCalls;
      cubit.increment();
      await tester.pump();
      expect(selectorCalls, callsAfterThrow);
      expect(builds, ['select:0']);

      // Subsequent non-throwing rebuild replaces the disposed slot at index 0
      // (verifying index did not stay shifted) and resumes live updates.
      shouldThrow = false;
      HostState.current!.bump();
      await tester.pump();
      expect(builds, ['select:0', 'select:1']);

      cubit.increment();
      await tester.pump();
      expect(builds, ['select:0', 'select:1', 'select:2']);
    });

    testComponents(
        '(Issue #570: AbortedBuild) trims disposed slot cleanly when next '
        'rebuild drops the selection call', (tester) async {
      final cubit = CounterCubit();
      addTearDown(cubit.close);

      BuildContext? capturedContext;
      var includeSelect = true;

      tester.pumpComponent(
        Host(
          (generation) => BlocSignalProvider<CounterCubit>.value(
            value: cubit,
            child: Builder(
              builder: (context) {
                capturedContext = context;
                if (!includeSelect) {
                  builds.add('aborted');
                  return const Component.empty();
                }
                builds.add(
                  'select:${context.select<CounterCubit, int>(counterOf)}',
                );
                return const Component.empty();
              },
            ),
          ),
        ),
      );
      await tester.pump();
      expect(builds, ['select:0']);
      expect(selectorCalls, 1);

      debugDisposeSelectSubscription<CounterCubit>(capturedContext!);
      includeSelect = false;
      HostState.current!.bump();
      await tester.pump();
      expect(builds, ['select:0', 'aborted']);

      final callsAfterTrim = selectorCalls;
      cubit.increment();
      await tester.pump();
      expect(selectorCalls, callsAfterTrim);
      expect(builds, ['select:0', 'aborted']);

      // Re-enabling selection creates a fresh live slot.
      includeSelect = true;
      HostState.current!.bump();
      await tester.pump();
      expect(builds, ['select:0', 'aborted', 'select:1']);

      cubit.increment();
      await tester.pump();
      expect(builds, ['select:0', 'aborted', 'select:1', 'select:2']);
    });

    testComponents(
        '(Issue #570: context.value disposed slot reactivation) replaces '
        'disposed context.value _SelectSubscription slot at index 0 when '
        'element rebuilds under the same provider', (tester) async {
      final cubit = CounterCubit();
      addTearDown(cubit.close);

      BuildContext? capturedContext;

      tester.pumpComponent(
        Host(
          (generation) => BlocSignalProvider<CounterCubit>.value(
            value: cubit,
            child: Builder(
              builder: (context) {
                capturedContext = context;
                builds.add('value:${context.value<CounterCubit, int>()}');
                return const Component.empty();
              },
            ),
          ),
        ),
      );
      await tester.pump();
      expect(builds, ['value:0']);

      debugDisposeSelectSubscription<CounterCubit>(capturedContext!);
      cubit.increment();
      await tester.pump();
      expect(builds, ['value:0']);

      HostState.current!.bump();
      await tester.pump();
      expect(builds, ['value:0', 'value:1']);

      cubit.increment();
      await tester.pump();
      expect(builds, ['value:0', 'value:1', 'value:2']);
    });

    testComponents(
        '(Issue #570: multi-slot index > 0 disposed slot reactivation) '
        'replaces disposed slot at index 1 while preserving sibling slot 0 '
        'untouched', (tester) async {
      final cubit = CounterCubit();
      addTearDown(cubit.close);

      BuildContext? capturedContext;
      var slot0Calls = 0;
      var slot1Calls = 0;

      int selectSlot0(CounterCubit bloc) {
        slot0Calls++;
        return bloc.stateValue;
      }

      int selectSlot1(CounterCubit bloc) {
        slot1Calls++;
        return bloc.stateValue * 10;
      }

      tester.pumpComponent(
        Host(
          (generation) => BlocSignalProvider<CounterCubit>.value(
            value: cubit,
            child: Builder(
              builder: (context) {
                capturedContext = context;
                final first = context.select<CounterCubit, int>(selectSlot0);
                final second = context.select<CounterCubit, int>(selectSlot1);
                builds.add('$first:$second');
                return const Component.empty();
              },
            ),
          ),
        ),
      );
      await tester.pump();
      expect(builds, ['0:0']);
      expect(slot0Calls, 1);
      expect(slot1Calls, 1);

      // Dispose only slot index 1; slot index 0 must remain live.
      debugDisposeSelectSubscription<CounterCubit>(capturedContext!, index: 1);
      final slot1CallsAfterDispose = slot1Calls;

      // Incrementing triggers slot 0 (which is still live), rebuilding the
      // element and replacing disposed slot 1 with fresh state (10).
      cubit.increment();
      await tester.pump();
      expect(builds, ['0:0', '1:10']);
      expect(slot1Calls, slot1CallsAfterDispose + 1);

      // Verify slot 1 is now live again for subsequent updates.
      cubit.increment();
      await tester.pump();
      expect(builds, ['0:0', '1:10', '2:20']);
    });

    testComponents(
        '(Issue #570: PermanentUnmount) tears down cleanly with zero '
        'exceptions and zero selector calls when disposed slot element is '
        'permanently unmounted without reactivation', (tester) async {
      final cubit = CounterCubit();
      addTearDown(cubit.close);

      BuildContext? capturedContext;
      var includeChild = true;

      tester.pumpComponent(
        Host(
          (generation) => BlocSignalProvider<CounterCubit>.value(
            value: cubit,
            child: includeChild
                ? Builder(
                    builder: (context) {
                      capturedContext = context;
                      final value =
                          context.select<CounterCubit, int>(counterOf);
                      builds.add('select:$value');
                      return const Component.empty();
                    },
                  )
                : const Component.empty(),
          ),
        ),
      );
      await tester.pump();
      expect(builds, ['select:0']);
      expect(selectorCalls, 1);

      debugDisposeSelectSubscription<CounterCubit>(capturedContext!);
      includeChild = false;
      HostState.current!.bump();
      await tester.pump();
      expect(builds, ['select:0']);

      final callsAfterUnmount = selectorCalls;
      cubit.increment();
      await tester.pump();
      expect(selectorCalls, callsAfterUnmount);
      expect(builds, ['select:0']);
    });

    testComponents(
        '(Issue #570: SubscriptionLeaked prevention) disposes reactivated '
        'replacement subscription cleanly on permanent unmount',
        (tester) async {
      final cubit = CounterCubit();
      addTearDown(cubit.close);

      BuildContext? capturedContext;
      var includeChild = true;

      tester.pumpComponent(
        Host(
          (generation) => BlocSignalProvider<CounterCubit>.value(
            value: cubit,
            child: includeChild
                ? Builder(
                    builder: (context) {
                      capturedContext = context;
                      final value =
                          context.select<CounterCubit, int>(counterOf);
                      builds.add('select:$value');
                      return const Component.empty();
                    },
                  )
                : const Component.empty(),
          ),
        ),
      );
      await tester.pump();
      expect(builds, ['select:0']);

      // Dispose initial slot, then reactivate so a replacement subscription
      // (newSub) is installed and responds to emissions.
      debugDisposeSelectSubscription<CounterCubit>(capturedContext!);
      HostState.current!.bump();
      await tester.pump();

      cubit.increment();
      await tester.pump();
      expect(builds, ['select:0', 'select:0', 'select:1']);

      // Permanently unmount: replacement subscription must be disposed with
      // zero subsequent selector invocations on further bloc emissions.
      includeChild = false;
      HostState.current!.bump();
      await tester.pump();

      final callsAfterUnmount = selectorCalls;
      cubit.increment();
      await tester.pump();
      cubit.increment();
      await tester.pump();
      expect(selectorCalls, callsAfterUnmount);
      expect(builds, ['select:0', 'select:0', 'select:1']);
    });
  });

  group('(Issue #400: F25-3) slot type switching', () {
    testComponents(
        '(Issue #400: F25-3) same-provider R switch replaces subscription '
        'without TypeError and disposes displaced selector', (tester) async {
      final cubit = CounterCubit();
      addTearDown(cubit.close);

      var intCalls = 0;
      var stringCalls = 0;
      int intSelector(CounterCubit c) {
        intCalls++;
        return c.stateValue;
      }

      String stringSelector(CounterCubit c) {
        stringCalls++;
        return 'v:${c.stateValue}';
      }

      tester.pumpComponent(
        Host(
          (generation) => BlocSignalProvider<CounterCubit>.value(
            value: cubit,
            child: Builder(
              builder: (context) {
                if (generation == 0) {
                  builds.add(
                    'int:${context.select<CounterCubit, int>(intSelector)}',
                  );
                } else {
                  final strVal =
                      context.select<CounterCubit, String>(stringSelector);
                  builds.add('str:$strVal');
                }
                return const Component.empty();
              },
            ),
          ),
        ),
      );
      await tester.pump();
      expect(builds, ['int:0']);
      expect(intCalls, 1);
      expect(stringCalls, 0);

      HostState.current!.bump();
      await tester.pump();
      expect(builds, ['int:0', 'str:v:0']);
      expect(stringCalls, 1);

      final intCallsBefore = intCalls;
      cubit.increment();
      await tester.pump();

      expect(builds, ['int:0', 'str:v:0', 'str:v:1']);
      expect(intCalls, intCallsBefore);
      expect(stringCalls, 2);
    });

    testComponents(
        '(Issue #400) same-provider subtype-to-supertype R switch replaces '
        'subscription without TypeError and disposes displaced selector',
        (tester) async {
      final cubit = CounterCubit();
      addTearDown(cubit.close);

      var intCalls = 0;
      var nullableIntCalls = 0;
      int intSelector(CounterCubit c) {
        intCalls++;
        return c.stateValue;
      }

      int? nullableIntSelector(CounterCubit c) {
        nullableIntCalls++;
        return c.stateValue;
      }

      tester.pumpComponent(
        Host(
          (generation) => BlocSignalProvider<CounterCubit>.value(
            value: cubit,
            child: Builder(
              builder: (context) {
                if (generation == 0) {
                  builds.add(
                    'int:${context.select<CounterCubit, int>(intSelector)}',
                  );
                } else {
                  final val =
                      context.select<CounterCubit, int?>(nullableIntSelector);
                  builds.add('int?:$val');
                }
                return const Component.empty();
              },
            ),
          ),
        ),
      );
      await tester.pump();
      expect(builds, ['int:0']);
      expect(intCalls, 1);
      expect(nullableIntCalls, 0);

      HostState.current!.bump();
      await tester.pump();
      expect(builds, ['int:0', 'int?:0']);
      expect(nullableIntCalls, 1);

      final intCallsBefore = intCalls;
      cubit.increment();
      await tester.pump();

      expect(builds, ['int:0', 'int?:0', 'int?:1']);
      expect(intCalls, intCallsBefore);
      expect(nullableIntCalls, 2);
    });

    testComponents(
        '(Issue #400: F25-3) cross-provider T switch replaces subscription '
        'and stops listening to displaced provider', (tester) async {
      final counterCubit = CounterCubit();
      final themeCubit = _ThemeCubit();
      addTearDown(counterCubit.close);
      addTearDown(themeCubit.close);

      var counterCalls = 0;
      var themeCalls = 0;
      int counterSelector(CounterCubit c) {
        counterCalls++;
        return c.stateValue;
      }

      String themeSelector(_ThemeCubit t) {
        themeCalls++;
        return t.stateValue;
      }

      tester.pumpComponent(
        Host(
          (generation) => BlocSignalProvider<CounterCubit>.value(
            value: counterCubit,
            child: BlocSignalProvider<_ThemeCubit>.value(
              value: themeCubit,
              child: Builder(
                builder: (context) {
                  if (generation == 0) {
                    final countVal =
                        context.select<CounterCubit, int>(counterSelector);
                    builds.add('select:$countVal');
                  } else {
                    final themeVal =
                        context.select<_ThemeCubit, String>(themeSelector);
                    builds.add('select:$themeVal');
                  }
                  return const Component.empty();
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(builds, ['select:0']);
      expect(counterCalls, 1);
      expect(themeCalls, 0);

      HostState.current!.bump();
      await tester.pump();
      expect(builds, ['select:0', 'select:light']);
      expect(themeCalls, 1);

      final counterCallsBefore = counterCalls;
      counterCubit.increment();
      await tester.pump();
      expect(counterCalls, counterCallsBefore);
      expect(builds, ['select:0', 'select:light']);

      themeCubit.toggle();
      await tester.pump();
      expect(builds, ['select:0', 'select:light', 'select:dark']);
    });
  });

  group(
      '(Issue #400) multi-provider partial unmount and conditional '
      'contraction/re-expansion', () {
    testComponents(
        '(Issue #400) 2 -> 1 -> 2 multi-provider partial unmount and '
        're-entry preserves surviving provider and resumes both',
        (tester) async {
      final counterA = CounterCubit();
      addTearDown(counterA.close);
      late _ThemeCubit themeB1;
      late _ThemeCubit themeB2;
      final childKey = GlobalKey();

      String themeOf(_ThemeCubit t) => t.stateValue;

      Component buildChild(bool selectTheme) {
        return Builder(
          key: childKey,
          builder: (context) {
            final count = context.select<CounterCubit, int>(counterOf);
            if (selectTheme) {
              final theme = context.select<_ThemeCubit, String>(themeOf);
              builds.add('both:$count:$theme');
            } else {
              builds.add('only:$count');
            }
            return const Component.empty();
          },
        );
      }

      tester.pumpComponent(
        Host(
          (generation) {
            if (generation == 0) {
              return BlocSignalProvider<CounterCubit>.value(
                value: counterA,
                child: BlocSignalProvider<_ThemeCubit>(
                  create: (_) => themeB1 = _ThemeCubit(),
                  child: buildChild(true),
                ),
              );
            }
            if (generation == 1) {
              return BlocSignalProvider<CounterCubit>.value(
                value: counterA,
                child: Component.element(
                  tag: 'div',
                  key: const ValueKey('no-provider-b'),
                  children: [buildChild(false)],
                ),
              );
            }
            return BlocSignalProvider<CounterCubit>.value(
              value: counterA,
              child: BlocSignalProvider<_ThemeCubit>(
                create: (_) => themeB2 = _ThemeCubit(),
                child: buildChild(true),
              ),
            );
          },
        ),
      );
      await tester.pump();
      expect(builds, ['both:0:light']);

      // Generation 1: ProviderB unmounts while ProviderA stays mounted.
      HostState.current!.bump();
      await tester.pump();
      expect(themeB1.isClosed, isTrue);
      expect(builds, ['both:0:light', 'only:0']);

      counterA.increment();
      await tester.pump();
      expect(builds, ['both:0:light', 'only:0', 'only:1']);

      // Generation 2: ProviderB remounts above the GlobalKey child.
      HostState.current!.bump();
      await tester.pump();
      expect(builds, ['both:0:light', 'only:0', 'only:1', 'both:1:light']);

      counterA.increment();
      await tester.pump();
      expect(
        builds,
        ['both:0:light', 'only:0', 'only:1', 'both:1:light', 'both:2:light'],
      );

      themeB2.toggle();
      await tester.pump();
      expect(
        builds,
        [
          'both:0:light',
          'only:0',
          'only:1',
          'both:1:light',
          'both:2:light',
          'both:2:dark',
        ],
      );
    });

    testComponents(
        '(Issue #400) 1 -> 0 -> 1 conditional contraction and re-expansion '
        'trims when inactive and resumes on re-entry', (tester) async {
      final cubit = CounterCubit();
      addTearDown(cubit.close);

      tester.pumpComponent(
        Host(
          (generation) => BlocSignalProvider<CounterCubit>.value(
            value: cubit,
            child: MaybeSelectingChild(selecting: generation.isEven),
          ),
        ),
      );
      await tester.pump();
      expect(builds, ['select:0']);

      cubit.increment();
      await tester.pump();
      expect(builds, ['select:0', 'select:1']);

      // Generation 1: stop selecting -> trim subscription.
      HostState.current!.bump();
      await tester.pump();
      expect(builds, ['select:0', 'select:1', 'plain']);

      final callsWhenStopped = selectorCalls;
      final buildsWhenStopped = builds.length;
      cubit.increment();
      await tester.pump();
      expect(selectorCalls, callsWhenStopped);
      expect(builds.length, buildsWhenStopped);

      // Generation 2: re-expand to 1 slot -> resumes rebuilding.
      HostState.current!.bump();
      await tester.pump();
      expect(builds, ['select:0', 'select:1', 'plain', 'select:2']);

      cubit.increment();
      await tester.pump();
      expect(
        builds,
        ['select:0', 'select:1', 'plain', 'select:2', 'select:3'],
      );
    });

    testComponents(
        '(Issue #400) 1 -> 2 conditional expansion subscribes to both slots '
        'independently', (tester) async {
      final counterCubit = CounterCubit();
      final themeCubit = _ThemeCubit();
      addTearDown(counterCubit.close);
      addTearDown(themeCubit.close);

      String themeOf(_ThemeCubit t) => t.stateValue;

      tester.pumpComponent(
        Host(
          (generation) => BlocSignalProvider<CounterCubit>.value(
            value: counterCubit,
            child: BlocSignalProvider<_ThemeCubit>.value(
              value: themeCubit,
              child: Builder(
                builder: (context) {
                  final count = context.select<CounterCubit, int>(counterOf);
                  if (generation == 0) {
                    builds.add('one:$count');
                  } else {
                    final theme = context.select<_ThemeCubit, String>(themeOf);
                    builds.add('two:$count:$theme');
                  }
                  return const Component.empty();
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(builds, ['one:0']);

      HostState.current!.bump();
      await tester.pump();
      expect(builds, ['one:0', 'two:0:light']);

      counterCubit.increment();
      await tester.pump();
      expect(builds, ['one:0', 'two:0:light', 'two:1:light']);

      themeCubit.toggle();
      await tester.pump();
      expect(builds, ['one:0', 'two:0:light', 'two:1:light', 'two:1:dark']);
    });
  });
}
