import 'package:blocsignal_website/src/components/examples_section.dart';
import 'package:blocsignal_website/src/components/footer.dart';
import 'package:blocsignal_website/src/components/navbar.dart';
import 'package:blocsignal_website/src/models/app_route.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

class const ShowcasePage({super.key}) extends StatelessComponent {
  @override
  Component build(BuildContext context) {
    return const div(classes: 'app-root', [
      Navbar(currentRoute: AppRoute.showcase),
      main_([ExamplesSection()]),
      Footer(),
    ]);
  }
}
