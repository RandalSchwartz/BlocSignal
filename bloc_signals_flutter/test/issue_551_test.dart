import 'package:bloc_signals_flutter/bloc_signals_flutter.dart';
// Preserves sdk: ^3.5.0 compatibility on Flutter <3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:signals_flutter/signals_flutter.dart';

class _UserCubit extends CubitSignal<String> {
  _UserCubit(String initial) : super(initialState: initial);

  void rename(String name) => emit(name);
}

class _ThemeCubit extends CubitSignal<String> {
  _ThemeCubit(String initial) : super(initialState: initial);

  void toggle() => emit(stateValue == 'light' ? 'dark' : 'light');
}

class _PairCubit extends CubitSignal<({String first, int second})> {
  _PairCubit({required String first, required int second})
      : super(initialState: (first: first, second: second));

  void emitFirst(String first) =>
      emit((first: first, second: stateValue.second));

  void emitSecond(int second) =>
      emit((first: stateValue.first, second: second));
}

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

class _MultiProviderConsumer extends StatelessWidget {
  const _MultiProviderConsumer({this.onBuild});

  final VoidCallback? onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild?.call();
    final user = context.select<_UserCubit, String>((u) => u.stateValue);
    final theme = context.select<_ThemeCubit, String>((t) => t.stateValue);
    return Text('$user:$theme', textDirection: TextDirection.ltr);
  }
}

class _SwapUserHost extends StatefulWidget {
  const _SwapUserHost({
    required this.initialUser,
    required this.onCreated,
    required this.child,
  });

  final _UserCubit initialUser;
  final void Function(void Function(_UserCubit next) swap) onCreated;
  final Widget child;

  @override
  State<_SwapUserHost> createState() => _SwapUserHostState();
}

class _SwapUserHostState extends State<_SwapUserHost> {
  late _UserCubit _user = widget.initialUser;

  @override
  void initState() {
    super.initState();
    widget.onCreated((next) => setState(() => _user = next));
  }

  @override
  Widget build(BuildContext context) {
    return BlocSignalProvider<_UserCubit>.value(
      value: _user,
      child: widget.child,
    );
  }
}

class _RebuildHost extends StatefulWidget {
  const _RebuildHost({required this.onCreated, required this.childBuilder});

  final void Function(VoidCallback triggerRebuild) onCreated;
  final Widget Function() childBuilder;

  @override
  State<_RebuildHost> createState() => _RebuildHostState();
}

class _RebuildHostState extends State<_RebuildHost> {
  @override
  void initState() {
    super.initState();
    widget.onCreated(() => setState(() {}));
  }

  @override
  Widget build(BuildContext context) {
    return widget.childBuilder();
  }
}

class _ValueBoxWidget extends StatelessWidget {
  const _ValueBoxWidget({required this.observed});

  final List<_Box> observed;

  @override
  Widget build(BuildContext context) {
    final box = context.value<_IdenticalBoxCubit, _Box>();
    observed.add(box);
    return Text('${box.value}', textDirection: TextDirection.ltr);
  }
}

