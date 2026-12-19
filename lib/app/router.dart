import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/authentication/presentation/login_screen.dart';
import '../features/authentication/presentation/splash_screen.dart';
import '../features/ride/data/connect_api.dart';
import '../features/ride/ride_preview_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final api = ref.watch(connectApiProvider);
  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: api,
    redirect: (context, state) {
      final path = state.uri.path;
      if (!api.ready) return path == '/splash' ? null : '/splash';
      if (api.profile == null)
        return path == '/' || path == '/register' ? null : '/';
      return path == '/rides' ? null : '/rides';
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(
        path: '/register',
        pageBuilder: (context, state) => CustomTransitionPage(
          key: state.pageKey,
          child: LoginScreen(api: api, register: true),
          transitionDuration: const Duration(milliseconds: 320),
          reverseTransitionDuration: const Duration(milliseconds: 260),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.04),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
        ),
      ),
      GoRoute(
        path: '/rides',
        builder: (_, _) => RidePreviewScreen(api: api),
      ),
      GoRoute(
        path: '/',
        pageBuilder: (context, state) => CustomTransitionPage(
          key: state.pageKey,
          child: LoginScreen(api: api),
          transitionDuration: const Duration(milliseconds: 300),
          transitionsBuilder: (context, animation, secondaryAnimation, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
