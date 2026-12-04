import 'dart:io';

import 'package:test/test.dart';

File _resolveRepoFile(String relativePath) {
  var dir = Directory.current;
  while (dir.path != dir.parent.path) {
    final candidate = File('${dir.path}/$relativePath');
    if (candidate.existsSync()) {
      return candidate;
    }
    dir = dir.parent;
  }
  return File(relativePath);
}

String _stripCssComments(String css) =>
    css.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');

String? _extractRuleBlock(String css, String selector) {
  final escaped = RegExp.escape(selector);
  final match = RegExp('(?:^|[\\s}])$escaped\\s*\\{([^}]*)\\}').firstMatch(css);
  return match?.group(1);
}

void main() {
  group('(Issue #539) Docs Link Styles', () {
    late String strippedCss;

    setUpAll(() {
      final cssFile = _resolveRepoFile('website/web/styles.css');
      expect(
        cssFile.existsSync(),
        isTrue,
        reason: 'website/web/styles.css must exist',
      );
      strippedCss = _stripCssComments(cssFile.readAsStringSync());
    });

    test('(Issue #539) defines base .docs-link button reset and link rule', () {
      final block = _extractRuleBlock(strippedCss, '.docs-link');
      expect(
        block,
        isNotNull,
        reason: '.docs-link rule must exist in styles.css',
      );

      expect(
        RegExp(r'(?:^|[;\s])background:\s*transparent\b').hasMatch(block!),
        isTrue,
        reason: '.docs-link must set background: transparent',
      );
      expect(
        RegExp(r'(?:^|[;\s])border:\s*none\b').hasMatch(block),
        isTrue,
        reason: '.docs-link must set border: none',
      );
      expect(
        RegExp(r'(?:^|[;\s])padding:\s*0\b').hasMatch(block),
        isTrue,
        reason: '.docs-link must set padding: 0',
      );
      expect(
        RegExp(r'(?:^|[;\s])font:\s*inherit\b').hasMatch(block),
        isTrue,
        reason: '.docs-link must set font: inherit',
      );
      expect(
        RegExp(r'(?:^|[;\s])cursor:\s*pointer\b').hasMatch(block),
        isTrue,
        reason: '.docs-link must set cursor: pointer',
      );
      expect(
        RegExp(r'(?:^|[;\s])display:\s*inline\b').hasMatch(block),
        isTrue,
        reason: '.docs-link must set display: inline',
      );
      expect(
        RegExp(r'(?:^|[;\s])color:\s*var\(--accent-cyan\)').hasMatch(block),
        isTrue,
        reason: '.docs-link must set color: var(--accent-cyan)',
      );
      expect(
        RegExp(r'(?:^|[;\s])text-decoration:\s*underline\b').hasMatch(block),
        isTrue,
        reason: '.docs-link must set text-decoration: underline',
      );
    });

    test('(Issue #539) defines .docs-link:hover rule', () {
      final block = _extractRuleBlock(strippedCss, '.docs-link:hover');
      expect(
        block,
        isNotNull,
        reason: '.docs-link:hover rule must exist in styles.css',
      );

      expect(
        RegExp(r'(?:^|[;\s])color:\s*var\(--text-primary\)').hasMatch(block!),
        isTrue,
        reason: '.docs-link:hover must set color: var(--text-primary)',
      );
    });

    test('(Issue #539) defines .docs-link:focus-visible rule', () {
      final block = _extractRuleBlock(strippedCss, '.docs-link:focus-visible');
      expect(
        block,
        isNotNull,
        reason: '.docs-link:focus-visible rule must exist in styles.css',
      );

      expect(
        RegExp(r'(?:^|[;\s])outline:\s*2px\s+solid\s+var\(--accent-cyan\)')
            .hasMatch(block!),
        isTrue,
        reason:
            '.docs-link:focus-visible must set '
            'outline: 2px solid var(--accent-cyan)',
      );
    });
  });
}
