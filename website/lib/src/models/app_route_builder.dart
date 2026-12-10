import 'package:blocsignal_website/src/models/app_route.dart';
import 'package:blocsignal_website/src/pages/docs_page.dart';
import 'package:blocsignal_website/src/pages/home_page.dart';
import 'package:blocsignal_website/src/pages/minesweeper_page.dart';
import 'package:blocsignal_website/src/pages/playground_page.dart';
import 'package:blocsignal_website/src/pages/ported_examples_page.dart';
import 'package:blocsignal_website/src/pages/publications_page.dart';
import 'package:blocsignal_website/src/pages/showcase_page.dart';
import 'package:jaspr/jaspr.dart';

/// UI page builder mapping for [AppRoute].
extension AppRouteBuilder on AppRoute {
  /// Returns the Jaspr page [Component] constructor for this route.
  Component Function() get builder => switch (this) {
    AppRoute.home => HomePage.new,
    AppRoute.docs => DocsPage.new,
    AppRoute.showcase => ShowcasePage.new,
    AppRoute.portedExamples => PortedExamplesPage.new,
    AppRoute.minesweeper => MinesweeperPage.new,
    AppRoute.publications => PublicationsPage.new,
    AppRoute.playground => PlaygroundPage.new,
  };
}
