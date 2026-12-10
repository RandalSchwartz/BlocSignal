import 'package:blocsignal_website/src/components/architecture_section.dart';
import 'package:blocsignal_website/src/components/footer.dart';
import 'package:blocsignal_website/src/components/hero.dart';
import 'package:blocsignal_website/src/components/live_visualizer.dart';
import 'package:blocsignal_website/src/components/navbar.dart';
import 'package:blocsignal_website/src/components/package_catalog.dart';
import 'package:blocsignal_website/src/models/app_route.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

class const HomePage({super.key}) extends StatelessComponent {
  @override
  Component build(BuildContext context) {
    return const div(classes: 'app-root', [
      Navbar(currentRoute: AppRoute.home),
      main_([
        HeroBanner(),
        LiveVisualizer(),
        ArchitectureSection(),
        PackageCatalog(),
      ]),
      Footer(),
    ]);
  }
}
