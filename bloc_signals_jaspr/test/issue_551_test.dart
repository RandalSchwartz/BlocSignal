import 'package:bloc_signals_jaspr/bloc_signals_jaspr.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/jaspr_test.dart';
import 'package:signals_core/signals_core.dart';

import 'helpers/counter_cubit.dart';

@immutable
class _Box {
  const _Box(this.value);

  final int value;

  @override
  bool operator ==(Object other) => other is _Box && other.value == value;

  @override
  int get hashCode => value.hashCode;
}

class _IdenticalBoxCubit extends CubitSignal<_Box> {
  _IdenticalBoxCubit(_Box initial) : super(initialState: initial);

  @override
  bool equals(_Box previous, _Box next) => identical(previous, next);

  void emitBox(_Box next) => emit(next);
}

class _PairCubit extends CubitSignal<({String first, int second})> {
  _PairCubit({required String first, required int second})
      : super(initialState: (first: first, second: second));

  void emitFirst(String first) =>
      emit((first: first, second: stateValue.second));

  void emitSecond(int second) =>
      emit((first: stateValue.first, second: second));
}

class _EffectSpyObserver extends SignalsObserver {
  int computedCreatedCount = 0;
  int effectCreatedCount = 0;

  @override
  void onComputedCreated<T>(Computed<T> instance) {
    computedCreatedCount++;
  }

  @override
  void onComputedUpdated<T>(Computed<T> instance, T value) {}

  @override
  void onEffectCreated(Effect instance) {
    effectCreatedCount++;
  }

  @override
  void onSignalCreated<T>(Signal<T> instance, T value) {}

  @override
  void onSignalUpdated<T>(Signal<T> instance, T value) {}
}

class _MultiSelectComponent extends StatelessComponent {
  const _MultiSelectComponent({required this.onBuild});

  final void Function(int count, String theme) onBuild;

  @override
  Component build(BuildContext context) {
    final count = context.select<CounterCubit, int>((c) => c.stateValue);
    final theme = context.select<ThemeCubit, String>((t) => t.stateValue);
    onBuild(count, theme);
    return div([Component.text('$count:$theme')]);
  }
}

class _RebuildHost extends StatefulComponent {
  const _RebuildHost({required this.onCreated, required this.childBuilder});

  final void Function(VoidCallback triggerRebuild) onCreated;
  final Component Function() childBuilder;

  @override
  State<_RebuildHost> createState() => _RebuildHostState();
}

class _RebuildHostState extends State<_RebuildHost> {
  int _tick = 0;

  @override
  void initState() {
    super.initState();
    component.onCreated(() => setState(() => _tick++));
  }

  @override
  Component build(BuildContext context) {
    return div(id: 'tick-$_tick', [component.childBuilder()]);
  }
}

class _ValueBoxProbe extends StatelessComponent {
  const _ValueBoxProbe({required this.observed});

  final List<_Box> observed;

  @override
  Component build(BuildContext context) {
    final box = context.value<_IdenticalBoxCubit, _Box>();
    observed.add(box);
    return div([Component.text('${box.value}')]);
  }
}

class _ConditionalHost extends StatefulComponent {
  const _ConditionalHost({
    required this.onCreated,
    required this.childBuilder,
  });

  final void Function(void Function(bool show) setVisible) onCreated;
  final Component Function() childBuilder;

  @override
  State<_ConditionalHost> createState() => _ConditionalHostState();
}

class _ConditionalHostState extends State<_ConditionalHost> {
  bool _show = true;

  @override
  void initState() {
    super.initState();
    component.onCreated((show) => setState(() => _show = show));
  }

  @override
  Component build(BuildContext context) {
    return _show ? component.childBuilder() : const Component.empty();
  }
}

