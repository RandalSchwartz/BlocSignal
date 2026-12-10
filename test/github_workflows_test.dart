import 'dart:io';

import 'package:test/test.dart';

Directory _resolveRepoRoot() {
  var dir = Directory.current;
  while (dir.path != dir.parent.path) {
    if (Directory('${dir.path}/.github/workflows').existsSync()) {
      return dir;
    }
    dir = dir.parent;
  }
  return Directory.current;
}

List<File> _workflowFiles() {
  final workflowsDir = Directory(
    '${_resolveRepoRoot().path}/.github/workflows',
  );
  if (!workflowsDir.existsSync()) {
    return <File>[];
  }
  return workflowsDir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.yml') || f.path.endsWith('.yaml'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
}

/// Extracts all `run:` command blocks (single-line and multi-line) from YAML
/// lines without requiring an external YAML parser package.
List<String> _extractRunBlocks(String yamlContent) {
  final lines = yamlContent.split('\n');
  final blocks = <String>[];
  final runHeaderPattern = RegExp(r'^(\s*)(?:-\s*)?run:\s*(.*)$');

  var i = 0;
  while (i < lines.length) {
    final match = runHeaderPattern.firstMatch(lines[i]);
    if (match == null) {
      i++;
      continue;
    }

    final baseIndent = match.group(1)!.length;
    final inlineValue = match.group(2)!.trim();

    if (inlineValue == '|' ||
        inlineValue == '|-' ||
        inlineValue == '>' ||
        inlineValue == '>-') {
      final buffer = StringBuffer();
      i++;
      int? blockIndent;
      while (i < lines.length) {
        final line = lines[i];
        if (line.trim().isEmpty) {
          buffer.writeln();
          i++;
          continue;
        }
        final currentIndent = line.length - line.trimLeft().length;
        blockIndent ??= currentIndent;
        if (currentIndent <= baseIndent || currentIndent < blockIndent) {
          break;
        }
        buffer.writeln(line.substring(blockIndent));
        i++;
      }
      blocks.add(buffer.toString());
    } else {
      blocks.add(inlineValue);
      i++;
    }
  }
  return blocks;
}

