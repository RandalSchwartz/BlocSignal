import 'package:bloc_signals_jaspr/bloc_signals_jaspr.dart';
import 'package:blocsignal_website/src/cubits/docs_cubit.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// An inline button styled as a documentation link that navigates within the
/// SPA via [DocsCubit.selectSection] without triggering a full page reload.
class const DocsSectionLink({
  required final String sectionId,
  required final String label,
  super.key,
}) extends StatelessComponent {
  @override
  Component build(BuildContext context) {
    return button(
      type: ButtonType.button,
      classes: 'docs-link',
      onClick: () {
        context.maybeRead<DocsCubit>()?.selectSection(sectionId);
      },
      [Component.text(label)],
    );
  }
}
