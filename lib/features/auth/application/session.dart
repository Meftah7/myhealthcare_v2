library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/session_scope.dart';
import '../../../core/di.dart';
import '../../../core/result.dart';
import '../../../domain/entities/entities.dart';
import '../../../domain/identity/permissions.dart';
import '../../../domain/repositories/auth_repository.dart';
import '../../../services/auth/access_snapshot.dart';
import '../../../services/auth/recovery_delivery.dart';
import '../../nutrition/application/nutrition_providers.dart';

export '../../../services/auth/auth_context.dart'
    show kSessionIdleTimeout, kSessionWarningLead;

class Session {
  const Session({
    this.user,
    this.isRestoring = false,
    this.endedByInactivity = false,
    this.resumeAccountId,
    this.resumeLocation,
    this.mustChangePassword = false,
  });

  final User? user;

  final bool mustChangePassword;

  final bool isRestoring;

  final bool endedByInactivity;

  final String? resumeAccountId;
  final String? resumeLocation;

  bool get isAuthenticated => user != null;
}

class SessionController extends Notifier<Session> {
  static const _legacyPrefsKey = 'session.userId';
  StreamSubscription<User?>? _accountChanges;
  StreamSubscription<AccessSnapshot>? _accessChanges;

  @override
  Session build() {
    unawaited(ref.read(sharedPreferencesProvider).remove(_legacyPrefsKey));
    final context = ref.read(authContextProvider);
    void onContextChanged() {
      if (context.principal == null && state.user != null) {
        unawaited(endSession());
      }
    }

    context.addListener(onContextChanged);
    ref.onDispose(() {
      context.removeListener(onContextChanged);
      unawaited(_accountChanges?.cancel());
      unawaited(_accessChanges?.cancel());
    });
    return const Session();
  }

  Future<Result<User>> login({
    required String email,
    required String password,
  }) async {
    final previous = state;
    final result = await ref
        .read(authRepositoryProvider)
        .login(email: email, password: password);
    if (result case Ok(:final value)) {
      await _begin(
        value,
        resumeFrom: previous,
        mustChangePassword: await _mustChangePassword(value.id),
      );
    }
    return result;
  }

  Future<bool> _mustChangePassword(String userId) async =>
      (await ref.read(authRepositoryProvider).requiresPasswordChange(userId))
          .valueOrNull ??
      false;

  void passwordChanged() {
    if (state.user != null) state = Session(user: state.user);
  }

  Future<Result<Patient>> register(PatientRegistration registration) async {
    final result = await ref
        .read(authRepositoryProvider)
        .registerPatient(registration);
    if (result case Ok(:final value)) await _begin(value.user);
    return result;
  }

  Future<Result<User>> switchTo(User user) async {
    final result = await ref.read(authRepositoryProvider).demoSignIn(user.id);
    if (result case Ok(:final value)) {
      await _begin(
        value,
        mustChangePassword: await _mustChangePassword(value.id),
      );
    }
    return result;
  }

  Future<Result<void>> reauthenticate(String password) =>
      ref.read(authRepositoryProvider).reauthenticate(password);

  Future<void> endSession({
    bool inactivity = false,
    String? location,
    bool accessChanged = false,
  }) async {
    if (state.user == null) return;
    final accountId = state.user?.id;
    final accountChanges = _accountChanges;
    final accessChanges = _accessChanges;
    _accountChanges = null;
    _accessChanges = null;
    state = Session(
      endedByInactivity: inactivity,
      resumeAccountId: inactivity ? accountId : null,
      resumeLocation: inactivity ? location : null,
    );
    final signOut = ref
        .read(authRepositoryProvider)
        .signOut(
          reason: accessChanged
              ? 'access_changed'
              : inactivity
              ? 'idle_timeout'
              : 'signed_out',
        );
    discardUserScopedState(ref.container);
    await signOut;
    await accountChanges?.cancel();
    await accessChanges?.cancel();
    try {
      await _discardUserState(accountId);
    } on StateError {}
  }

  Future<void> logout() => endSession();

  Future<void> _begin(
    User user, {
    Session? resumeFrom,
    bool mustChangePassword = false,
  }) async {
    final policy = ref.read(accessPolicyProvider);
    var previousAccess = await policy.authorizationSnapshot();
    final sessionId = previousAccess.sessionId;
    final previousUser = state.user;
    unawaited(_discardUserState(previousUser?.id));
    final resume = resumeFrom != null && resumeFrom.resumeAccountId == user.id
        ? resumeFrom.resumeLocation
        : null;
    state = Session(
      user: user,
      resumeAccountId: resume == null ? null : user.id,
      resumeLocation: resume,
      mustChangePassword: mustChangePassword,
    );
    _watchAccount(user.id);
    unawaited(_accessChanges?.cancel());
    _accessChanges = policy.watchAuthorization().listen(
      (snapshot) {
        if (ref.read(authContextProvider).principal?.sessionId != sessionId) {
          return;
        }
        if (state.user?.id == user.id &&
            snapshot.losesAccessFrom(previousAccess)) {
          unawaited(endSession(accessChanged: true));
        }
        previousAccess = snapshot;
      },
      onError: (Object _) {
        if (state.user?.id == user.id &&
            ref.read(authContextProvider).principal?.sessionId == sessionId) {
          unawaited(endSession(accessChanged: true));
        }
      },
    );
  }

  Future<void> _discardUserState(String? accountId) async {
    discardUserScopedState(ref.container);
    final recovery = ref.read(recoveryDeliveryProvider);
    if (recovery is DemoRecoveryOutbox) recovery.clear();
    await clearNutritionState(ref.read(sharedPreferencesProvider), accountId);
  }

  void _watchAccount(String userId) {
    unawaited(_accountChanges?.cancel());
    final role = state.user?.role;
    _accountChanges = ref
        .read(userRepositoryProvider)
        .watchById(userId)
        .listen(
          (user) {
            final stillValid =
                user != null && user.isActive && user.role == role;
            if (!stillValid && state.user?.id == userId) {
              unawaited(endSession());
            }
          },
          onError: (Object _) {
            if (state.user?.id == userId) unawaited(endSession());
          },
        );
  }
}

final sessionProvider = NotifierProvider<SessionController, Session>(
  SessionController.new,
);

final currentUserProvider = Provider<User?>(
  (ref) => ref.watch(sessionProvider).user,
);

final permissionsProvider = Provider<Set<Permission>>((ref) {
  ref.watch(sessionProvider);
  return ref.read(authContextProvider).principal?.permissions ??
      const <Permission>{};
});

final canProvider = Provider.family<bool, Permission>(
  (ref, permission) => ref.watch(permissionsProvider).contains(permission),
);
