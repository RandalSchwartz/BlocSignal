import 'package:bloc_signals_jaspr/bloc_signals_jaspr.dart';
import 'package:blocsignal_website/src/cubits/navigation_cubit.dart';
import 'package:blocsignal_website/src/models/app_route.dart';
import 'package:blocsignal_website/src/models/app_route_builder.dart';
import 'package:jaspr/jaspr.dart';

class const App({super.key}) extends StatelessComponent {
  @override
  Component build(BuildContext context) {
    return BlocSignalProvider<NavigationCubit>(
      create: (_) => NavigationCubit(),
      child: const _AppRouter(),
    );
  }
}

class const _AppRouter() extends StatelessComponent {
  @override
  Component build(BuildContext context) {
    return BlocSignalBuilder<NavigationCubit, AppRoute>(
      builder: (context, currentRoute) => currentRoute.builder(),
    );
  }
}
