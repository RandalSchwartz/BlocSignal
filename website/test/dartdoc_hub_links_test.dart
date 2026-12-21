@TestOn('browser')
library;

import 'package:bloc_signals_jaspr/bloc_signals_jaspr.dart';
import 'package:blocsignal_website/src/components/docs/docs_sidebar.dart';
import 'package:blocsignal_website/src/components/footer.dart';
import 'package:blocsignal_website/src/cubits/docs_cubit.dart';
import 'package:jaspr/client.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

const _dartdocHubUrl = 'https://randalschwartz.github.io/BlocSignal/';

Future<void> _pumpFrame() async {
  await Future<void>.microtask(() {});
  await Future<void>.delayed(Duration.zero);
}

void main() {
  group('(Issue #612) Unified Dartdoc Hub Links', () {
    late web.HTMLDivElement mountHost;
    var mountIndex = 0;

    setUp(() {
      mountIndex++;
      mountHost = web.HTMLDivElement()
        ..id = 'dartdoc-hub-links-test-$mountIndex';
      web.document.body!.appendChild(mountHost);
    });

    tearDown(() {
      mountHost.remove();
    });

    test('Footer renders an API Docs anchor pointing to the Dartdoc hub with safe target attributes', () async {
      runApp(const Footer(), attachTo: '#${mountHost.id}');
      await _pumpFrame();

      final anchors = mountHost.querySelectorAll('a[href="$_dartdocHubUrl"]');
      expect(anchors.length, equals(1));
      final anchor = anchors.item(0)! as web.HTMLAnchorElement;
      expect(anchor.textContent, contains('API Docs (main)'));
      expect(anchor.getAttribute('target'), equals('_blank'));
      expect(anchor.getAttribute('rel'), equals('noopener noreferrer'));
    });

    test('DocsSidebar renders an API Docs anchor pointing to the Dartdoc hub with safe target attributes', () async {
      final cubit = DocsCubit(initialSectionId: 'overview');
      addTearDown(cubit.close);

      runApp(
        BlocSignalProvider<DocsCubit>.value(
          value: cubit,
          child: const DocsSidebar(),
        ),
        attachTo: '#${mountHost.id}',
      );
      await _pumpFrame();

      final anchors = mountHost.querySelectorAll('a[href="$_dartdocHubUrl"]');
      expect(anchors.length, equals(1));
      final anchor = anchors.item(0)! as web.HTMLAnchorElement;
      expect(anchor.textContent, contains('API Docs (main)'));
      expect(anchor.getAttribute('target'), equals('_blank'));
      expect(anchor.getAttribute('rel'), equals('noopener noreferrer'));
    });
  });
}
