// go_router configuration: Home -> Editor -> Export.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/editor/presentation/editor_screen.dart';
import '../../features/export/presentation/export_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/music/domain/music_log.dart';
import '../../features/music/presentation/music_log_screen.dart';
import '../../features/talkshow/presentation/review_screen.dart';
import '../../features/talkshow/presentation/talkshow_screen.dart';
import '../../features/thumbnail/presentation/thumbnail_screen.dart';

abstract final class AppRoutes {
  static const home = '/';

  /// The list of banned songs and sources (F-058); pushed over what is open,
  /// with the record to begin with as `extra`.
  static const musicLog = '/music-log';

  /// Automatic talkshow (F-063): the lives, and the review of one.
  static const talkshow = '/talkshow';
  static String talkshowReview(String id) =>
      '$talkshow/${Uri.encodeComponent(id)}';

  /// [projectId] is the project folder name under `projects/`.
  static String editor(String projectId) =>
      '/editor/${Uri.encodeComponent(projectId)}';
  static String export(String projectId) =>
      '/editor/${Uri.encodeComponent(projectId)}/export';

  /// Thumbnail editor (F-066); [subclip] = the part it is for, [import] = a
  /// video to bring into a new project first.
  static String thumbnail(
    String projectId, {
    String? subclip,
    String? import,
  }) => Uri(
    path: '${editor(projectId)}/thumbnail',
    queryParameters: subclip == null && import == null
        ? null
        : {'subclip': ?subclip, 'import': ?import},
  ).toString();

  /// Export dialog on the child clips (F-074 9), [only] one of them ticked.
  static String exportSubclips(String projectId, {String? only}) =>
      '${export(projectId)}?subclips=${Uri.encodeComponent(only ?? '')}';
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
          path: 'music-log',
          name: 'music-log',
          builder: (context, state) => MusicLogScreen(
            initial: state.extra is SongRecord
                ? state.extra! as SongRecord
                : null,
          ),
        ),
        GoRoute(
          path: 'talkshow',
          name: 'talkshow',
          builder: (context, state) => const TalkshowScreen(),
          routes: [
            GoRoute(
              path: ':liveId',
              name: 'talkshow-review',
              builder: (context, state) =>
                  ReviewScreen(id: state.pathParameters['liveId']!),
            ),
          ],
        ),
        GoRoute(
          path: 'editor/:projectId',
          name: 'editor',
          builder: (context, state) =>
              EditorScreen(projectId: state.pathParameters['projectId']!),
          routes: [
            GoRoute(
              path: 'thumbnail',
              name: 'thumbnail',
              builder: (context, state) => ThumbnailScreen(
                projectId: state.pathParameters['projectId']!,
                subclipId: state.uri.queryParameters['subclip'],
                importLocator: state.uri.queryParameters['import'],
              ),
            ),
            GoRoute(
              path: 'export',
              name: 'export',
              // Export is a modal over the editor (export.html), shown as
              // a dialog page so it keeps its own URL.
              pageBuilder: (context, state) => DialogPage(
                child: ExportScreen(
                  projectId: state.pathParameters['projectId']!,
                  subclips: state.uri.queryParameters['subclips'],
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
