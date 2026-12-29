@TestOn('browser')
library;

import 'package:blocsignal_website/src/components/package_catalog.dart';
import 'package:jaspr/client.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

Future<void> _pumpFrame() async {
  await Future<void>.microtask(() {});
  await Future<void>.delayed(Duration.zero);
}

void main() {
  group('(Issue #619) PackageCatalog DartPad links', () {
    late web.HTMLDivElement mountHost;
    var mountIndex = 0;

    setUp(() {
      mountIndex++;
      mountHost = web.HTMLDivElement()..id = 'package-catalog-test-$mountIndex';
      web.document.body!.appendChild(mountHost);
    });

    tearDown(() {
      mountHost.remove();
    });

    test(
      'renders Try in DartPad links only for the 10 runnable packages',
      () async {
        runApp(const PackageCatalog(), attachTo: '#${mountHost.id}');
        await _pumpFrame();

        const expectedEntrypoints = <String, String>{
          'bloc_signals': 'example/bloc_signals_example.dart',
          'bloc_signals_otel': 'example/bloc_signals_otel_example.dart',
          'bloc_signals_flutter': 'example/lib/main.dart',
          'bloc_signals_bloc': 'example/example.dart',
          'bloc_signals_riverpod': 'example/example.dart',
          'bloc_signals_hydrate': 'example/example.dart',
          'bloc_signals_replay': 'example/example.dart',
          'bloc_signals_devtools': 'example/example.dart',
          'bloc_signals_genui': 'example/example.dart',
          'bloc_signals_genui_flutter': 'example/example.dart',
        };

        const excludedPackages = <String>[
          'bloc_signals_jaspr',
          'bloc_signals_genui_jaspr',
          'bloc_signals_lint',
          'bloc_signals_test',
        ];

        final links = mountHost.querySelectorAll('a.dartpad-link');
        expect(links.length, equals(expectedEntrypoints.length));

        final actualByPackage = <String, String>{};
        for (var i = 0; i < links.length; i++) {
          final anchor = links.item(i)! as web.HTMLAnchorElement;
          expect(anchor.getAttribute('rel'), equals('noopener noreferrer'));
          expect(anchor.getAttribute('target'), equals('_blank'));
          expect(anchor.textContent, equals('Try in DartPad ↗'));

          final uri = Uri.parse(anchor.getAttribute('href')!);
          expect(uri.host, equals('preview.dartpad.dev'));
          final pkg = uri.queryParameters['package']!;
          final file = uri.queryParameters['file']!;
          actualByPackage[pkg] = file;
        }

        expect(actualByPackage, equals(expectedEntrypoints));

        for (final pkg in excludedPackages) {
          expect(actualByPackage.containsKey(pkg), isFalse);
        }
      },
    );
  });
}