void main() {
  group('Issue #551: Jaspr scoped context.select and context.value', () {
    testComponents(
      '(Issue #551: multi-provider select) retains subscriptions for both '
      'BlocA and BlocB after frame 1 and subsequent rebuilds',
      (tester) async {
        final counterCubit = CounterCubit(initial: 1);
        final themeCubit = ThemeCubit();
        addTearDown(() async {
          await counterCubit.close();
          await themeCubit.close();
        });

        final snapshots = <(int, String)>[];

        tester.pumpComponent(
          BlocSignalProvider<CounterCubit>.value(
            value: counterCubit,
            child: BlocSignalProvider<ThemeCubit>.value(
              value: themeCubit,
              child: _MultiSelectComponent(
                onBuild: (count, theme) => snapshots.add((count, theme)),
              ),
            ),
          ),
        );

        expect(snapshots, <(int, String)>[(1, 'light')]);
        expect(find.text('1:light'), findsOneComponent);

        counterCubit.increment();
        await tester.pump();
        expect(snapshots.last, (2, 'light'));
        expect(find.text('2:light'), findsOneComponent);

        themeCubit.toggle();
        await tester.pump();
        expect(snapshots.last, (2, 'dark'));
        expect(find.text('2:dark'), findsOneComponent);

        counterCubit.increment();
        await tester.pump();
        expect(snapshots.last, (3, 'dark'));
        expect(find.text('3:dark'), findsOneComponent);
      },
    );

    testComponents(
      '(Issue #551: context.value) respects custom bloc.equals (identical) '
      'and avoids Computed/Effect churn across rebuilds',
      (tester) async {
        final cubit = _IdenticalBoxCubit(const _Box(1));
        final previousObserver = SignalsObserver.instance;
        final spy = _EffectSpyObserver();
        SignalsObserver.instance = spy;
        addTearDown(() async {
          SignalsObserver.instance = previousObserver;
          await cubit.close();
        });

        final observed = <_Box>[];
        late VoidCallback triggerRebuild;

        tester.pumpComponent(
          BlocSignalProvider<_IdenticalBoxCubit>.value(
            value: cubit,
            child: _RebuildHost(
              onCreated: (cb) => triggerRebuild = cb,
              childBuilder: () => _ValueBoxProbe(observed: observed),
            ),
          ),
        );

        expect(observed.length, 1);
        expect(spy.computedCreatedCount, 1);
        expect(spy.effectCreatedCount, 1);

        // Rebuild host without changing bloc or state: must not recreate
        // Computed or Effect.
        triggerRebuild();
        await tester.pump();
        expect(observed.length, 2);
        expect(spy.computedCreatedCount, 1);
        expect(spy.effectCreatedCount, 1);

        // Emit a new _Box(1) instance: value-equal via ==, but not identical.
        // context.value must respect cubit.equals (identical) and rebuild.
        // ignore: prefer_const_constructors
        final secondBox = _Box(1);
        cubit.emitBox(secondBox);
        await tester.pump();
        expect(observed.length, 3);
        expect(identical(observed.last, secondBox), isTrue);
      },
    );

    testComponents(
      '(Issue #551: unmount isolation) unmounting one provider subtree '
      'disposes only the affected provider subscriptions',
      (tester) async {
        final counterCubit = CounterCubit(initial: 10);
        final themeCubit = ThemeCubit();
        addTearDown(() async {
          await counterCubit.close();
          await themeCubit.close();
        });

        var counterSelectorCalls = 0;
        var themeSelectorCalls = 0;
        late void Function(bool show) setThemeVisible;

        tester.pumpComponent(
          BlocSignalProvider<CounterCubit>.value(
            value: counterCubit,
            child: Builder(
              builder: (outerContext) {
                final count = outerContext.select<CounterCubit, int>((c) {
                  counterSelectorCalls++;
                  return c.stateValue;
                });
                return div([
                  Component.text('outer:$count'),
                  _ConditionalHost(
                    onCreated: (setter) => setThemeVisible = setter,
                    childBuilder: () => BlocSignalProvider<ThemeCubit>.value(
                      value: themeCubit,
                      child: Builder(
                        builder: (innerContext) {
                          final theme = innerContext.select<ThemeCubit, String>(
                            (t) {
                              themeSelectorCalls++;
                              return t.stateValue;
                            },
                          );
                          return div([Component.text('inner:$theme')]);
                        },
                      ),
                    ),
                  ),
                ]);
              },
            ),
          ),
        );

        expect(counterSelectorCalls, 1);
        expect(themeSelectorCalls, 1);
        expect(find.text('outer:10'), findsOneComponent);
        expect(find.text('inner:light'), findsOneComponent);

        // Unmount the inner ThemeCubit provider subtree.
        setThemeVisible(false);
        await tester.pump();
        await Future<void>.microtask(() {});

        final themeCallsAtUnmount = themeSelectorCalls;
        themeCubit.toggle();
        await tester.pump();
        expect(themeSelectorCalls, themeCallsAtUnmount);

        // Outer CounterCubit subscription must remain active.
        counterCubit.increment();
        await tester.pump();
        expect(find.text('outer:11'), findsOneComponent);
        expect(counterSelectorCalls, greaterThan(1));
      },
    );

    testComponents(
      '(Issue #551: multi-provider swap) retains sibling subscription and '
      'disconnects discarded provider on single-provider swap',
      (tester) async {
        final counter1 = CounterCubit(initial: 1);
        final counter2 = CounterCubit(initial: 100);
        final themeCubit = ThemeCubit();
        addTearDown(() async {
          await counter1.close();
          await counter2.close();
          await themeCubit.close();
        });

        final snapshots = <(int, String)>[];
        late void Function(CounterCubit next) swapCounter;

        tester.pumpComponent(
          BlocSignalProvider<ThemeCubit>.value(
            value: themeCubit,
            child: _SwapCounterHost(
              initialCounter: counter1,
              onCreated: (setter) => swapCounter = setter,
              child: _MultiSelectComponent(
                onBuild: (count, theme) => snapshots.add((count, theme)),
              ),
            ),
          ),
        );

        expect(snapshots, <(int, String)>[(1, 'light')]);
        expect(find.text('1:light'), findsOneComponent);

        swapCounter(counter2);
        await tester.pump();
        expect(snapshots.last, (100, 'light'));
        expect(find.text('100:light'), findsOneComponent);

        // Discarded counter1 must be disconnected.
        final buildCountAfterSwap = snapshots.length;
        counter1.increment();
        await tester.pump();
        expect(snapshots.length, buildCountAfterSwap);

        // New counter2 and sibling themeCubit must both remain live.
        counter2.increment();
        await tester.pump();
        expect(snapshots.last, (101, 'light'));
        expect(find.text('101:light'), findsOneComponent);

        themeCubit.toggle();
        await tester.pump();
        expect(snapshots.last, (101, 'dark'));
        expect(find.text('101:dark'), findsOneComponent);
      },
    );

    testComponents(
      '(Issue #551: selective didRebuildDependent) prunes dropped provider '
      'subscription while keeping sibling subscription live',
      (tester) async {
        final counterCubit = CounterCubit(initial: 1);
        final themeCubit = ThemeCubit();
        addTearDown(() async {
          await counterCubit.close();
          await themeCubit.close();
        });

        var counterSelectorCalls = 0;
        var themeSelectorCalls = 0;
        var buildCount = 0;
        late void Function(bool includeTheme) setIncludeTheme;

        tester.pumpComponent(
          BlocSignalProvider<CounterCubit>.value(
            value: counterCubit,
            child: BlocSignalProvider<ThemeCubit>.value(
              value: themeCubit,
              child: _ToggleThemeSelectHost(
                onCreated: (setter) => setIncludeTheme = setter,
                builder: (context, includeTheme) {
                  buildCount++;
                  final count = context.select<CounterCubit, int>((c) {
                    counterSelectorCalls++;
                    return c.stateValue;
                  });
                  final theme = includeTheme
                      ? context.select<ThemeCubit, String>((t) {
                          themeSelectorCalls++;
                          return t.stateValue;
                        })
                      : 'none';
                  return div([Component.text('$count:$theme')]);
                },
              ),
            ),
          ),
        );

        expect(find.text('1:light'), findsOneComponent);
        expect(counterSelectorCalls, 1);
        expect(themeSelectorCalls, 1);

        // Drop ThemeCubit selection on the same Element.
        setIncludeTheme(false);
        await tester.pump();
        expect(find.text('1:none'), findsOneComponent);

        final themeCallsAfterDrop = themeSelectorCalls;
        final buildsAfterDrop = buildCount;
        themeCubit.toggle();
        await tester.pump();
        expect(themeSelectorCalls, themeCallsAfterDrop);
        expect(buildCount, buildsAfterDrop);

        // Sibling CounterCubit subscription must remain active.
        counterCubit.increment();
        await tester.pump();
        expect(find.text('2:none'), findsOneComponent);
        expect(counterSelectorCalls, greaterThan(1));
      },
    );

    testComponents(
      '(Issue #551: GlobalKey shadowing) disposes outer subscription when '
      'reparented under nested provider of exact type T, without shadowing '
      'covariant supertype providers',
      (tester) async {
        final outerCounter = CounterCubit(initial: 1);
        final innerCounter = CounterCubit(initial: 100);
        final outerSuper = CounterCubit(initial: 5);
        final innerSub = CounterCubit(initial: 50);
        addTearDown(() async {
          await outerCounter.close();
          await innerCounter.close();
          await outerSuper.close();
          await innerSub.close();
        });

        const exactProbeKey = GlobalObjectKey('issue_551_exact_shadow_probe');
        const superProbeKey = GlobalObjectKey('issue_551_super_probe');

        final exactCallsByBloc = <CounterCubit, int>{};
        var superCalls = 0;

        late void Function(bool useInner) setExactInner;
        late void Function(bool useInner) setSuperInner;

        tester.pumpComponent(
          div([
            BlocSignalProvider<CounterCubit>.value(
              value: outerCounter,
              child: _ReparentHost(
                onCreated: (setter) => setExactInner = setter,
                outerBuilder: (child) => child,
                innerWrapper: (child) => BlocSignalProvider<CounterCubit>.value(
                  value: innerCounter,
                  child: child,
                ),
                child: Builder(
                  key: exactProbeKey,
                  builder: (context) {
                    final value = context.select<CounterCubit, int>((c) {
                      exactCallsByBloc[c] = (exactCallsByBloc[c] ?? 0) + 1;
                      return c.stateValue;
                    });
                    return div([Component.text('exact:$value')]);
                  },
                ),
              ),
            ),
            BlocSignalProvider<CubitSignal<int>>.value(
              value: outerSuper,
              child: _ReparentHost(
                onCreated: (setter) => setSuperInner = setter,
                outerBuilder: (child) => child,
                innerWrapper: (child) => BlocSignalProvider<CounterCubit>.value(
                  value: innerSub,
                  child: child,
                ),
                child: Builder(
                  key: superProbeKey,
                  builder: (context) {
                    final value = context.select<CubitSignal<int>, int>((c) {
                      superCalls++;
                      return c.stateValue;
                    });
                    return div([Component.text('super:$value')]);
                  },
                ),
              ),
            ),
          ]),
        );

        expect(find.text('exact:1'), findsOneComponent);
        expect(find.text('super:5'), findsOneComponent);
        expect(exactCallsByBloc[outerCounter], 1);
        expect(superCalls, 1);

        // Reparent both GlobalKey probes into their nested providers.
        setExactInner(true);
        setSuperInner(true);
        await tester.pump();
        await Future<void>.microtask(() {});

        expect(find.text('exact:100'), findsOneComponent);
        expect(find.text('super:5'), findsOneComponent);

        // Outer exact-type CounterCubit subscription must be disposed.
        final outerExactCallsAfterReparent = exactCallsByBloc[outerCounter]!;
        outerCounter.increment();
        await tester.pump();
        expect(exactCallsByBloc[outerCounter], outerExactCallsAfterReparent);
        expect(find.text('exact:100'), findsOneComponent);

        // Inner exact-type CounterCubit subscription must remain active.
        innerCounter.increment();
        await tester.pump();
        expect(find.text('exact:101'), findsOneComponent);

        // Outer covariant supertype CubitSignal<int> must NOT be shadowed by
        // nested BlocSignalProvider<CounterCubit>.
        final superCallsBeforeEmit = superCalls;
        outerSuper.increment();
        await tester.pump();
        expect(superCalls, greaterThan(superCallsBeforeEmit));
        expect(find.text('super:6'), findsOneComponent);
      },
    );

    testComponents(
      '(Issue #551: multi-provider context.value swap) retains sibling '
      'context.value subscription and disconnects discarded provider on swap',
      (tester) async {
        final counter1 = CounterCubit(initial: 1);
        final counter2 = CounterCubit(initial: 10);
        final theme = ThemeCubit();
        addTearDown(() async {
          await counter1.close();
          await counter2.close();
          await theme.close();
        });

        late void Function(CounterCubit next) swapCounter;
        var buildCount = 0;

        tester.pumpComponent(
          BlocSignalProvider<ThemeCubit>.value(
            value: theme,
            child: _SwapCounterHost(
              initialCounter: counter1,
              onCreated: (setter) => swapCounter = setter,
              child: _MultiValueComponent(
                onBuild: () => buildCount++,
              ),
            ),
          ),
        );

        expect(find.text('1:light'), findsOneComponent);

        swapCounter(counter2);
        await tester.pump();
        expect(find.text('10:light'), findsOneComponent);

        // Discarded counter1 must be disconnected.
        final buildsAfterSwap = buildCount;
        counter1.increment();
        await tester.pump();
        expect(buildCount, buildsAfterSwap);
        expect(find.text('10:light'), findsOneComponent);

        // New counter2 and sibling theme must both remain live.
        counter2.increment();
        await tester.pump();
        expect(find.text('11:light'), findsOneComponent);

        theme.toggle();
        await tester.pump();
        expect(find.text('11:dark'), findsOneComponent);
      },
    );

    testComponents(
      '(Issue #551: 2->1 same-provider select pruning) disposes trailing '
      'dropped selector on same provider while keeping first selector active',
      (tester) async {
        final pair = _PairCubit(first: 'Alice', second: 1);
        addTearDown(pair.close);

        var firstSelectorCalls = 0;
        var secondSelectorCalls = 0;
        var buildCount = 0;
        late void Function(bool includeSecond) setIncludeSecond;

        tester.pumpComponent(
          BlocSignalProvider<_PairCubit>.value(
            value: pair,
            child: _ToggleThemeSelectHost(
              onCreated: (setter) => setIncludeSecond = setter,
              builder: (context, includeSecond) {
                buildCount++;
                final first = context.select<_PairCubit, String>((pair) {
                  firstSelectorCalls++;
                  return pair.stateValue.first;
                });
                final second = includeSecond
                    ? '${context.select<_PairCubit, int>((pair) {
                        secondSelectorCalls++;
                        return pair.stateValue.second;
                      })}'
                    : 'none';
                return div([Component.text('$first:$second')]);
              },
            ),
          ),
        );

        expect(find.text('Alice:1'), findsOneComponent);
        expect(firstSelectorCalls, 1);
        expect(secondSelectorCalls, 1);

        // Drop the trailing selection on the same provider beneath un-rebuilt
        // ancestor providers (2 -> 1).
        setIncludeSecond(false);
        await tester.pump();
        expect(find.text('Alice:none'), findsOneComponent);

        final secondCallsAfterDrop = secondSelectorCalls;
        final buildsAfterDrop = buildCount;
        pair.emitSecond(2);
        await tester.pump();
        expect(secondSelectorCalls, secondCallsAfterDrop);
        expect(buildCount, buildsAfterDrop);
        expect(find.text('Alice:none'), findsOneComponent);

        // The kept selector on the same provider must remain active.
        pair.emitFirst('Bob');
        await tester.pump();
        expect(find.text('Bob:none'), findsOneComponent);
        expect(firstSelectorCalls, greaterThan(2));
        expect(secondSelectorCalls, secondCallsAfterDrop);
      },
    );
  });
}

