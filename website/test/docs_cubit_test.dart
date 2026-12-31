import 'package:blocsignal_website/src/cubits/docs_cubit.dart';
import 'package:test/test.dart';

void main() {
  group('DocsCubit', () {
    late DocsCubit cubit;

    setUp(() {
      cubit = DocsCubit(initialSectionId: 'overview');
    });

    tearDown(() async {
      await cubit.close();
    });

    test('initializes with default state values', () {
      expect(cubit.value.activeSectionId, equals('overview'));
      expect(cubit.value.searchQuery, isEmpty);
      expect(cubit.value.isMobileDrawerOpen, isFalse);
      expect(cubit.value.selectedDartVersion, equals('3.13'));
      expect(
        cubit.value.expandedCategories,
        containsAll([
          'Getting Started',
          'Core Concepts',
          'Flutter Integration',
        ]),
      );
    });

    test(
      'selectSection updates activeSectionId and expands target category',
      () {
        cubit.selectSection('testing-guide', pushHistory: false);

        expect(cubit.value.activeSectionId, equals('testing-guide'));
        expect(cubit.value.expandedCategories, contains('Testing'));
        expect(cubit.value.isMobileDrawerOpen, isFalse);
      },
    );

    test('selectSection ignores selecting the already active section', () {
      final initialState = cubit.value;
      cubit.selectSection('overview', pushHistory: false);

      expect(cubit.value, equals(initialState));
    });

    test('updateSearch updates searchQuery in state', () {
      cubit.updateSearch('hydrate');
      expect(cubit.value.searchQuery, equals('hydrate'));

      cubit.updateSearch('');
      expect(cubit.value.searchQuery, isEmpty);
    });

    test('toggleCategory adds and removes category expansion', () {
      expect(cubit.value.expandedCategories, contains('Getting Started'));

      // Collapse
      cubit.toggleCategory('Getting Started');
      expect(
        cubit.value.expandedCategories,
        isNot(contains('Getting Started')),
      );

      // Re-expand
      cubit.toggleCategory('Getting Started');
      expect(cubit.value.expandedCategories, contains('Getting Started'));
    });

    test('toggleMobileDrawer and closeMobileDrawer manage drawer state', () {
      expect(cubit.value.isMobileDrawerOpen, isFalse);

      cubit.toggleMobileDrawer();
      expect(cubit.value.isMobileDrawerOpen, isTrue);

      cubit.closeMobileDrawer();
      expect(cubit.value.isMobileDrawerOpen, isFalse);
    });

    test('setDartVersion updates code syntax preference', () {
      expect(cubit.value.selectedDartVersion, equals('3.13'));

      cubit.setDartVersion('3.5');
      expect(cubit.value.selectedDartVersion, equals('3.5'));

      // Setting same version does not emit duplicate
      cubit.setDartVersion('3.5');
      expect(cubit.value.selectedDartVersion, equals('3.5'));
    });
  });
}