void main() {
  group('Issue #551: Flutter scoped context.select and context.value', () {
    testWidgets(
      '(Issue #551: multi-provider select) retains subscriptions for both '
      'UserBloc and ThemeBloc after UserBloc is swapped',
      (tester) async {
        final user1 = _UserCubit('Alice');
        final user2 = _UserCubit('Bob');
        final theme = _ThemeCubit('light');
        addTearDown(() async {
          await user1.close();
          await user2.close();
          await theme.close();
        });

        late void Function(_UserCubit next) swapUser;
        var buildCount = 0;

        await tester.pumpWidget(
          BlocSignalProvider<_ThemeCubit>.value(
            value: theme,
            child: _SwapUserHost(
              initialUser: user1,
              onCreated: (setter) => swapUser = setter,
              child: _MultiProviderConsumer(
                onBuild: () => buildCount++,
              ),
            ),
          ),
        );

        expect(find.text('Alice:light'), findsOneWidget);

        // Swap UserCubit (_generation becomes 1) while ThemeCubit stays at 0.
        swapUser(user2);
        await tester.pump();
        expect(find.text('Bob:light'), findsOneWidget);

        // Discarded user1 must be disconnected after swap.
        final buildsAfterSwap = buildCount;
        user1.rename('Stale');
        await tester.pump();
        expect(buildCount, buildsAfterSwap);
        expect(find.text('Bob:light'), findsOneWidget);

        // Both subscriptions must remain live after post-frame _trimDependents.
        user2.rename('Charlie');
        await tester.pump();
        expect(find.text('Charlie:light'), findsOneWidget);

        theme.toggle();
        await tester.pump();
        expect(find.text('Charlie:dark'), findsOneWidget);
      },
    );

    testWidgets(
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

        await tester.pumpWidget(
          BlocSignalProvider<_IdenticalBoxCubit>.value(
            value: cubit,
            child: _RebuildHost(
              onCreated: (cb) => triggerRebuild = cb,
              childBuilder: () => _ValueBoxWidget(observed: observed),
            ),
          ),
        );

        expect(observed.length, 1);
        expect(spy.computedCreatedCount, 1);
        expect(spy.effectCreatedCount, 1);

        // Rebuild without changing bloc or state: must not recreate
        // Computed or Effect.
        triggerRebuild();
        await tester.pump();
        expect(observed.length, 2);
        expect(spy.computedCreatedCount, 1);
        expect(spy.effectCreatedCount, 1);

        // Emit a new _Box(1) instance: value-equal via ==, but not identical.
        // ignore: prefer_const_constructors
        final secondBox = _Box(1);
        cubit.emitBox(secondBox);
        await tester.pump();
        expect(observed.length, 3);
        expect(identical(observed.last, secondBox), isTrue);
      },
    );

    testWidgets(
      '(Issue #551: selective _trimDependents) disposes dropped provider '
      'subscription on a single multi-provider Element while keeping sibling '
      'active',
      (tester) async {
        final user = _UserCubit('Alice');
        final theme = _ThemeCubit('light');
        addTearDown(() async {
          await user.close();
          await theme.close();
        });

        var userSelectorCalls = 0;
        var themeSelectorCalls = 0;
        var buildCount = 0;
        late void Function(bool includeTheme) setIncludeTheme;

        await tester.pumpWidget(
          _ToggleThemeSelectHost(
            user: user,
            theme: theme,
            onCreated: (setter) => setIncludeTheme = setter,
            builder: (context, includeTheme) {
              buildCount++;
              final name = context.select<_UserCubit, String>((u) {
                userSelectorCalls++;
                return u.stateValue;
              });
              final mode = includeTheme
                  ? context.select<_ThemeCubit, String>((t) {
                      themeSelectorCalls++;
                      return t.stateValue;
                    })
                  : 'none';
              return Text('$name:$mode', textDirection: TextDirection.ltr);
            },
          ),
        );

        expect(find.text('Alice:light'), findsOneWidget);
        expect(userSelectorCalls, 1);
        expect(themeSelectorCalls, 1);

        // Drop ThemeCubit selection on the same Element.
        setIncludeTheme(false);
        await tester.pump();
        expect(find.text('Alice:none'), findsOneWidget);

        final themeCallsAfterDrop = themeSelectorCalls;
        final buildsAfterDrop = buildCount;
        theme.toggle();
        await tester.pump();
        expect(themeSelectorCalls, themeCallsAfterDrop);
        expect(buildCount, buildsAfterDrop);

        // Sibling UserCubit subscription must remain active.
        user.rename('Bob');
        await tester.pump();
        expect(find.text('Bob:none'), findsOneWidget);
        expect(userSelectorCalls, greaterThan(1));
      },
    );

    testWidgets(
      '(Issue #551: un-rebuilt ancestor providers via setState) disposes '
      'dropped provider subscription when child drops selection via setState',
      (tester) async {
        final user = _UserCubit('Alice');
        final theme = _ThemeCubit('light');
        addTearDown(() async {
          await user.close();
          await theme.close();
        });

        var userSelectorCalls = 0;
        var themeSelectorCalls = 0;
        var buildCount = 0;
        late void Function(bool includeTheme) setIncludeTheme;

        await tester.pumpWidget(
          BlocSignalProvider<_UserCubit>.value(
            value: user,
            child: BlocSignalProvider<_ThemeCubit>.value(
              value: theme,
              child: _UnrebuiltAncestorToggleHost(
                onCreated: (setter) => setIncludeTheme = setter,
                builder: (context, includeTheme) {
                  buildCount++;
                  final name = context.select<_UserCubit, String>((u) {
                    userSelectorCalls++;
                    return u.stateValue;
                  });
                  final mode = includeTheme
                      ? context.select<_ThemeCubit, String>((t) {
                          themeSelectorCalls++;
                          return t.stateValue;
                        })
                      : 'none';
                  return Text('$name:$mode', textDirection: TextDirection.ltr);
                },
              ),
            ),
          ),
        );

        expect(find.text('Alice:light'), findsOneWidget);
        expect(userSelectorCalls, 1);
        expect(themeSelectorCalls, 1);

        // Drop ThemeCubit selection on the same Element via setState while
        // ancestor BlocSignalProvider widgets do NOT rebuild.
        setIncludeTheme(false);
        await tester.pump();
        expect(find.text('Alice:none'), findsOneWidget);

        final themeCallsAfterDrop = themeSelectorCalls;
        final buildsAfterDrop = buildCount;
        theme.toggle();
        await tester.pump();
        expect(themeSelectorCalls, themeCallsAfterDrop);
        expect(buildCount, buildsAfterDrop);

        // Sibling UserCubit subscription must remain active.
        user.rename('Bob');
        await tester.pump();
        expect(find.text('Bob:none'), findsOneWidget);
        expect(userSelectorCalls, greaterThan(1));
      },
    );

    testWidgets(
      '(Issue #551: un-rebuilt ancestor providers via sibling emission) '
      'disposes dropped provider subscription when sibling emission drops '
      'selection',
      (tester) async {
        final user = _UserCubit('Alice');
        final theme = _ThemeCubit('light');
        addTearDown(() async {
          await user.close();
          await theme.close();
        });

        var userSelectorCalls = 0;
        var themeSelectorCalls = 0;
        var buildCount = 0;

        await tester.pumpWidget(
          BlocSignalProvider<_UserCubit>.value(
            value: user,
            child: BlocSignalProvider<_ThemeCubit>.value(
              value: theme,
              child: Builder(
                builder: (context) {
                  buildCount++;
                  final name = context.select<_UserCubit, String>((u) {
                    userSelectorCalls++;
                    return u.stateValue;
                  });
                  final mode = name == 'Alice'
                      ? context.select<_ThemeCubit, String>((t) {
                          themeSelectorCalls++;
                          return t.stateValue;
                        })
                      : 'none';
                  return Text('$name:$mode', textDirection: TextDirection.ltr);
                },
              ),
            ),
          ),
        );

        expect(find.text('Alice:light'), findsOneWidget);
        expect(userSelectorCalls, 1);
        expect(themeSelectorCalls, 1);

        // Sibling emission drops ThemeCubit selection without rebuilding
        // ancestor BlocSignalProvider widgets.
        user.rename('Bob');
        await tester.pump();
        expect(find.text('Bob:none'), findsOneWidget);

        final themeCallsAfterDrop = themeSelectorCalls;
        final buildsAfterDrop = buildCount;
        theme.toggle();
        await tester.pump();
        expect(themeSelectorCalls, themeCallsAfterDrop);
        expect(buildCount, buildsAfterDrop);

        // Sibling UserCubit subscription must remain active.
        user.rename('Charlie');
        await tester.pump();
        expect(find.text('Charlie:none'), findsOneWidget);
        expect(userSelectorCalls, greaterThan(2));
      },
    );

    testWidgets(
      '(Issue #551: multi-provider context.value swap) retains sibling '
      'context.value subscription and disconnects discarded provider on swap',
      (tester) async {
        final user1 = _UserCubit('Alice');
        final user2 = _UserCubit('Bob');
        final theme = _ThemeCubit('light');
        addTearDown(() async {
          await user1.close();
          await user2.close();
          await theme.close();
        });

        late void Function(_UserCubit next) swapUser;
        var buildCount = 0;

        await tester.pumpWidget(
          BlocSignalProvider<_ThemeCubit>.value(
            value: theme,
            child: _SwapUserHost(
              initialUser: user1,
              onCreated: (setter) => swapUser = setter,
              child: _MultiValueConsumer(
                onBuild: () => buildCount++,
              ),
            ),
          ),
        );

        expect(find.text('Alice:light'), findsOneWidget);

        swapUser(user2);
        await tester.pump();
        expect(find.text('Bob:light'), findsOneWidget);

        // Discarded user1 must be disconnected.
        final buildsAfterSwap = buildCount;
        user1.rename('Stale');
        await tester.pump();
        expect(buildCount, buildsAfterSwap);
        expect(find.text('Bob:light'), findsOneWidget);

        // New user2 and sibling theme must both remain live.
        user2.rename('Charlie');
        await tester.pump();
        expect(find.text('Charlie:light'), findsOneWidget);

        theme.toggle();
        await tester.pump();
        expect(find.text('Charlie:dark'), findsOneWidget);
      },
    );

    testWidgets(
      '(Issue #551: 2->1 same-provider select pruning) disposes trailing '
      'dropped selector on same provider while keeping first selector active',
      (tester) async {
        final pair = _PairCubit(first: 'Alice', second: 1);
        addTearDown(pair.close);

        var firstSelectorCalls = 0;
        var secondSelectorCalls = 0;
        var buildCount = 0;
        late void Function(bool includeSecond) setIncludeSecond;

        await tester.pumpWidget(
          BlocSignalProvider<_PairCubit>.value(
            value: pair,
            child: _UnrebuiltAncestorToggleHost(
              onCreated: (setter) => setIncludeSecond = setter,
              builder: (context, includeSecond) {
                buildCount++;
                final first = context.select<_PairCubit, String>((p) {
                  firstSelectorCalls++;
                  return p.stateValue.first;
                });
                final second = includeSecond
                    ? '${context.select<_PairCubit, int>((p) {
                        secondSelectorCalls++;
                        return p.stateValue.second;
                      })}'
                    : 'none';
                return Text('$first:$second', textDirection: TextDirection.ltr);
              },
            ),
          ),
        );

        expect(find.text('Alice:1'), findsOneWidget);
        expect(firstSelectorCalls, 1);
        expect(secondSelectorCalls, 1);

        // Drop the trailing selection on the same provider beneath un-rebuilt
        // ancestor providers (2 -> 1).
        setIncludeSecond(false);
        await tester.pump();
        expect(find.text('Alice:none'), findsOneWidget);

        final secondCallsAfterDrop = secondSelectorCalls;
        final buildsAfterDrop = buildCount;
        pair.emitSecond(2);
        await tester.pump();
        expect(secondSelectorCalls, secondCallsAfterDrop);
        expect(buildCount, buildsAfterDrop);
        expect(find.text('Alice:none'), findsOneWidget);

        // The kept selector on the same provider must remain active.
        pair.emitFirst('Bob');
        await tester.pump();
        expect(find.text('Bob:none'), findsOneWidget);
        expect(firstSelectorCalls, greaterThan(2));
        expect(secondSelectorCalls, secondCallsAfterDrop);
      },
    );
  });

  group('(Issue #574: GlobalKey reparenting during sibling deactivate())', () {
    for (final probeFirst in [true, false]) {
      final orderLabel = probeFirst ? '[probe, mutator]' : '[mutator, probe]';

      testWidgets(
        '(Issue #574: context.select) updates GlobalKey-reparented identical '
        'StatelessWidget when sibling deactivate() mutates bloc $orderLabel',
        (tester) async {
          final user = _UserCubit('Alice');
          addTearDown(user.close);

          final probeKey = GlobalObjectKey('issue_574_fl_select_$orderLabel');
          final probe = _ConstSelectUserProbe(key: probeKey);
          final mutator = _DeactivateMutatorWidget(
            onDeactivate: () => user.rename('Bob'),
          );
          late VoidCallback reparent;

          await tester.pumpWidget(
            BlocSignalProvider<_UserCubit>.value(
              value: user,
              child: _ReparentHost(
                onCreated: (trigger) => reparent = trigger,
                builder: (context, reparented) => !reparented
                    ? Column(
                        children:
                            probeFirst ? [probe, mutator] : [mutator, probe],
                      )
                    : SizedBox(
                        child: Column(
                          children: [probe],
                        ),
                      ),
              ),
            ),
          );
          expect(find.text('select:Alice'), findsOneWidget);

          reparent();
          await tester.pump();
          expect(find.text('select:Bob'), findsOneWidget);

          user.rename('Charlie');
          await tester.pump();
          expect(find.text('select:Charlie'), findsOneWidget);
        },
      );

      testWidgets(
        '(Issue #574: context.value) updates GlobalKey-reparented identical '
        'StatelessWidget when sibling deactivate() mutates bloc $orderLabel',
        (tester) async {
          final user = _UserCubit('Alice');
          addTearDown(user.close);

          final probeKey = GlobalObjectKey('issue_574_fl_value_$orderLabel');
          final probe = _ConstValueUserProbe(key: probeKey);
          final mutator = _DeactivateMutatorWidget(
            onDeactivate: () => user.rename('Bob'),
          );
          late VoidCallback reparent;

          await tester.pumpWidget(
            BlocSignalProvider<_UserCubit>.value(
              value: user,
              child: _ReparentHost(
                onCreated: (trigger) => reparent = trigger,
                builder: (context, reparented) => !reparented
                    ? Column(
                        children:
                            probeFirst ? [probe, mutator] : [mutator, probe],
                      )
                    : SizedBox(
                        child: Column(
                          children: [probe],
                        ),
                      ),
              ),
            ),
          );
          expect(find.text('value:Alice'), findsOneWidget);

          reparent();
          await tester.pump();
          expect(find.text('value:Bob'), findsOneWidget);

          user.rename('Charlie');
          await tester.pump();
          expect(find.text('value:Charlie'), findsOneWidget);
        },
      );
    }

    testWidgets(
      '(Issue #574: coalescing & permanent unmount) coalesces multiple '
      'emissions during locked frame and skips post-frame rebuild after '
      'permanent unmount',
      (tester) async {
        final user = _UserCubit('Alice');
        addTearDown(user.close);

        const probeKey = GlobalObjectKey('issue_574_fl_coalesce');
        const probe = _ConstSelectUserProbe(key: probeKey);
        final mutator = _DeactivateMutatorWidget(
          onDeactivate: () {
            user
              ..rename('Bob')
              ..rename('Bobby');
          },
        );
        late VoidCallback reparent;

        await tester.pumpWidget(
          BlocSignalProvider<_UserCubit>.value(
            value: user,
            child: _ReparentHost(
              onCreated: (trigger) => reparent = trigger,
              builder: (context, reparented) => !reparented
                  ? Column(children: [mutator, probe])
                  : const SizedBox(child: Column(children: [probe])),
            ),
          ),
        );
        expect(find.text('select:Alice'), findsOneWidget);

        reparent();
        await tester.pump();
        expect(find.text('select:Bobby'), findsOneWidget);

        // Now test permanent unmount with [mutator, unkeyedProbe].
        final user2 = _UserCubit('One');
        addTearDown(user2.close);
        late VoidCallback unmount;
        await tester.pumpWidget(
          BlocSignalProvider<_UserCubit>.value(
            value: user2,
            child: _ReparentHost(
              key: const ValueKey('unmount_host'),
              onCreated: (trigger) => unmount = trigger,
              builder: (context, removed) => !removed
                  ? Column(
                      children: [
                        _DeactivateMutatorWidget(
                          onDeactivate: () => user2.rename('Two'),
                        ),
                        const _ConstSelectUserProbe(),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        );
        expect(find.text('select:One'), findsOneWidget);

        unmount();
        await tester.pump();
        expect(find.text('select:Two'), findsNothing);

        // Staying-mounted sibling updates via post-frame callback when
        // mutator.deactivate() emits during locked frame:
        // (a) multiple emissions in one persistentCallbacks pass coalesce into
        //     a single post-frame rebuild;
        // (b) a second persistentCallbacks pass triggers another rebuild
        //     (verifying _rebuildScheduled resets to false).
        final user3 = _UserCubit('Stay1');
        addTearDown(user3.close);
        var stayBuildCount = 0;
        final stayProbe = _CountingSelectUserProbe(
          onBuild: () => stayBuildCount++,
        );
        late void Function(int nextStep) setStep;
        await tester.pumpWidget(
          BlocSignalProvider<_UserCubit>.value(
            value: user3,
            child: _StepHost(
              key: const ValueKey('staying_sibling_host'),
              onCreated: (setter) => setStep = setter,
              builder: (context, currentStep) => Column(
                children: [
                  if (currentStep == 0)
                    _DeactivateMutatorWidget(
                      key: const ValueKey('stay_mutator_1'),
                      onDeactivate: () {
                        user3
                          ..rename('Stay2')
                          ..rename('Stay3');
                      },
                    ),
                  if (currentStep == 1)
                    _DeactivateMutatorWidget(
                      key: const ValueKey('stay_mutator_2'),
                      onDeactivate: () => user3.rename('Stay4'),
                    ),
                  stayProbe,
                ],
              ),
            ),
          ),
        );
        expect(find.text('stay:Stay1'), findsOneWidget);
        expect(stayBuildCount, 1);

        // First persistentCallbacks pass: 2 emissions coalesce into 1 rebuild.
        setStep(1);
        await tester.pump();
        await tester.pump();
        expect(find.text('stay:Stay3'), findsOneWidget);
        expect(stayBuildCount, 2);

        // Second persistentCallbacks pass: _rebuildScheduled was reset, so
        // another post-frame rebuild is scheduled and runs.
        setStep(2);
        await tester.pump();
        await tester.pump();
        expect(find.text('stay:Stay4'), findsOneWidget);
        expect(stayBuildCount, 3);
      },
    );

    testWidgets(
      '(Issue #574: debugBuilding reparenting) updates GlobalKey-reparented '
      'identical StatelessWidget when sibling deactivate() mutates bloc '
      'during buildScope with SchedulerPhase.idle [mutator, probe]',
      (tester) async {
        final user = _UserCubit('Alice');
        addTearDown(user.close);

        const probeKey = GlobalObjectKey('issue_574_fl_debug_building');
        const probe = _ConstSelectUserProbe(key: probeKey);
        final mutator = _DeactivateMutatorWidget(
          onDeactivate: () => user.rename('Bob'),
        );
        late VoidCallback reparent;

        await tester.pumpWidget(
          BlocSignalProvider<_UserCubit>.value(
            value: user,
            child: _ReparentHost(
              key: const ValueKey('idle_debug_building_host'),
              onCreated: (trigger) => reparent = trigger,
              builder: (context, reparented) => !reparented
                  ? Column(children: [mutator, probe])
                  : const SizedBox(child: Column(children: [probe])),
            ),
          ),
        );
        expect(find.text('select:Alice'), findsOneWidget);
        expect(SchedulerBinding.instance.schedulerPhase, SchedulerPhase.idle);

        // Drive buildScope directly while SchedulerPhase is idle and
        // buildOwner.debugBuilding is true.
        reparent();
        tester.binding.buildOwner!.buildScope(tester.binding.rootElement!);
        tester.binding.buildOwner!.finalizeTree();
        await tester.pump();
        expect(find.text('select:Bob'), findsOneWidget);

        user.rename('Charlie');
        await tester.pump();
        expect(find.text('select:Charlie'), findsOneWidget);
      },
    );
  });
}

class _ToggleThemeSelectHost extends StatefulWidget {
  const _ToggleThemeSelectHost({
    required this.user,
    required this.theme,
    required this.onCreated,
    required this.builder,
  });

  final _UserCubit user;
  final _ThemeCubit theme;
  final void Function(void Function(bool includeTheme) setIncludeTheme)
      onCreated;
  final Widget Function(BuildContext context, bool includeTheme) builder;

  @override
  State<_ToggleThemeSelectHost> createState() => _ToggleThemeSelectHostState();
}

class _ToggleThemeSelectHostState extends State<_ToggleThemeSelectHost> {
  bool _includeTheme = true;

  @override
  void initState() {
    super.initState();
    widget.onCreated(
      (includeTheme) => setState(() => _includeTheme = includeTheme),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocSignalProvider<_UserCubit>.value(
      value: widget.user,
      child: BlocSignalProvider<_ThemeCubit>.value(
        value: widget.theme,
        child: Builder(
          builder: (ctx) => widget.builder(ctx, _includeTheme),
        ),
      ),
    );
  }
}

class _MultiValueConsumer extends StatelessWidget {
  const _MultiValueConsumer({this.onBuild});

  final VoidCallback? onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild?.call();
    final user = context.value<_UserCubit, String>();
    final theme = context.value<_ThemeCubit, String>();
    return Text('$user:$theme', textDirection: TextDirection.ltr);
  }
}

class _UnrebuiltAncestorToggleHost extends StatefulWidget {
  const _UnrebuiltAncestorToggleHost({
    required this.onCreated,
    required this.builder,
  });

  final void Function(void Function(bool includeTheme) setIncludeTheme)
      onCreated;
  final Widget Function(BuildContext context, bool includeTheme) builder;

  @override
  State<_UnrebuiltAncestorToggleHost> createState() =>
      _UnrebuiltAncestorToggleHostState();
}

class _UnrebuiltAncestorToggleHostState
    extends State<_UnrebuiltAncestorToggleHost> {
  bool _includeTheme = true;

  @override
  void initState() {
    super.initState();
    widget.onCreated(
      (includeTheme) => setState(() => _includeTheme = includeTheme),
    );
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _includeTheme);
  }
}

class _ConstSelectUserProbe extends StatelessWidget {
  const _ConstSelectUserProbe({super.key});

  static String _selectUser(_UserCubit cubit) => cubit.stateValue;

  @override
  Widget build(BuildContext context) {
    final name = context.select<_UserCubit, String>(_selectUser);
    return Text('select:$name', textDirection: TextDirection.ltr);
  }
}

class _ConstValueUserProbe extends StatelessWidget {
  const _ConstValueUserProbe({super.key});

  @override
  Widget build(BuildContext context) {
    final name = context.value<_UserCubit, String>();
    return Text('value:$name', textDirection: TextDirection.ltr);
  }
}

class _DeactivateMutatorWidget extends StatefulWidget {
  const _DeactivateMutatorWidget({
    required this.onDeactivate,
    super.key,
  });

  final VoidCallback onDeactivate;

  @override
  State<_DeactivateMutatorWidget> createState() =>
      _DeactivateMutatorWidgetState();
}

class _DeactivateMutatorWidgetState extends State<_DeactivateMutatorWidget> {
  @override
  void deactivate() {
    widget.onDeactivate();
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _ReparentHost extends StatefulWidget {
  const _ReparentHost({
    required this.onCreated,
    required this.builder,
    super.key,
  });

  final void Function(VoidCallback trigger) onCreated;
  final Widget Function(BuildContext context, bool reparented) builder;

  @override
  State<_ReparentHost> createState() => _ReparentHostState();
}

class _ReparentHostState extends State<_ReparentHost> {
  bool _reparented = false;

  @override
  void initState() {
    super.initState();
    widget.onCreated(() => setState(() => _reparented = true));
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _reparented);
}

class _StepHost extends StatefulWidget {
  const _StepHost({
    required this.onCreated,
    required this.builder,
    super.key,
  });

  final void Function(void Function(int step) setStep) onCreated;
  final Widget Function(BuildContext context, int step) builder;

  @override
  State<_StepHost> createState() => _StepHostState();
}

class _StepHostState extends State<_StepHost> {
  int _step = 0;

  @override
  void initState() {
    super.initState();
    widget.onCreated((step) => setState(() => _step = step));
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _step);
}

class _CountingSelectUserProbe extends StatelessWidget {
  const _CountingSelectUserProbe({this.onBuild});

  final VoidCallback? onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild?.call();
    final name = context.select<_UserCubit, String>(
      _ConstSelectUserProbe._selectUser,
    );
    return Text('stay:$name', textDirection: TextDirection.ltr);
  }
}
