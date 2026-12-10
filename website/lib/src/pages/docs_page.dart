import 'package:bloc_signals_jaspr/bloc_signals_jaspr.dart';
import 'package:blocsignal_website/src/components/docs/docs_content.dart';
import 'package:blocsignal_website/src/components/docs/docs_sidebar.dart';
import 'package:blocsignal_website/src/components/footer.dart';
import 'package:blocsignal_website/src/components/navbar.dart';
import 'package:blocsignal_website/src/cubits/docs_cubit.dart';
import 'package:blocsignal_website/src/models/app_route.dart';
import 'package:blocsignal_website/src/models/docs_models.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// The top-level documentation hub page.
class const DocsPage({super.key}) extends StatelessComponent {
  @override
  Component build(BuildContext context) {
    return div(classes: 'app-root docs-page-root', [
      const Navbar(currentRoute: AppRoute.docs),
      BlocSignalProvider<DocsCubit>(
        create: (_) => DocsCubit(),
        child: const _DocsLayout(),
      ),
      const Footer(),
    ]);
  }
}

class const _DocsLayout() extends StatelessComponent {
  @override
  Component build(BuildContext context) {
    return BlocSignalBuilder<DocsCubit, DocsState>(
      builder: (context, state) {
        final cubit = context.read<DocsCubit>();

        return div(classes: 'docs-wrapper', [
          // Mobile Drawer Backdrop
          if (state.isMobileDrawerOpen)
            div(
              classes: 'docs-drawer-backdrop',
              events: {'click': (_) => cubit.closeMobileDrawer()},
              const [],
            ),

          div(classes: 'container docs-shell', [
            // Left Navigation Sidebar
            div(
              classes:
                  'docs-sidebar-wrapper ${state.isMobileDrawerOpen ? "open" : ""}',
              const [DocsSidebar()],
            ),

            // Center Content + Right TOC
            const DocsContent(),
          ]),
        ]);
      },
    );
  }
}