void main() {
  group('GitHub Actions Workflow Security Hardening (Issue #420)', () {
    test('(Issue #420) every uses: entry in .github/workflows/*.yml is pinned '
        'to a 40-character lowercase hex commit SHA', () {
      final files = _workflowFiles();
      expect(
        files,
        isNotEmpty,
        reason: 'At least one workflow file must exist in .github/workflows/',
      );

      final usesPattern = RegExp(r'^\s*(?:-\s*)?uses:\s*([^\s#]+)');
      final shaPinPattern = RegExp(r'^[^@]+@[0-9a-f]{40}$');

      for (final file in files) {
        final lines = file.readAsLinesSync();
        var foundUses = false;
        for (var lineIndex = 0; lineIndex < lines.length; lineIndex++) {
          final line = lines[lineIndex];
          if (line.trimLeft().startsWith('#')) continue;
          final match = usesPattern.firstMatch(line);
          if (match == null) continue;
          foundUses = true;
          final target = match.group(1)!;
          expect(
            shaPinPattern.hasMatch(target),
            isTrue,
            reason:
                '${file.path}:${lineIndex + 1} uses "$target" which is not '
                'pinned to a 40-character lowercase hex commit SHA',
          );
        }
        expect(
          foundUses,
          isTrue,
          reason: '${file.path} should contain at least one uses: entry',
        );
      }
    });

    test('(Issue #420) ci.yml declares least-privilege permissions with '
        'contents: read', () {
      final ciFile = File(
        '${_resolveRepoRoot().path}/.github/workflows/ci.yml',
      );
      expect(ciFile.existsSync(), isTrue);
      final content = ciFile.readAsStringSync();

      expect(
        content,
        matches(
          RegExp(r'^permissions:\s*\n\s+contents:\s*read\b', multiLine: true),
        ),
        reason:
            'ci.yml must declare workflow-level permissions: contents: read',
      );
    });

    test(r'(Issue #420) no run: block contains ${{ interpolation and all '
        'git diff commands include --', () {
      final files = _workflowFiles();
      expect(files, isNotEmpty);

      final gitDiffLinePattern = RegExp(r'\bgit\s+diff\b.*');
      final gitDiffSeparatorPattern = RegExp(r'\bgit\s+diff\b.*\s--(?:\s|$)');

      for (final file in files) {
        final content = file.readAsStringSync();
        final runBlocks = _extractRunBlocks(content);
        expect(
          runBlocks,
          isNotEmpty,
          reason: '${file.path} should contain at least one run: block',
        );

        for (final block in runBlocks) {
          expect(
            block,
            isNot(contains(r'${{')),
            reason:
                '${file.path} contains unsafe \${{ interpolation inside a '
                'run: block:\n$block',
          );

          for (final diffMatch in gitDiffLinePattern.allMatches(block)) {
            final diffLine = diffMatch.group(0)!;
            expect(
              gitDiffSeparatorPattern.hasMatch(diffLine),
              isTrue,
              reason:
                  '${file.path} has a git diff command without "--" argument '
                  'separator: $diffLine',
            );
          }
        }
      }
    });

    test('(Issue #420) gemini-code-review.yml passes x-goog-api-key in headers '
        'and does not include ?key= in the URL', () {
      final reviewFile = File(
        '${_resolveRepoRoot().path}/.github/workflows/gemini-code-review.yml',
      );
      expect(reviewFile.existsSync(), isTrue);
      final content = reviewFile.readAsStringSync();

      expect(
        content,
        isNot(contains('?key=')),
        reason: 'API key must not be passed in the URL query string',
      );
      expect(
        content,
        contains("'x-goog-api-key': apiKey"),
        reason: 'API key must be passed via the x-goog-api-key request header',
      );
    });

    test(
      '(Issue #420) gemini-code-review.yml uses systemInstruction, untrusted '
      'boundary tags, and strips markdown/HTML image tags before posting',
      () {
        final reviewFile = File(
          '${_resolveRepoRoot().path}/.github/workflows/gemini-code-review.yml',
        );
        expect(reviewFile.existsSync(), isTrue);
        final content = reviewFile.readAsStringSync();

        expect(
          content,
          contains('systemInstruction'),
          reason: 'Static review instructions must use systemInstruction',
        );
        expect(
          content,
          contains('<untrusted_pr_title>'),
          reason: 'PR title must be wrapped in <untrusted_pr_title> tags',
        );
        expect(
          content,
          contains('<untrusted_pr_description>'),
          reason:
              'PR description must be wrapped in <untrusted_pr_description> '
              'tags',
        );
        expect(
          content,
          contains('<untrusted_pr_diff>'),
          reason: 'PR diff must be wrapped in <untrusted_pr_diff> tags',
        );
        expect(
          content,
          contains('let sanitizedReview = reviewText;'),
          reason:
              'reviewText must be copied into sanitizedReview for image '
              'sanitization before posting',
        );
        expect(
          content,
          contains('while (sanitizedReview !== prev);'),
          reason:
              'sanitizedReview must run in a fixed-point loop to strip nested '
              'or smuggled markdown/HTML image tags',
        );
        expect(
          content,
          contains('(?:img|image|picture|source)'),
          reason:
              'Sanitization must strip HTML <img>, <image>, <picture>, and '
              '<source> tags from sanitizedReview',
        );
      },
    );

    test('(Issue #457, #548) gemini-code-review.yml uses gemini-4-hydrogen and '
        'ci.yml does not pin flutter-version 3.47.9', () {
      final rootPath = _resolveRepoRoot().path;
      final reviewFile = File(
        '$rootPath/.github/workflows/gemini-code-review.yml',
      );
      final ciFile = File('$rootPath/.github/workflows/ci.yml');

      expect(reviewFile.existsSync(), isTrue);
      expect(ciFile.existsSync(), isTrue);

      final reviewContent = reviewFile.readAsStringSync();
      final ciContent = ciFile.readAsStringSync();

      expect(
        reviewContent,
        contains("const model = 'gemini-4-hydrogen';"),
        reason: 'gemini-code-review.yml must use gemini-4-hydrogen',
      );
      expect(
        reviewContent,
        isNot(contains('gemini-flash-latest')),
        reason: 'gemini-code-review.yml must not use gemini-flash-latest',
      );
      expect(
        ciContent,
        isNot(contains('flutter-version: "3.47.9"')),
        reason: 'ci.yml must not pin flutter-version: "3.47.9"',
      );
    });

    test('(Issue #473) gemini-code-review.yml loads AGENTS.md and skills from '
        'trusted base ref via git, escapes untrusted XML tags, and strips '
        'reference-style markdown images', () {
      final reviewFile = File(
        '${_resolveRepoRoot().path}/.github/workflows/gemini-code-review.yml',
      );
      expect(reviewFile.existsSync(), isTrue);
      final content = reviewFile.readAsStringSync();

      // Trusted base-ref resolution and git-based reads (no PR worktree reads)
      expect(
        content,
        contains('trustedRef'),
        reason:
            'Must resolve trustedRef for base branch/commit instruction reads',
      );
      expect(
        content,
        matches(RegExp(r"execFileSync\(\s*'git',\s*\[\s*'ls-tree'")),
        reason:
            'Must list skill files from trustedRef via execFileSync git '
            'ls-tree',
      );
      expect(
        content,
        matches(RegExp(r"execFileSync\(\s*'git',\s*\[\s*'show'")),
        reason:
            'Must read AGENTS.md and skills from trustedRef via execFileSync '
            'git show',
      );
      expect(
        content,
        isNot(contains("fs.readFileSync('AGENTS.md'")),
        reason:
            'Must not read AGENTS.md from untrusted PR worktree via '
            'fs.readFileSync',
      );
      expect(
        content,
        isNot(contains('fs.readFileSync(fullSkillPath')),
        reason: 'Must not read plugin skills from untrusted PR worktree',
      );
      expect(
        content,
        isNot(contains('fs.readFileSync(skillMd')),
        reason: 'Must not read repo skills from untrusted PR worktree',
      );

      // XML delimiter escaping for untrusted PR content
      expect(
        content,
        contains('escapeUntrustedXmlTags'),
        reason:
            'Must escape <untrusted_pr_*> / </untrusted_pr_*> tags in PR '
            'inputs',
      );
      expect(
        content,
        contains('escapeUntrustedXmlTags(prTitle)'),
        reason: 'Must escape prTitle before interpolating into userContentText',
      );
      expect(
        content,
        contains('escapeUntrustedXmlTags(prBody)'),
        reason: 'Must escape prBody before interpolating into userContentText',
      );
      expect(
        content,
        contains('escapeUntrustedXmlTags(truncatedDiff)'),
        reason:
            'Must escape truncatedDiff before interpolating into '
            'userContentText',
      );

      // Reference-style markdown image stripping in sanitizedReview
      expect(
        content,
        contains(r'!\[(?:\\[\s\S]|[^\[\]\\]|\[[^\]]*\])*\]\([^)]*\)'),
        reason: 'Must strip inline markdown images including nested/escaped',
      );
      expect(
        content,
        contains(r'!\[(?:\\[\s\S]|[^\[\]\\]|\[[^\]]*\])*\](?:\s*\[[^\]]*\])?'),
        reason: 'Must strip reference-style and shortcut markdown image tokens',
      );
      expect(
        content,
        contains(r'^[\s>]*\[[^\]]+\]:[ \t]*'),
        reason:
            'Must strip reference definitions even inside blockquotes or '
            'indented lines without consuming following lines',
      );
    });

    test('(Issue #548) gemini-code-review.yml hardens fetch timeout, '
        'fixed-point image sanitization, empty check, truncation, and '
        'createComment error handling without template literals', () {
      final reviewFile = File(
        '${_resolveRepoRoot().path}/.github/workflows/gemini-code-review.yml',
      );
      expect(reviewFile.existsSync(), isTrue);
      final content = reviewFile.readAsStringSync();

      expect(
        content,
        contains("const model = 'gemini-4-hydrogen';"),
        reason: 'Must use gemini-4-hydrogen model',
      );
      expect(
        content,
        contains('signal: AbortSignal.timeout(60000)'),
        reason: 'fetch() must enforce a 60s AbortSignal timeout',
      );

      // Verify await res.json() is inside try { ... } catch
      final tryFetchPattern = RegExp(
        r'try\s*\{(?:(?!\}\s*catch\b)[\s\S])*?await fetch\((?:(?!\}\s*catch\b)[\s\S])*?await res\.json\(\)(?:(?!\}\s*catch\b)[\s\S])*?\}\s*catch\s*\(',
      );
      expect(
        content,
        matches(tryFetchPattern),
        reason: 'await res.json() must be inside the fetch try/catch block',
      );

      // Fixed-point sanitization loop & post-sanitization empty check
      expect(
        content,
        matches(
          RegExp(
            r'do\s*\{[\s\S]*?prev\s*=\s*sanitizedReview;[\s\S]*?\}\s*while\s*\(sanitizedReview\s*!==\s*prev\);',
          ),
        ),
        reason: 'Image sanitization must iterate until fixed point',
      );
      expect(
        content,
        contains('if (!sanitizedReview || !sanitizedReview.trim())'),
        reason: 'Must bail out if review is empty after image sanitization',
      );

      // Truncation <= 65000 and createComment try/catch with core.notice
      expect(
        content,
        contains('if (commentBody.length > 65000)'),
        reason: 'Must truncate commentBody when exceeding 65000 chars',
      );
      expect(
        content,
        matches(
          RegExp(
            r'try\s*\{(?:(?!\}\s*catch\b)[\s\S])*?github\.rest\.issues\.createComment\((?:(?!\}\s*catch\b)[\s\S])*?\}\s*catch\s*\([^)]*\)\s*\{(?:(?!\btry\s*\{)[\s\S])*?core\.notice\(',
          ),
        ),
        reason:
            'createComment must be wrapped in try/catch reporting via '
            'core.notice',
      );

      // Zero JS ${...} template literals in script: | block
      final scriptIdx = content.indexOf('script: |');
      expect(scriptIdx, isNonNegative);
      final scriptBlock = content.substring(scriptIdx);
      expect(
        scriptBlock,
        isNot(matches(RegExp(r'\$\{'))),
        reason:
            r'GitHub Actions script: | block must contain zero JS ${...} '
            'template literals',
      );
    });

    test('(Issue #548) node behavioral verification of sanitizer and '
        'truncation logic extracted from gemini-code-review.yml', () {
      final reviewFile = File(
        '${_resolveRepoRoot().path}/.github/workflows/gemini-code-review.yml',
      );
      expect(reviewFile.existsSync(), isTrue);

      const nodeScript = r'''
const fs = require('fs');
const assert = require('assert');

const yml = fs.readFileSync(process.argv[1], 'utf8');

const sanitizerMatch = yml.match(
  /let sanitizedReview = reviewText;\s*let prev;\s*do \{[\s\S]*?\} while \(sanitizedReview !== prev\);/
);
assert(sanitizerMatch, 'Could not extract fixed-point sanitizer block');

const commentMatch = yml.match(
  /let commentBody = [\s\S]*?if \(commentBody\.length > 65000\) \{[\s\S]*?commentBody\.slice\(0, cut\)[\s\S]*?\n\s*\}/
);
assert(commentMatch, 'Could not extract commentBody truncation block');

const sanitize = new Function('reviewText', sanitizerMatch[0] + '\nreturn sanitizedReview;');
const buildComment = new Function('sanitizedReview', commentMatch[0] + '\nreturn commentBody;');

// 1. Smuggling bypass !<img src="x">[alt](https://evil.com)
assert.strictEqual(sanitize('!<img src="x">[alt](https://evil.com)'), '');

// 2. Nested/escaped brackets ![a [b] \]](https://evil.com)
assert.strictEqual(sanitize('![a [b] \\]](https://evil.com)'), '');

// 3. CommonMark backslash-newline hard line breaks in image alt text
assert.strictEqual(sanitize('![alt\\\nmore](https://evil.com/pixel.png)'), '');
assert.strictEqual(sanitize('![alt\\\r\nmore](https://evil.com/pixel.png)'), '');

// 4. <picture><source srcset="https://evil.com/x.png"><img src="x"></picture> and <image>
assert.strictEqual(
  sanitize('<picture><source srcset="https://evil.com/x.png"><img src="x"></picture>'),
  ''
);
assert.strictEqual(sanitize('<image src="https://evil.com/p.png">'), '');

// 5. Reference-style images and definitions
assert.strictEqual(
  sanitize('![alt][ref]\n![ref][]\n![ref]\n[ref]: https://evil.com/a.png').trim(),
  ''
);

// 6. Image-only response -> empty after .trim()
assert.strictEqual(
  sanitize('   ![x](https://evil.com/x.png)  \n  <img src="y">  ').trim(),
  ''
);

// 7. Preservation of legitimate non-image Markdown and surrounding text
const legitMarkdown = [
  '# Review Summary',
  '- Bullet item',
  'See [docs](https://example.com) for details.',
  '```dart',
  'final x = 1;',
  '```',
  '[Note]:\nNext line must remain intact.',
].join('\n');
assert.strictEqual(sanitize(legitMarkdown), legitMarkdown);
assert.strictEqual(sanitize('Before ![x](https://evil.com) After'), 'Before  After');

// 8. Boundary & truncation paths for commentBody
const prefixLen = buildComment('').length;
const exact65000 = buildComment('a'.repeat(65000 - prefixLen));
assert.strictEqual(exact65000.length, 65000);
assert(!exact65000.includes('...(truncated)'), 'Exact 65000 must not be truncated');

const longReview = 'a'.repeat(70000);
const truncated = buildComment(longReview);
assert(truncated.length <= 65000, 'Expected length <= 65000, got ' + truncated.length);
assert(truncated.endsWith('\n\n...(truncated)'), 'Expected truncation suffix');

// 9. High-surrogate boundary at cut - 1 (65000 - 17) must not leave a lone high surrogate
const suffix = '\n\n...(truncated)';
const highSurrogateIdx = 65000 - 17;
const padBeforeEmoji = 'a'.repeat(highSurrogateIdx - prefixLen);
const surrogateReview = padBeforeEmoji + '😀' + 'b'.repeat(200);
const truncatedSurrogate = buildComment(surrogateReview);
assert(truncatedSurrogate.length <= 65000, 'Expected surrogate-safe length <= 65000');
assert(truncatedSurrogate.endsWith(suffix), 'Expected truncation suffix');
const beforeSuffix = truncatedSurrogate.slice(0, truncatedSurrogate.length - suffix.length);
const lastCharCode = beforeSuffix.charCodeAt(beforeSuffix.length - 1);
assert(
  lastCharCode < 0xD800 || lastCharCode > 0xDBFF,
  'Must not end with a lone high surrogate before truncation suffix'
);
''';

      final result = Process.runSync('node', [
        '-e',
        nodeScript,
        reviewFile.path,
      ]);
      expect(
        result.exitCode,
        0,
        reason: 'Node verification failed:\n${result.stdout}\n${result.stderr}',
      );
    });

    test(
      '(Issue #562) gemini-code-review.yml Extract PR Diff uses pipefail and '
      'excludes extension/devtools/build/ with anchored awk regex',
      () {
        final reviewFile = File(
          '${_resolveRepoRoot().path}/.github/workflows/gemini-code-review.yml',
        );
        final content = reviewFile.readAsStringSync();
        final runBlocks = _extractRunBlocks(content);
        expect(runBlocks, isNotEmpty);

        final extractDiffBlock = runBlocks.first;
        expect(extractDiffBlock, contains('set -euo pipefail'));
        expect(
          extractDiffBlock,
          contains(r'(^|[ /])extension\/devtools\/build\/'),
        );
        expect(
          extractDiffBlock,
          contains("':(exclude)**/extension/devtools/build/**'"),
        );
      },
    );
  });
}
