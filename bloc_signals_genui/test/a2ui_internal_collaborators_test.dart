import 'package:bloc_signals_genui/src/a2ui_form_validator.dart';
import 'package:bloc_signals_genui/src/a2ui_message_parser.dart';
import 'package:test/test.dart';

void main() {
  group('A2uiFormValidator (Issue #630)', () {
    test('resolveValidationRegExp compiles valid pattern with custom validator',
        () {
      final calls = <String>[];
      final regExp = A2uiFormValidator.resolveValidationRegExp(
        r'^[a-z]+$',
        patternValidator: (pattern) {
          calls.add(pattern);
          return true;
        },
      );

      expect(calls, equals([r'^[a-z]+$']));
      expect(regExp, isNotNull);
      expect(regExp!.hasMatch('abc'), isTrue);
      expect(regExp.hasMatch('123'), isFalse);
    });

    test(
        'resolveValidationRegExp returns null on invalid syntax with custom '
        'validator', () {
      final regExp = A2uiFormValidator.resolveValidationRegExp(
        '[unclosed',
        patternValidator: (_) => true,
      );

      expect(regExp, isNull);
    });

    test('isSafeValidationPattern parses uppercase hex escapes', () {
      expect(
        A2uiFormValidator.isSafeValidationPattern(r'^[\x41-\x46]+$'),
        isTrue,
      );
      expect(
        A2uiFormValidator.isSafeValidationPattern(r'^(?:\x4A|\x4B)+$'),
        isTrue,
      );
    });
  });

  group('A2uiMessageParser (Issue #630)', () {
    const parser = A2uiMessageParser(
      maxChunkLength: 1024,
      maxMessagesPerBatch: 16,
      maxComponentsPerSurface: 64,
    );

    test('toStringKeyedMap throws FormatException on non-String keys', () {
      expect(
        () => A2uiMessageParser.toStringKeyedMap(
          <dynamic, dynamic>{1: 'value'},
          context: 'payload',
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Expected String keys in payload, got int.',
          ),
        ),
      );
    });

    test('normalizeJson rejects non-Map updateComponents', () {
      expect(
        () => parser.normalizeJson(<String, dynamic>{
          'updateComponents': 'not-a-map',
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Expected JSON object for updateComponents, got String.',
          ),
        ),
      );
    });

    test('normalizeJson rejects non-List updateComponents.components', () {
      expect(
        () => parser.normalizeJson(<String, dynamic>{
          'updateComponents': <String, dynamic>{
            'components': 'not-a-list',
          },
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Expected components list in updateComponents, got String.',
          ),
        ),
      );
    });

    test('normalizeJson rejects non-List createSurface.components', () {
      expect(
        () => parser.normalizeJson(<String, dynamic>{
          'createSurface': <String, dynamic>{
            'components': 42,
          },
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Expected components list in createSurface, got int.',
          ),
        ),
      );
    });

    test('normalizeComponentMap rejects non-Map properties', () {
      expect(
        () => parser.normalizeComponentMap(<String, dynamic>{
          'id': 'btn',
          'properties': <String>['invalid'],
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Expected JSON object for component properties, got List<String>.',
          ),
        ),
      );
    });
  });
}
