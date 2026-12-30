import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:test/test.dart';

/// Categorized declared members extracted from `BlocSignalBase`.
class BlocSignalBaseSurface {
  /// Creates a [BlocSignalBaseSurface].
  const new({
    required this.constructors,
    required this.coreMembers,
    required this.deprecatedMembers,
    required this.privateMembers,
  });

  /// Declared constructor names (class name for unnamed constructors).
  final Set<String> constructors;

  /// Non-private, non-`@Deprecated` methods, getters, setters, and fields.
  final Set<String> coreMembers;

  /// Non-private, `@Deprecated`-annotated methods, getters, setters, and
  /// fields.
  final Set<String> deprecatedMembers;

  /// Declared members whose name starts with `'_'`.
  final Set<String> privateMembers;
}

const Set<String> _expectedConstructors = <String>{'BlocSignalBase'};

const Set<String> _expectedCoreMembers = <String>{
  'get isClosed',
  'get state',
  'get value',
  'get stateValue',
  'method equals',
  'method emit',
  'method onChange',
  'method onError',
  'method emitError',
  'method addError',
  'method close',
};

const Set<String> _expectedDeprecatedMembers = <String>{
  'static final field ambientZoneBlocKey',
  'static final field ambientZoneDispatchTokenKey',
  'static final field ambientZoneCancellationTokenKey',
  'get zoneEventKey',
  'get zoneBlocKey',
  'get zoneDispatchContextKey',
  'method handleTransition',
  'method emitTelemetry',
  'method onTelemetry',
  'method createEffect',
  'method manageResource',
  'method manageStreamSubscription',
  'method manageTimer',
  'method registerCloseCallback',
  'method onReset',
  'get isHistorySuppressed',
  'method runWithoutHistory',
};

const Set<String> _expectedPrivateMembers = <String>{
  'static final field _defaultZoneDispatchContextKey',
};

const BlocSignalBaseSurface _expectedSurface = BlocSignalBaseSurface(
  constructors: _expectedConstructors,
  coreMembers: _expectedCoreMembers,
  deprecatedMembers: _expectedDeprecatedMembers,
  privateMembers: _expectedPrivateMembers,
);

bool _hasDeprecatedAnnotation(AnnotatedNode node) {
  for (final annotation in node.metadata) {
    final name = annotation.name.name;
    if (name == 'Deprecated' || name == 'deprecated') {
      return true;
    }
  }
  return false;
}

/// Parses [source] and extracts the declared member surface of
/// `BlocSignalBase`.
BlocSignalBaseSurface extractBlocSignalBaseSurface(String source) {
  final result = parseString(content: source);
  if (result.errors.isNotEmpty) {
    throw FormatException(
      'Failed to parse Dart source: ${result.errors.join('; ')}',
    );
  }

  ClassDeclaration? targetClass;
  for (final declaration in result.unit.declarations) {
    if (declaration is ClassDeclaration &&
        declaration.namePart.typeName.lexeme == 'BlocSignalBase') {
      targetClass = declaration;
      break;
    }
  }

  if (targetClass == null) {
    throw StateError('Could not find ClassDeclaration named BlocSignalBase.');
  }

  final body = targetClass.body;
  if (body is! BlockClassBody) {
    throw StateError('BlocSignalBase must have a block class body.');
  }

  final className = targetClass.namePart.typeName.lexeme;
  final constructors = <String>{};
  final coreMembers = <String>{};
  final deprecatedMembers = <String>{};
  final privateMembers = <String>{};

  void classify(
    String descriptor, {
    required String rawName,
    required bool isDeprecated,
  }) {
    if (rawName.startsWith('_')) {
      privateMembers.add(descriptor);
    } else if (isDeprecated) {
      deprecatedMembers.add(descriptor);
    } else {
      coreMembers.add(descriptor);
    }
  }

  for (final member in body.members) {
    if (member is ConstructorDeclaration) {
      final ctorName = member.name?.lexeme;
      constructors.add(ctorName == null ? className : '$className.$ctorName');
    } else if (member is MethodDeclaration) {
      final rawName = member.name.lexeme;
      final staticPrefix = member.isStatic ? 'static ' : '';
      final kind = member.isGetter
          ? 'get'
          : member.isSetter
          ? 'set'
          : 'method';
      classify(
        '$staticPrefix$kind $rawName',
        rawName: rawName,
        isDeprecated: _hasDeprecatedAnnotation(member),
      );
    } else if (member is FieldDeclaration) {
      final isDeprecated = _hasDeprecatedAnnotation(member);
      final staticPrefix = member.isStatic ? 'static ' : '';
      final mutabilityPrefix = member.fields.isConst
          ? 'const '
          : member.fields.isFinal
          ? 'final '
          : '';
      for (final variable in member.fields.variables) {
        final rawName = variable.name.lexeme;
        classify(
          '$staticPrefix${mutabilityPrefix}field $rawName',
          rawName: rawName,
          isDeprecated: isDeprecated,
        );
      }
    }
  }

  return BlocSignalBaseSurface(
    constructors: constructors,
    coreMembers: coreMembers,
    deprecatedMembers: deprecatedMembers,
    privateMembers: privateMembers,
  );
}

