import 'package:bloc_signals_flutter/src/frame_lock.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('(Issue #586) isFrameLocked', () {
    testWidgets(
      'returns false when schedulerPhase is idle and debugBuilding is false',
      (tester) async {
        expect(SchedulerBinding.instance.schedulerPhase, SchedulerPhase.idle);
        expect(WidgetsBinding.instance.buildOwner?.debugBuilding, isFalse);
        expect(isFrameLocked, isFalse);
      },
    );

    testWidgets(
      'returns true during SchedulerPhase.persistentCallbacks',
      (tester) async {
        SchedulerPhase? observedPhase;
        bool? observedLocked;
        var recorded = false;

        SchedulerBinding.instance.addPersistentFrameCallback((_) {
          if (recorded) return;
          recorded = true;
          observedPhase = SchedulerBinding.instance.schedulerPhase;
          observedLocked = isFrameLocked;
        });

        await tester.pumpWidget(const SizedBox.shrink());

        expect(observedPhase, SchedulerPhase.persistentCallbacks);
        expect(observedLocked, isTrue);
        expect(isFrameLocked, isFalse);
      },
    );

    testWidgets(
      'returns true when buildOwner.debugBuilding is true while idle',
      (tester) async {
        var checkDuringBuild = false;
        SchedulerPhase? observedPhase;
        bool? observedDebugBuilding;
        bool? observedLocked;

        await tester.pumpWidget(
          Builder(
            builder: (context) {
              if (checkDuringBuild) {
                observedPhase = SchedulerBinding.instance.schedulerPhase;
                observedDebugBuilding =
                    WidgetsBinding.instance.buildOwner?.debugBuilding;
                observedLocked = isFrameLocked;
              }
              return const SizedBox.shrink();
            },
          ),
        );

        expect(SchedulerBinding.instance.schedulerPhase, SchedulerPhase.idle);

        checkDuringBuild = true;
        tester.element(find.byType(Builder)).markNeedsBuild();
        tester.binding.buildOwner!
          ..buildScope(tester.binding.rootElement!)
          ..finalizeTree();

        expect(observedPhase, SchedulerPhase.idle);
        expect(observedDebugBuilding, isTrue);
        expect(observedLocked, isTrue);
        expect(isFrameLocked, isFalse);
      },
    );
  });
}
