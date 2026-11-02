import 'package:go_router/go_router.dart';

import 'person_screen.dart';

/// The person pages under a list at [base]: [base]/new adds someone, [base]/<staff id> opens them.
/// [backWord] and [backPath] are the way back ("People", or "Roles and Settings" on Windows).
List<RouteBase> personRoutes({required String base, required String backWord, String? backPath}) => [
      GoRoute(
        path: 'new',
        builder: (context, state) => PersonScreen(base: base, backWord: backWord, backPath: backPath ?? base),
      ),
      GoRoute(
        path: ':id',
        builder: (context, state) => PersonScreen(staffId: state.pathParameters['id'], base: base, backWord: backWord, backPath: backPath ?? base),
      ),
    ];
