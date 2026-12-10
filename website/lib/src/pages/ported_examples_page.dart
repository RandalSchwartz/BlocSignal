import 'package:blocsignal_website/src/components/footer.dart';
import 'package:blocsignal_website/src/components/navbar.dart';
import 'package:blocsignal_website/src/components/ported_examples_section.dart';
import 'package:blocsignal_website/src/models/app_route.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

class const PortedExamplesPage({super.key}) extends StatelessComponent {
  @override
  Component build(BuildContext context) {
    return const div(classes: 'app-root', [
      Navbar(currentRoute: AppRoute.portedExamples),
      main_([PortedExamplesSection()]),
      Footer(),
    ]);
  }
}