/// Validates [actual] against [expected] and throws a [StateError] detailing
/// any unexpected or missing members.
void validateBlocSignalBaseAllowlist(
  BlocSignalBaseSurface actual, {
  BlocSignalBaseSurface expected = _expectedSurface,
}) {
  final violations = <String>[];

  void compare(
    String category,
    Set<String> actualSet,
    Set<String> expectedSet,
  ) {
    final unexpected = actualSet.difference(expectedSet).toList()..sort();
    final missing = expectedSet.difference(actualSet).toList()..sort();
    if (unexpected.isNotEmpty) {
      violations.add('Unexpected $category: ${unexpected.join(', ')}');
    }
    if (missing.isNotEmpty) {
      violations.add('Missing $category: ${missing.join(', ')}');
    }
  }

  compare('constructors', actual.constructors, expected.constructors);
  compare('coreMembers', actual.coreMembers, expected.coreMembers);
  compare(
    'deprecatedMembers',
    actual.deprecatedMembers,
    expected.deprecatedMembers,
  );
  compare('privateMembers', actual.privateMembers, expected.privateMembers);

  if (violations.isNotEmpty) {
    throw StateError(
      'BlocSignalBase surface allowlist violation '
      '(Issue #635):\n${violations.map((v) => '  - $v').join('\n')}',
    );
  }
}

