import 'dart:io';

import 'package:test/test.dart';

import '../tool/validate_agent_plugin.dart' as validator;

void main() {
  group('(Issue #483) requiredSkillFiles completeness', () {
    test('requires all 17 markdown skill files and agents/openai.yaml', () {
      expect(
        validator.requiredSkillFiles,
        containsAll(<String>[
          'SKILL.md',
          'agents/openai.yaml',
          'core.md',
          'decision_matrix.md',
          'devtools.md',
          'flutter.md',
          'genui.md',
          'hydration.md',
          'interoperability.md',
          'jaspr.md',
          'lint.md',
          'migration.md',
          'migration_bridge.md',
          'otel.md',
          'replay.md',
          'riverpod_migration.md',
          'scars.md',
          'testing.md',
        ]),
      );
      expect(validator.requiredSkillFiles, hasLength(18));
    });

    test('(Issue #512: NBO-8) requiredSkillFiles matches actual files on disk '
        'in plugins/bloc-signals/skills/bloc-signals/', () {
      final skillDir = Directory('plugins/bloc-signals/skills/bloc-signals');
      expect(skillDir.existsSync(), isTrue);
      final actualFiles = skillDir
          .listSync(recursive: true, followLinks: false)
          .whereType<File>()
          .where((file) => !file.path.endsWith('.DS_Store'))
          .map((file) => file.path.substring(skillDir.path.length + 1))
          .toSet();
      expect(actualFiles, equals(validator.requiredSkillFiles));
    });

    test(
      '(Issue #512: NBO-8) detects missing skill files in a temp directory',
      () {
        final root = Directory.systemTemp.createTempSync(
          'blocsignal-validator-missing-skill-',
        );
        addTearDown(() => root.deleteSync(recursive: true));

        final skillDir = Directory(
          '${root.path}/plugins/bloc-signals/skills/bloc-signals',
        )..createSync(recursive: true);
        File('${skillDir.path}/SKILL.md').writeAsStringSync(
          '---\nname: bloc-signals\ndescription: Test skill\n---\n',
        );

        final errors = validator.validateSkillBundle(root);
        expect(
          errors.any((e) => e.contains('Plugin skill is missing:')),
          isTrue,
        );
        expect(errors.any((e) => e.contains('core.md')), isTrue);
      },
    );
  });

  group('validation path filtering', () {
    test('recognizes generated directories with Windows separators', () {
      expect(
        validator.shouldSkipValidationPath(
          r'.git\objects\pack',
          separator: r'\',
        ),
        isTrue,
      );
      expect(
        validator.shouldSkipValidationPath(
          r'packages\app\.dart_tool\package_config.json',
          separator: r'\',
        ),
        isTrue,
      );
      expect(
        validator.shouldSkipValidationPath(
          r'packages\app\build\generated.md',
          separator: r'\',
        ),
        isTrue,
      );
      expect(
        validator.shouldSkipValidationPath(
          r'plugins\bloc-signals\skills\SKILL.md',
          separator: r'\',
        ),
        isFalse,
      );
    });

    test('prunes ignored directories before yielding files', () {
      final root = Directory.systemTemp.createTempSync(
        'blocsignal-validator-paths-',
      );
      addTearDown(() => root.deleteSync(recursive: true));

      File('${root.path}/README.md')
        ..createSync()
        ..writeAsStringSync('keep');
      for (final name in ['.git', '.dart_tool', 'build']) {
        final ignored = Directory('${root.path}/$name')..createSync();
        File('${ignored.path}/generated.md').writeAsStringSync('ignore');
      }

      final relativeFiles = validator
          .listValidationFiles(root)
          .map((file) => file.path.substring(root.path.length + 1))
          .toList();

      expect(relativeFiles, ['README.md']);
    });
  });

  group('UTF-8 validation reads', () {
    test('returns text for UTF-8 files', () {
      final root = Directory.systemTemp.createTempSync(
        'blocsignal-validator-text-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final file = File('${root.path}/guide.md')
        ..writeAsStringSync('BlocSignal');

      expect(validator.readUtf8ValidationText(file), 'BlocSignal');
    });

    test('skips files with invalid UTF-8', () {
      final root = Directory.systemTemp.createTempSync(
        'blocsignal-validator-binary-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final file = File('${root.path}/asset.bin')
        ..writeAsBytesSync([0xff, 0xfe, 0xfd]);

      expect(validator.readUtf8ValidationText(file), isNull);
    });

    test('does not hide file read failures', () {
      final root = Directory.systemTemp.createTempSync(
        'blocsignal-validator-missing-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final missing = File('${root.path}/missing.md');

      expect(
        () => validator.readUtf8ValidationText(missing),
        throwsA(isA<FileSystemException>()),
      );
    });
  });

  group(
    '(Issue #336: R1) SCAR-TEST-23 semantic lint test harness invariants',
    () {
      test('codifies SCAR-TEST-23 across AGENTS.md, scars.md, and lint.md', () {
        final agentsText = File('AGENTS.md').readAsStringSync();
        expect(agentsText, contains('SCAR-TEST-23'));
        expect(agentsText, contains('runLintRule'));
        expect(agentsText, contains('disposeLintTestHarness'));
        expect(agentsText, contains('AnalysisContextCollection'));

        final scarsText = File(
          'plugins/bloc-signals/skills/bloc-signals/scars.md',
        ).readAsStringSync();
        expect(scarsText, contains('SCAR-TEST-23'));
        expect(scarsText, contains('runLintRule'));
        expect(scarsText, contains('disposeLintTestHarness'));
        expect(scarsText, contains('AnalysisContextCollection'));

        final lintText = File(
          'plugins/bloc-signals/skills/bloc-signals/lint.md',
        ).readAsStringSync();
        expect(lintText, contains('SCAR-TEST-23'));
        expect(lintText, contains('runLintRule'));
        expect(lintText, contains('disposeLintTestHarness'));
        expect(lintText, contains('AnalysisContextCollection'));
      });
    },
  );

  group('(Issue #343: SCAR-DOC-18) per-PR Unreleased changelog and pubspec '
      'hygiene invariants', () {
    test('retains backfilled entries for #316, #317, and #318 above their '
        'prior release headers across Unreleased and future releases', () {
      final flutterChangelog = File('bloc_signals_flutter/CHANGELOG.md')
          .readAsStringSync();
      expect(
        flutterChangelog.trimLeft(),
        matches(
          RegExp(
            r'^#\s+Changelog\s+##\s+(Unreleased|\d+\.\d+\.\d+)|^##\s+(Unreleased|\d+\.\d+\.\d+)',
          ),
        ),
      );
      expect(
        flutterChangelog,
        contains('BlocSignalListenableExtension.toValueListenable()'),
      );
      expect(flutterChangelog, contains('(#316)'));
      expect(
        flutterChangelog.indexOf('(#316)'),
        lessThan(flutterChangelog.indexOf('## 1.3.3')),
      );

      final replayChangelog = File('bloc_signals_replay/CHANGELOG.md')
          .readAsStringSync();
      expect(
        replayChangelog.trimLeft(),
        matches(
          RegExp(
            r'^#\s+Changelog\s+##\s+(Unreleased|\d+\.\d+\.\d+)|^##\s+(Unreleased|\d+\.\d+\.\d+)',
          ),
        ),
      );
      expect(replayChangelog, contains('ReplayBlocMixin'));
      expect(replayChangelog, contains('(#317)'));
      expect(
        replayChangelog.indexOf('(#317)'),
        lessThan(replayChangelog.indexOf('## 1.1.2')),
      );

      final hydrateChangelog = File('bloc_signals_hydrate/CHANGELOG.md')
          .readAsStringSync();
      expect(
        hydrateChangelog.trimLeft(),
        matches(
          RegExp(
            r'^#\s+Changelog\s+##\s+(Unreleased|\d+\.\d+\.\d+)|^##\s+(Unreleased|\d+\.\d+\.\d+)',
          ),
        ),
      );
      expect(hydrateChangelog, contains('HydratedMixin.fromJson'));
      expect(hydrateChangelog, contains('(#318)'));
      expect(
        hydrateChangelog.indexOf('(#318)'),
        lessThan(hydrateChangelog.indexOf('## 1.0.3')),
      );
    });

    test('codifies SCAR-DOC-18 across AGENTS.md, publishing_and_scoring.md, '
        'and scars.md', () {
      final agentsText = File('AGENTS.md').readAsStringSync();
      expect(agentsText, contains('SCAR-DOC-18'));
      expect(agentsText, contains('## Unreleased'));

      final publishingText = File('doc/internals/publishing_and_scoring.md')
          .readAsStringSync();
      expect(publishingText, contains('SCAR-DOC-18'));
      expect(publishingText, contains('## Unreleased'));

      final scarsText = File(
        'plugins/bloc-signals/skills/bloc-signals/scars.md',
      ).readAsStringSync();
      expect(scarsText, contains('SCAR-DOC-18'));
      expect(scarsText, contains('## Unreleased'));
    });
  });

  group('(Issue #206: Phase 6) bloc_signals_genui_jaspr and 14-package '
      'ecosystem catalog invariants', () {
    test('#PubspecAndChangelogReady: validates bloc_signals_genui_jaspr '
        'and bloc_signals_genui_flutter metadata, versions, and example', () {
      final versionPattern = RegExp(r'^version:\s+(\S+)', multiLine: true);
      final topHeadingPattern = RegExp(
        r'^##\s+(Unreleased|\d+\.\d+\.\d+(?:\+\d+)?)',
        multiLine: true,
      );

      final jasprPubspec = File('bloc_signals_genui_jaspr/pubspec.yaml')
          .readAsStringSync();
      final jasprVersion = versionPattern.firstMatch(jasprPubspec)?.group(1);
      expect(jasprVersion, isNotNull);
      expect(jasprVersion, isNot('1.0.0'));
      expect(jasprPubspec, contains('sdk: ^3.5.0'));

      final topicsMatch = RegExp(r'topics:\n((?:\s+-\s+\S+\n)+)')
          .firstMatch(jasprPubspec);
      expect(topicsMatch, isNotNull);
      final topics = RegExp(r'-\s+(\S+)')
          .allMatches(topicsMatch!.group(1)!)
          .map((m) => m.group(1)!)
          .toList();
      expect(topics.length, lessThanOrEqualTo(5));
      expect(topics, ['bloc', 'signals', 'genui', 'a2ui', 'jaspr']);

      final jasprChangelog = File('bloc_signals_genui_jaspr/CHANGELOG.md')
          .readAsStringSync();
      expect(jasprChangelog, contains('## 1.0.0'));
      final topJasprHeading = topHeadingPattern
          .firstMatch(jasprChangelog)
          ?.group(1)
          ?.trim();
      if (topJasprHeading != 'Unreleased') {
        expect(topJasprHeading, jasprVersion);
      }

      final jasprExample = File(
        'bloc_signals_genui_jaspr/example/example.dart',
      );
      expect(jasprExample.existsSync(), isTrue);
      expect(jasprExample.readAsStringSync().trim(), isNotEmpty);

      final flutterPubspec = File('bloc_signals_genui_flutter/pubspec.yaml')
          .readAsStringSync();
      final flutterVersion = versionPattern
          .firstMatch(flutterPubspec)
          ?.group(1);
      expect(flutterVersion, isNotNull);
      expect(flutterVersion, isNot('1.0.0'));

      final flutterChangelog = File('bloc_signals_genui_flutter/CHANGELOG.md')
          .readAsStringSync();
      expect(flutterChangelog, contains('## 1.1.0'));
      final topFlutterHeading = topHeadingPattern
          .firstMatch(flutterChangelog)
          ?.group(1)
          ?.trim();
      if (topFlutterHeading != 'Unreleased') {
        expect(topFlutterHeading, flutterVersion);
      }
    });

    test('#EcosystemCatalogsSynchronized: verifies 14-package catalog '
        'synchronization across READMEs, docs, website, and skills', () {
      final rootReadme = File('README.md').readAsStringSync();
      expect(rootReadme, contains('14 published packages'));
      expect(rootReadme, contains('bloc_signals_genui_jaspr'));

      const packageDirs = [
        'bloc_signals',
        'bloc_signals_flutter',
        'bloc_signals_bloc',
        'bloc_signals_riverpod',
        'bloc_signals_jaspr',
        'bloc_signals_hydrate',
        'bloc_signals_replay',
        'bloc_signals_otel',
        'bloc_signals_devtools',
        'bloc_signals_test',
        'bloc_signals_lint',
        'bloc_signals_genui',
        'bloc_signals_genui_flutter',
        'bloc_signals_genui_jaspr',
      ];
      for (final pkg in packageDirs) {
        final readme = File('$pkg/README.md').readAsStringSync();
        expect(
          readme,
          contains('14 modular packages'),
          reason: '$pkg/README.md must mention 14 modular packages',
        );
        expect(
          readme,
          contains('bloc_signals_genui_jaspr'),
          reason: '$pkg/README.md must list bloc_signals_genui_jaspr',
        );
      }

      final publishingDoc = File('doc/internals/publishing_and_scoring.md')
          .readAsStringSync();
      expect(publishingDoc, contains('14 published packages'));
      expect(publishingDoc, contains('14. `bloc_signals_genui_jaspr`'));

      final versionPattern = RegExp(r'^version:\s+(\S+)', multiLine: true);
      final jasprVersion = versionPattern
          .firstMatch(
            File('bloc_signals_genui_jaspr/pubspec.yaml').readAsStringSync(),
          )!
          .group(1)!
          .split('+')
          .first;
      final flutterVersion = versionPattern
          .firstMatch(
            File('bloc_signals_genui_flutter/pubspec.yaml').readAsStringSync(),
          )!
          .group(1)!
          .split('+')
          .first;

      final catalogText = File(
        'website/lib/src/components/package_catalog.dart',
      ).readAsStringSync();
      expect(catalogText, contains("name: 'bloc_signals_genui_jaspr'"));
      expect(
        catalogText,
        contains(
          "name: 'bloc_signals_genui_jaspr',\n    version: '$jasprVersion',",
        ),
      );
      expect(
        catalogText,
        contains(
          "name: 'bloc_signals_genui_flutter',\n"
          "    version: '$flutterVersion',",
        ),
      );

      final installDoc = File(
        'website/lib/src/components/docs/pages/docs_installation.dart',
      ).readAsStringSync();
      expect(installDoc, contains('bloc_signals_genui_jaspr'));

      final genuiSkill = File(
        'plugins/bloc-signals/skills/bloc-signals/genui.md',
      ).readAsStringSync();
      final h1Line = genuiSkill.split('\n').first;
      expect(h1Line, contains('bloc_signals_genui_jaspr'));
      expect(
        genuiSkill,
        contains('https://img.shields.io/pub/v/bloc_signals_genui_jaspr.svg'),
      );
      expect(
        genuiSkill,
        contains('https://img.shields.io/pub/points/bloc_signals_genui_jaspr'),
      );
    });
  });

  group('(Issue #550: Skills Hygiene) validateAgentSkills and '
      'validateSkillsLock', () {
    test('(Issue #550: validateAgentSkills) fails on leaked /Users/ and '
        r'C:\Users\ paths in .agents/skills/', () {
      final root = Directory.systemTemp.createTempSync(
        'blocsignal-validator-agent-leaks-',
      );
      addTearDown(() => root.deleteSync(recursive: true));

      final skillDir = Directory('${root.path}/.agents/skills/valid-skill')
        ..createSync(recursive: true);
      File('${skillDir.path}/SKILL.md')
          .writeAsStringSync('See /Users/rodydavis/project/docs for details.');

      final winDir = Directory('${root.path}/.agents/skills/win-skill')
        ..createSync(recursive: true);
      File('${winDir.path}/SKILL.md')
          .writeAsStringSync(r'See C:\Users\dev\project\docs for details.');

      final errors = validator.validateAgentSkills(root);
      expect(errors.any((e) => e.contains('valid-skill/SKILL.md')), isTrue);
      expect(errors.any((e) => e.contains('win-skill/SKILL.md')), isTrue);
    });

    test('(Issue #550: validateAgentSkills) fails on symlinks in '
        '.agents/skills/', () {
      final root = Directory.systemTemp.createTempSync(
        'blocsignal-validator-agent-symlink-',
      );
      addTearDown(() => root.deleteSync(recursive: true));

      final targetFile = File('${root.path}/outside.md')
        ..writeAsStringSync('outside');
      final skillDir = Directory('${root.path}/.agents/skills/linked-skill')
        ..createSync(recursive: true);
      Link('${skillDir.path}/SKILL.md').createSync(targetFile.path);

      final errors = validator.validateAgentSkills(root);
      expect(errors.any((e) => e.toLowerCase().contains('symlink')), isTrue);
    });

    test('(Issue #550: validateAgentSkills) fails on banned upstream '
        'skill directories and bare signals.md', () {
      final root = Directory.systemTemp.createTempSync(
        'blocsignal-validator-banned-skills-',
      );
      addTearDown(() => root.deleteSync(recursive: true));

      const bannedDirs = [
        'update-docs-workflow',
        'increase-coverage',
        'update-examples-dependencies',
        'update-preact',
        'signals_hooks',
      ];
      for (final dir in bannedDirs) {
        Directory('${root.path}/.agents/skills/$dir')
            .createSync(recursive: true);
      }
      File('${root.path}/.agents/skills/signals.md')
        ..createSync(recursive: true)
        ..writeAsStringSync('# SignalModel');

      final errors = validator.validateAgentSkills(root);
      for (final dir in bannedDirs) {
        expect(
          errors.any((e) => e.contains(dir)),
          isTrue,
          reason: 'Expected error for banned directory $dir',
        );
      }
      expect(
        errors.any((e) => e.contains('signals.md')),
        isTrue,
        reason: 'Expected error for bare signals.md',
      );
    });

    test('(Issue #550: validateAgentSkills) fails on unexpected top-level '
        'entries under .agents/', () {
      final root = Directory.systemTemp.createTempSync(
        'blocsignal-validator-unexpected-agents-',
      );
      addTearDown(() => root.deleteSync(recursive: true));

      File('${root.path}/.agents/rogue/file.txt')
        ..createSync(recursive: true)
        ..writeAsStringSync('poison');

      final errors = validator.validateAgentSkills(root);
      expect(errors.any((e) => e.contains('.agents/rogue')), isTrue);
    });

    test('(Issue #550: validateSkillsLock) fails on missing skillPath targets '
        'and broken skills/ prefixes', () {
      final root = Directory.systemTemp.createTempSync(
        'blocsignal-validator-lock-fail-',
      );
      addTearDown(() => root.deleteSync(recursive: true));

      File('${root.path}/skills-lock.json').writeAsStringSync('''
{
  "version": 1,
  "skills": {
    "kaisel": {
      "source": "Mastersam07/kaisel",
      "sourceType": "github",
      "skillPath": "skills/kaisel/SKILL.md",
      "computedHash": "abc"
    },
    "missing-skill": {
      "source": "rodydavis/signals.dart",
      "sourceType": "github",
      "skillPath": ".agents/skills/missing-skill/SKILL.md",
      "computedHash": "def"
    }
  }
}
''');

      final errors = validator.validateSkillsLock(root);
      expect(errors.any((e) => e.contains('kaisel')), isTrue);
      expect(errors.any((e) => e.contains('missing-skill')), isTrue);
    });

    test('(Issue #550: validateSkillsLock) passes when all skillPaths exist '
        'under .agents/skills/', () {
      final root = Directory.systemTemp.createTempSync(
        'blocsignal-validator-lock-pass-',
      );
      addTearDown(() => root.deleteSync(recursive: true));

      File('${root.path}/.agents/skills/signals-dart/SKILL.md')
        ..createSync(recursive: true)
        ..writeAsStringSync('# Signals Dart');
      File('${root.path}/skills-lock.json').writeAsStringSync('''
{
  "version": 1,
  "skills": {
    "signals-dart": {
      "source": "rodydavis/signals.dart",
      "sourceType": "github",
      "skillPath": ".agents/skills/signals-dart/SKILL.md",
      "computedHash": "abc"
    }
  }
}
''');

      expect(validator.validateSkillsLock(root), isEmpty);
    });

    test('(Issue #550: Real Repository) validateAgentSkills and '
        'validateSkillsLock pass on Directory.current', () {
      expect(validator.validateAgentSkills(Directory.current), isEmpty);
      expect(validator.validateSkillsLock(Directory.current), isEmpty);
    });

    test('(Issue #550: BLOCKER-3/4) validateAgentSkills detects symlinked '
        '.agents/skills without traversing into target', () {
      final root = Directory.systemTemp.createTempSync(
        'blocsignal-validator-skills-symlink-',
      );
      addTearDown(() => root.deleteSync(recursive: true));

      final outsideSkills = Directory('${root.path}/outside_skills')
        ..createSync(recursive: true);
      File('${outsideSkills.path}/leak/SKILL.md')
        ..createSync(recursive: true)
        ..writeAsStringSync('See /Users/someone/secret for details.');
      Directory('${root.path}/.agents').createSync(recursive: true);
      Link('${root.path}/.agents/skills').createSync(outsideSkills.path);

      final errors = validator.validateAgentSkills(root);
      expect(
        errors.any(
          (e) => e.contains('.agents/skills') && e.contains('symlink'),
        ),
        isTrue,
      );
      expect(errors.any((e) => e.contains('machine-specific path')), isFalse);
    });

    test('(Issue #550: NBO-3/BLOCKER-4) validateAgentSkills scans '
        '.agents/plugins/ for symlinks, path leaks, and unexpected files', () {
      final root = Directory.systemTemp.createTempSync(
        'blocsignal-validator-plugins-',
      );
      addTearDown(() => root.deleteSync(recursive: true));

      final pluginsDir = Directory('${root.path}/.agents/plugins')
        ..createSync(recursive: true);
      File('${pluginsDir.path}/marketplace.json')
          .writeAsStringSync('{"path": "/Users/dev/local"}');
      File('${pluginsDir.path}/unexpected.txt').writeAsStringSync('rogue');
      final outside = File('${root.path}/outside.json')
        ..writeAsStringSync('{}');
      Link('${pluginsDir.path}/linked.json').createSync(outside.path);

      final errors = validator.validateAgentSkills(root);
      expect(
        errors.any((e) => e.contains('.agents/plugins/linked.json')),
        isTrue,
      );
      expect(
        errors.any((e) => e.contains('.agents/plugins/unexpected.txt')),
        isTrue,
      );
      expect(
        errors.any(
          (e) =>
              e.contains('.agents/plugins/marketplace.json') &&
              e.contains('machine-specific path'),
        ),
        isTrue,
      );
    });

    test('(Issue #550: BLOCKER-3/4) validateAgentSkills checks tracked files '
        'in both git init repo and git worktree (.git pointer file)', () {
      final parent = Directory.systemTemp.createTempSync(
        'blocsignal-validator-git-worktree-',
      );
      addTearDown(() => parent.deleteSync(recursive: true));

      final repoDir = Directory('${parent.path}/repo')..createSync();
      void runGit(Directory dir, List<String> args) {
        final result = Process.runSync('git', args, workingDirectory: dir.path);
        expect(
          result.exitCode,
          0,
          reason: 'git ${args.join(' ')} failed: ${result.stderr}',
        );
      }

      runGit(repoDir, ['init']);
      runGit(repoDir, ['config', 'user.email', 'test@example.com']);
      runGit(repoDir, ['config', 'user.name', 'Test User']);

      File('${repoDir.path}/README.md').writeAsStringSync('# Test');
      File('${repoDir.path}/.agents/rogue.txt')
        ..createSync(recursive: true)
        ..writeAsStringSync('rogue');
      File('${repoDir.path}/.agents/skills/update-preact/SKILL.md')
        ..createSync(recursive: true)
        ..writeAsStringSync('# Banned');
      File('${repoDir.path}/.agents/plugins/marketplace.json')
        ..createSync(recursive: true)
        ..writeAsStringSync('{}');

      runGit(repoDir, ['add', '-A']);
      runGit(repoDir, ['commit', '-m', 'init']);

      final repoErrors = validator.validateAgentSkills(repoDir);
      expect(
        repoErrors.any(
          (e) => e.contains(
            'Unexpected tracked file under .agents/: .agents/rogue.txt',
          ),
        ),
        isTrue,
      );
      expect(
        repoErrors.any(
          (e) => e.contains(
            'Banned upstream skill is tracked in git: '
            '.agents/skills/update-preact/SKILL.md',
          ),
        ),
        isTrue,
      );

      final worktreeDir = Directory('${parent.path}/worktree');
      runGit(repoDir, ['worktree', 'add', '-b', 'wt-branch', worktreeDir.path]);
      expect(File('${worktreeDir.path}/.git').existsSync(), isTrue);

      final worktreeErrors = validator.validateAgentSkills(worktreeDir);
      expect(
        worktreeErrors.any(
          (e) => e.contains(
            'Unexpected tracked file under .agents/: .agents/rogue.txt',
          ),
        ),
        isTrue,
      );
      expect(
        worktreeErrors.any(
          (e) => e.contains(
            'Banned upstream skill is tracked in git: '
            '.agents/skills/update-preact/SKILL.md',
          ),
        ),
        isTrue,
      );
    });

    test('(Issue #550: BLOCKER-5) validateSkillsLock rejects all invalid '
        'formats, versions, paths, and symlink targets', () {
      final missingRoot = Directory.systemTemp.createTempSync(
        'blocsignal-validator-lock-missing-',
      );
      addTearDown(() => missingRoot.deleteSync(recursive: true));
      expect(
        validator.validateSkillsLock(missingRoot),
        contains('Missing skills-lock.json.'),
      );

      final invalidJsonRoot = Directory.systemTemp.createTempSync(
        'blocsignal-validator-lock-json-',
      );
      addTearDown(() => invalidJsonRoot.deleteSync(recursive: true));
      File('${invalidJsonRoot.path}/skills-lock.json')
          .writeAsStringSync('{bad');
      expect(
        validator
            .validateSkillsLock(invalidJsonRoot)
            .any((e) => e.contains('not valid JSON')),
        isTrue,
      );

      final nonObjectRoot = Directory.systemTemp.createTempSync(
        'blocsignal-validator-lock-array-',
      );
      addTearDown(() => nonObjectRoot.deleteSync(recursive: true));
      File('${nonObjectRoot.path}/skills-lock.json').writeAsStringSync('[]');
      expect(
        validator
            .validateSkillsLock(nonObjectRoot)
            .any((e) => e.contains('must contain a JSON object')),
        isTrue,
      );

      final badVersionRoot = Directory.systemTemp.createTempSync(
        'blocsignal-validator-lock-version-',
      );
      addTearDown(() => badVersionRoot.deleteSync(recursive: true));
      File('${badVersionRoot.path}/skills-lock.json')
          .writeAsStringSync('{"version": 2, "skills": {}}');
      expect(
        validator
            .validateSkillsLock(badVersionRoot)
            .any((e) => e.contains('version')),
        isTrue,
      );

      final nonObjectSkillsRoot = Directory.systemTemp.createTempSync(
        'blocsignal-validator-lock-skills-type-',
      );
      addTearDown(() => nonObjectSkillsRoot.deleteSync(recursive: true));
      File('${nonObjectSkillsRoot.path}/skills-lock.json')
          .writeAsStringSync('{"version": 1, "skills": []}');
      expect(
        validator
            .validateSkillsLock(nonObjectSkillsRoot)
            .any((e) => e.contains('must contain a skills object')),
        isTrue,
      );

      final entriesRoot = Directory.systemTemp.createTempSync(
        'blocsignal-validator-lock-entries-',
      );
      addTearDown(() => entriesRoot.deleteSync(recursive: true));
      final outsideSkill = File('${entriesRoot.path}/outside.md')
        ..writeAsStringSync('# Outside');
      Directory('${entriesRoot.path}/.agents/skills/symlink-skill')
          .createSync(recursive: true);
      Link('${entriesRoot.path}/.agents/skills/symlink-skill/SKILL.md')
          .createSync(outsideSkill.path);

      File('${entriesRoot.path}/skills-lock.json').writeAsStringSync(r'''
{
  "version": 1,
  "skills": {
    "not-an-object": "bad",
    "empty-path": { "skillPath": "   " },
    "traversal": { "skillPath": ".agents/skills/../evil/SKILL.md" },
    "backslash": { "skillPath": ".agents/skills\\foo\\SKILL.md" },
    "wrong-suffix": { "skillPath": ".agents/skills/foo/README.md" },
    "symlink-skill": { "skillPath": ".agents/skills/symlink-skill/SKILL.md" }
  }
}
''');

      final errors = validator.validateSkillsLock(entriesRoot);
      expect(errors.any((e) => e.contains('not-an-object')), isTrue);
      expect(errors.any((e) => e.contains('empty-path')), isTrue);
      expect(errors.any((e) => e.contains('traversal')), isTrue);
      expect(errors.any((e) => e.contains('backslash')), isTrue);
      expect(errors.any((e) => e.contains('wrong-suffix')), isTrue);
      expect(errors.any((e) => e.contains('symlink-skill')), isTrue);
    });
  });
}
