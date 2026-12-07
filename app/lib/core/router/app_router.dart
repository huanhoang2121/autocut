// go_router configuration: Home -> Editor -> Export.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/editor/presentation/editor_screen.dart';
import '../../features/export/presentation/export_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../engine/engine_api.dart';

abstract final class AppRoutes {
  static const home = '/';
  static String editor(String projectId, {ProjectAspect? aspect}) =>
      '/editor/${Uri.encodeComponent(projectId)}'
      '${aspect == null ? '' : '?aspect=${Uri.encodeQueryComponent(aspect.wire)}'}';
  static String export(String projectId) =>
      '/editor/${Uri.encodeComponent(projectId)}/export';
}

GoRouter buildAppRouter({String initialLocation = AppRoutes.home}) => GoRouter(
  initialLocation: initialLocation,
  routes: [
    GoRoute(
      path: '/',
      name: 'home',
      builder: (context, state) => const HomeScreen(),
      routes: [
        GoRoute(
          path: 'editor/:projectId',
          name: 'editor',
          builder: (context, state) => EditorScreen(
            projectId: state.pathParameters['projectId']!,
            aspect:
                ProjectAspect.tryParse(state.uri.queryParameters['aspect']) ??
                ProjectAspect.portrait,
          ),
          routes: [
            GoRoute(
              path: 'export',
              name: 'export',
              // Export is a modal over the editor (export.html), shown as
              // a dialog page so it keeps its own URL.
              pageBuilder: (context, state) => DialogPage(
                child: ExportScreen(
                  projectId: state.pathParameters['projectId']!,
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  ],
);

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = buildAppRouter();
  ref.onDispose(router.dispose);
  return router;
});

/// A page that shows its child as a modal dialog over the previous route.
class DialogPage<T> extends Page<T> {
  const DialogPage({required this.child, super.key});

  final Widget child;

  @override
  Route<T> createRoute(BuildContext context) => DialogRoute<T>(
    context: context,
    settings: this,
    barrierDismissible: true,
    builder: (_) => child,
  );
}