class _SwapCounterHost extends StatefulComponent {
  const _SwapCounterHost({
    required this.initialCounter,
    required this.onCreated,
    required this.child,
  });

  final CounterCubit initialCounter;
  final void Function(void Function(CounterCubit next) swap) onCreated;
  final Component child;

  @override
  State<_SwapCounterHost> createState() => _SwapCounterHostState();
}

class _SwapCounterHostState extends State<_SwapCounterHost> {
  late CounterCubit _counter = component.initialCounter;

  @override
  void initState() {
    super.initState();
    component.onCreated((next) => setState(() => _counter = next));
  }

  @override
  Component build(BuildContext context) {
    return BlocSignalProvider<CounterCubit>.value(
      value: _counter,
      child: component.child,
    );
  }
}

class _ToggleThemeSelectHost extends StatefulComponent {
  const _ToggleThemeSelectHost({
    required this.onCreated,
    required this.builder,
  });

  final void Function(void Function(bool includeTheme) setIncludeTheme)
      onCreated;
  final Component Function(BuildContext context, bool includeTheme) builder;

  @override
  State<_ToggleThemeSelectHost> createState() => _ToggleThemeSelectHostState();
}

class _ToggleThemeSelectHostState extends State<_ToggleThemeSelectHost> {
  bool _includeTheme = true;

