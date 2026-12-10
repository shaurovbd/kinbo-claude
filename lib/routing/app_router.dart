import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/l10n/app_strings.dart';
import '../features/authentication/domain/app_user.dart';
import '../features/authentication/presentation/auth_providers.dart';
import '../features/authentication/presentation/auth_screens.dart';
import '../features/barcode_scanner/presentation/scan_screen.dart';
import '../features/collaboration/presentation/activity_screen.dart';
import '../features/collaboration/presentation/join_invite_screen.dart';
import '../features/collaboration/presentation/members_screen.dart';
import '../features/dashboard/presentation/home_screen.dart';
import '../features/insights/presentation/insights_screen.dart';
import '../features/profile/presentation/privacy_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/shopping_lists/presentation/list_detail_screen.dart';
import '../features/shopping_lists/presentation/lists_screen.dart';

/// Re-runs GoRouter's redirect whenever sign-in state changes.
class _AuthListenable extends ChangeNotifier {
  _AuthListenable(Stream<AppUser?> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }
  late final StreamSubscription<AppUser?> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

const _publicPaths = {'/login'};

final routerProvider = Provider<GoRouter>((ref) {
  final repo = ref.watch(authRepositoryProvider);
  final refresh = _AuthListenable(repo.authStateChanges());
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/home',
    refreshListenable: refresh,
    redirect: (context, state) {
      final signedIn = repo.currentUser != null;
      final public = _publicPaths.contains(state.matchedLocation);
      // An invite link opened before signing in is kept for after it.
      if (!signedIn && !public) {
        return state.uri.path.startsWith('/j/') ? '/login?from=${Uri.encodeComponent(state.uri.path)}' : '/login';
      }
      if (signedIn && public) {
        final from = state.uri.queryParameters['from'];
        return from != null && from.startsWith('/j/') ? from : '/home';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/scan', builder: (_, __) => const ScanScreen()),
      GoRoute(path: '/privacy', builder: (_, __) => const PrivacyScreen()),
      // Invite links: https://kinbo-1ac5d.web.app/j/CODE and kinbo://app/j/CODE
      GoRoute(path: '/j/:code', builder: (_, state) => JoinInviteScreen(code: state.pathParameters['code']!)),
      GoRoute(
        path: '/lists/:id',
        builder: (_, state) => ListDetailScreen(listId: state.pathParameters['id']!),
        routes: [
          GoRoute(path: 'members', builder: (_, state) => MembersScreen(listId: state.pathParameters['id']!)),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => _Shell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, __) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/lists', builder: (_, __) => const ListsScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/activity', builder: (_, __) => const ActivityScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/insights', builder: (_, __) => const InsightsScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen())]),
        ],
      ),
    ],
  );
});

class _Shell extends ConsumerWidget {
  const _Shell({required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: s.navHome),
          NavigationDestination(icon: const Icon(Icons.checklist_outlined), selectedIcon: const Icon(Icons.checklist), label: s.navLists),
          NavigationDestination(icon: const Icon(Icons.timeline_outlined), selectedIcon: const Icon(Icons.timeline), label: s.navActivity),
          NavigationDestination(icon: const Icon(Icons.bar_chart_outlined), selectedIcon: const Icon(Icons.bar_chart), label: s.navInsights),
          NavigationDestination(icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person), label: s.navProfile),
        ],
      ),
    );
  }
}