void main() {
  group('BlocSignalBase allowlist (Issue #635)', () {
    test('bloc_signals_base.dart matches frozen member allowlist', () {
      final file = File('bloc_signals/lib/src/bloc_signals_base.dart');
      expect(file.existsSync(), isTrue);

      final surface = extractBlocSignalBaseSurface(file.readAsStringSync());

      expect(surface.constructors, hasLength(1));
      expect(surface.coreMembers, hasLength(11));
      expect(surface.deprecatedMembers, hasLength(17));
      expect(surface.privateMembers, hasLength(1));

      expect(() => validateBlocSignalBaseAllowlist(surface), returnsNormally);
    });

    test('fails when an unauthorized core member is added', () {
      const source = '''
abstract class BlocSignalBase<StateType> {
  const BlocSignalBase();
  bool get isClosed;
  void unauthorizedHook() {}
}
''';
      const expected = BlocSignalBaseSurface(
        constructors: <String>{'BlocSignalBase'},
        coreMembers: <String>{'get isClosed'},
        deprecatedMembers: <String>{},
        privateMembers: <String>{},
      );

      final actual = extractBlocSignalBaseSurface(source);
      expect(
        () => validateBlocSignalBaseAllowlist(actual, expected: expected),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('Unexpected coreMembers'),
              contains('method unauthorizedHook'),
            ),
          ),
        ),
      );
    });

    test('fails when an allowlisted member is removed', () {
      const source = '''
abstract class BlocSignalBase<StateType> {
  const BlocSignalBase();
}
''';
      const expected = BlocSignalBaseSurface(
        constructors: <String>{'BlocSignalBase'},
        coreMembers: <String>{'get isClosed'},
        deprecatedMembers: <String>{},
        privateMembers: <String>{},
      );

      final actual = extractBlocSignalBaseSurface(source);
      expect(
        () => validateBlocSignalBaseAllowlist(actual, expected: expected),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(contains('Missing coreMembers'), contains('get isClosed')),
          ),
        ),
      );
    });

    test('fails when a deprecated member loses its annotation', () {
      const source = '''
abstract class BlocSignalBase<StateType> {
  const BlocSignalBase();
  void onReset() {}
}
''';
      const expected = BlocSignalBaseSurface(
        constructors: <String>{'BlocSignalBase'},
        coreMembers: <String>{},
        deprecatedMembers: <String>{'method onReset'},
        privateMembers: <String>{},
      );

      final actual = extractBlocSignalBaseSurface(source);
      expect(
        () => validateBlocSignalBaseAllowlist(actual, expected: expected),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('Unexpected coreMembers: method onReset'),
              contains('Missing deprecatedMembers: method onReset'),
            ),
          ),
        ),
      );
    });

    test('fails when a new deprecated member is added', () {
      const source = '''
abstract class BlocSignalBase<StateType> {
  const BlocSignalBase();
  @Deprecated('Use something else')
  void extraDeprecatedHook() {}
}
''';
      const expected = BlocSignalBaseSurface(
        constructors: <String>{'BlocSignalBase'},
        coreMembers: <String>{},
        deprecatedMembers: <String>{},
        privateMembers: <String>{},
      );

      final actual = extractBlocSignalBaseSurface(source);
      expect(
        () => validateBlocSignalBaseAllowlist(actual, expected: expected),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('Unexpected deprecatedMembers'),
              contains('method extraDeprecatedHook'),
            ),
          ),
        ),
      );
    });

    test('fails when a setter is added with the same name as an allowlisted '
        'getter', () {
      const source = '''
abstract class BlocSignalBase<StateType> {
  const BlocSignalBase();
  StateType get value;
  set value(StateType next) {}
}
''';
      const expected = BlocSignalBaseSurface(
        constructors: <String>{'BlocSignalBase'},
        coreMembers: <String>{'get value'},
        deprecatedMembers: <String>{},
        privateMembers: <String>{},
      );

      final actual = extractBlocSignalBaseSurface(source);
      expect(
        () => validateBlocSignalBaseAllowlist(actual, expected: expected),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(contains('Unexpected coreMembers'), contains('set value')),
          ),
        ),
      );
    });

    test(
      'fails when a static final field is converted to a mutable static field',
      () {
        const source = '''
abstract class BlocSignalBase<StateType> {
  const BlocSignalBase();
  @Deprecated('Use BlocSignalZoneKeys.ambientZoneBlocKey instead.')
  static Object ambientZoneBlocKey = Object();
}
''';
        const expected = BlocSignalBaseSurface(
          constructors: <String>{'BlocSignalBase'},
          coreMembers: <String>{},
          deprecatedMembers: <String>{'static final field ambientZoneBlocKey'},
          privateMembers: <String>{},
        );

        final actual = extractBlocSignalBaseSurface(source);
        expect(
          () => validateBlocSignalBaseAllowlist(actual, expected: expected),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              allOf(
                contains(
                  'Unexpected deprecatedMembers: '
                  'static field ambientZoneBlocKey',
                ),
                contains(
                  'Missing deprecatedMembers: '
                  'static final field ambientZoneBlocKey',
                ),
              ),
            ),
          ),
        );
      },
    );
  });
}
