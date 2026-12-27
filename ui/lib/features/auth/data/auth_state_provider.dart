import 'dart:async';

import 'package:antinvestor_auth_runtime/antinvestor_auth_runtime.dart'
    as runtime;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Authentication state exposed to the thesa admin console.
///
/// Mirrors the legacy tri-state enum so existing consumers (router,
/// login page, splash, drawer) continue to compile unchanged. The
/// underlying source of truth is [runtime.AuthRuntime.authStateStream]
/// — the runtime owns all OAuth + refresh logic.
enum AuthState { authenticated, unauthenticated, loading }

/// Maps the runtime snapshot to the thesa tri-state. A background token
/// refresh belongs to an active session, and a session-restore error is not
/// a sign-out; only an explicit `unauthenticated` runtime state is.
AuthState _initialState(runtime.AuthState s) {
  switch (s) {
    case runtime.AuthState.authenticated:
    case runtime.AuthState.refreshing:
      return AuthState.authenticated;
    case runtime.AuthState.unauthenticated:
      return AuthState.unauthenticated;
    case runtime.AuthState.initializing:
    case runtime.AuthState.error:
      return AuthState.loading;
  }
}

/// Applies a runtime transition while preserving an already-known session
/// through transient states (initializing, refreshing, or an infrastructure
/// error) so a signed-in operator is never bounced to `/login`.
AuthState _map(runtime.AuthState s, AuthState previous) {
  switch (s) {
    case runtime.AuthState.authenticated:
    case runtime.AuthState.refreshing:
      return AuthState.authenticated;
    case runtime.AuthState.unauthenticated:
      return AuthState.unauthenticated;
    case runtime.AuthState.initializing:
      return previous == AuthState.authenticated
          ? AuthState.authenticated
          : AuthState.loading;
    case runtime.AuthState.error:
      return previous;
  }
}

/// Thesa-level auth state notifier. Delegates to the runtime but keeps
/// the `login()` / `logout()` surface expected by existing UI call
/// sites (login page, router redirect).
class AuthStateNotifier extends AsyncNotifier<AuthState> {
  StreamSubscription<runtime.AuthState>? _sub;

  @override
  Future<AuthState> build() async {
    final rt = ref.watch(runtime.authRuntimeProvider);

    _sub?.cancel();
    _sub = rt.authStateStream.listen((rs) {
      if (!ref.mounted) return;
      final previous = state.value ?? _initialState(rt.state);
      state = AsyncValue.data(_map(rs, previous));
    });
    ref.onDispose(() {
      _sub?.cancel();
      _sub = null;
    });

    return _initialState(rt.state);
  }

  /// Trigger login via the runtime.
  Future<void> login() async {
    state = const AsyncValue.loading();
    try {
      final rt = ref.read(runtime.authRuntimeProvider);
      await rt.ensureAuthenticated();
      if (!ref.mounted) return;
      state = AsyncValue.data(_initialState(rt.state));
    } catch (e, stack) {
      debugPrint('[Auth] Login failed: $e');
      if (ref.mounted) {
        state = AsyncValue.error(e, stack);
      }
      rethrow;
    }
  }

  /// Trigger logout via the runtime.
  ///
  /// Forces the local state to `unauthenticated` even if the runtime's
  /// remote session revocation hangs (e.g., Hydra end_session unreachable
  /// or blocked by CORS). The user sees an immediate transition to the
  /// login page; the remote revocation completes in the background and
  /// any failure is logged but not surfaced.
  Future<void> logout() async {
    state = const AsyncValue.data(AuthState.unauthenticated);
    final rt = ref.read(runtime.authRuntimeProvider);
    unawaited(
      rt.logout().timeout(const Duration(seconds: 5)).catchError((Object e) {
        debugPrint('[Auth] Background logout failed: $e');
      }),
    );
  }
}

final authStateProvider = AsyncNotifierProvider<AuthStateNotifier, AuthState>(
  AuthStateNotifier.new,
);
