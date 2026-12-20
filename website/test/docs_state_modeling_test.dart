import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:blocsignal_website/src/components/docs/docs_code_block.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_state_modeling.dart';
import 'package:blocsignal_website/src/models/docs_registry.dart';
import 'package:jaspr/jaspr.dart';
import 'package:test/test.dart';

void _walkTree(
  Component component, {
  void Function(Component)? onComponent,
  void Function(DomComponent)? onDom,
}) {
  onComponent?.call(component);
  if (component is DocsCodeBlock) {
    return;
  }
  if (component is StatelessComponent) {
    final element = component.createElement();
    // Calling build() directly on StatelessComponent in unit test.
    // ignore: invalid_use_of_protected_member
    final built = component.build(element);
    _walkTree(built, onComponent: onComponent, onDom: onDom);
  } else if (component is DomComponent) {
    onDom?.call(component);
    final children = component.children;
    if (children != null) {
      for (final child in children) {
        _walkTree(child, onComponent: onComponent, onDom: onDom);
      }
    }
  }
}

void main() {
  group('(Issue #182) DocsStateModelingPage FSM & Pure Reducers', () {
    test('DocsRegistry resolves state-modeling with Finite State Machines & '
        'Pure Reducers heading', () {
      final section = DocsRegistry.resolveSection('state-modeling');
      expect(section.id, equals('state-modeling'));

      final fsmHeadings = section.headings.where(
        (heading) => heading.anchor == 'finite-state-machines',
      );
      expect(fsmHeadings, hasLength(1));
      expect(
        fsmHeadings.single.title,
        equals('Finite State Machines & Pure Reducers'),
      );
    });

    test(
      'renders all heading anchors and a single finite-state-machines section '
      'with a dual game_bloc.dart DocsCodeBlock that parses cleanly',
      () {
        final sectionIds = <String>{};
        final fsmSections = <DomComponent>[];
        _walkTree(
          const DocsStateModelingPage(),
          onDom: (dom) {
            final id = dom.id;
            if (dom.tag == 'section' && id != null) {
              sectionIds.add(id);
              if (id == 'finite-state-machines') {
                fsmSections.add(dom);
              }
            }
          },
        );

        for (final heading in DocsStateModelingPage.headings) {
          expect(
            sectionIds,
            contains(heading.anchor),
            reason:
                'DocsStateModelingPage must render a section with '
                'id: "${heading.anchor}".',
          );
        }

        expect(
          fsmSections,
          hasLength(1),
          reason:
              'DocsStateModelingPage must render exactly one section with '
              'id: "finite-state-machines".',
        );

        final blocks = <DocsCodeBlock>[];
        _walkTree(
          fsmSections.single,
          onComponent: (component) {
            if (component is DocsCodeBlock) {
              blocks.add(component);
            }
          },
        );

        expect(blocks, hasLength(1));
        final fsmBlock = blocks.single;
        expect(fsmBlock.filename, equals('game_bloc.dart'));
        expect(fsmBlock.dart313Code, isNotNull);
        expect(fsmBlock.dart35Code, isNotNull);

        for (final (label, code) in [
          ('dart313Code', fsmBlock.dart313Code!),
          ('dart35Code', fsmBlock.dart35Code!),
        ]) {
          expect(code, contains('switch ((state, event))'));
          expect(code, contains('GameBloc'));

          final result = parseString(content: code, throwIfDiagnostics: false);
          expect(
            result.errors,
            isEmpty,
            reason: '$label failed to parse:\n${result.errors.join('\n')}',
          );
        }
      },
    );
  });
}