  @override
  void initState() {
    super.initState();
    component.onCreated(
      (includeTheme) => setState(() => _includeTheme = includeTheme),
    );
  }

  @override
  Component build(BuildContext context) {
    return Builder(
      builder: (ctx) => component.builder(ctx, _includeTheme),
    );
  }
}

class _MultiValueComponent extends StatelessComponent {
  const _MultiValueComponent({this.onBuild});

  final VoidCallback? onBuild;

  @override
  Component build(BuildContext context) {
    onBuild?.call();
    final count = context.value<CounterCubit, int>();
    final theme = context.value<ThemeCubit, String>();
    return div([Component.text('$count:$theme')]);
  }
}

class _ReparentHost extends StatefulComponent {
  const _ReparentHost({
    required this.onCreated,
    required this.outerBuilder,
    required this.innerWrapper,
    required this.child,
  });

  final void Function(void Function(bool useInner) setUseInner) onCreated;
  final Component Function(Component child) outerBuilder;
  final Component Function(Component child) innerWrapper;
  final Component child;

  @override
  State<_ReparentHost> createState() => _ReparentHostState();
}

class _ReparentHostState extends State<_ReparentHost> {
  bool _useInner = false;

  @override
  void initState() {
    super.initState();
    component.onCreated((useInner) => setState(() => _useInner = useInner));
  }

  @override
  Component build(BuildContext context) {
    return _useInner
        ? component.innerWrapper(component.child)
        : component.outerBuilder(component.child);
  }
}
