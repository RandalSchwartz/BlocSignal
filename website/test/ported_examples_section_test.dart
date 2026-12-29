import 'package:blocsignal_website/src/components/ported_examples_section.dart';
import 'package:jaspr/jaspr.dart';
import 'package:test/test.dart';

void _collectDomTextAndLinks(
  Component component,
  StringBuffer textBuffer,
  List<Map<String, String>> anchorAttributes,
) {
  if (component is Text) {
    textBuffer.write(component.text);
    return;
  }
  if (component is StatelessComponent) {
    final element = component.createElement();
    // Calling build() directly on StatelessComponent in unit test.
    // ignore: invalid_use_of_protected_member
    final built = component.build(element);
    _collectDomTextAndLinks(built, textBuffer, anchorAttributes);
  } else if (component is DomComponent) {
    if (component.tag == 'a') {
      anchorAttributes.add(component.attributes ?? const {});
    }
    final children = component.children;
    if (children != null) {
      for (final child in children) {
        _collectDomTextAndLinks(child, textBuffer, anchorAttributes);
      }
    }
  }
}

void main() {
  group('(Issue #619) PortedExamplesSection DartPad links', () {
    test('renders Try in DartPad links on all 20 ported benchmark cards', () {
      const component = PortedExamplesSection();
      final element = component.createElement();
      final built = component.build(element);

      final textBuffer = StringBuffer();
      final anchorAttributes = <Map<String, String>>[];
      _collectDomTextAndLinks(built, textBuffer, anchorAttributes);

      final dartpadLinks = anchorAttributes.where((attrs) {
        final href = attrs['href'] ?? '';
        return href.startsWith('https://preview.dartpad.dev/');
      }).toList();

      expect(
        dartpadLinks,
        hasLength(20),
        reason:
            'Each of the 20 ported benchmark cards (10 BLoC + 7 Signals + '
            '3 Riverpod) must include a DartPad link',
      );

      for (final link in dartpadLinks) {
        expect(link['rel'], equals('noopener noreferrer'));
        expect(link['target'], equals('_blank'));
        final uri = Uri.parse(link['href']!);
        final archiveUrl = uri.queryParameters['url'];
        expect(archiveUrl, isNotNull);
        expect(archiveUrl, startsWith('https://blocsignal.dev/examples/'));
        expect(archiveUrl, endsWith('.tar.gz'));
      }

      expect(textBuffer.toString(), contains('Try in DartPad ↗'));
    });
  });
}
