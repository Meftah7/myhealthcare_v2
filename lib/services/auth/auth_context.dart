library;

import 'package:flutter/foundation.dart';

import '../../core/failures.dart';
import '../../domain/identity/principal.dart';

const kSessionIdleTimeout = Duration(minutes: 24);

const kSessionWarningLead = Duration(minutes: 2);

const kSessionAbsoluteLifetime = Duration(hours: 12);

const kReauthWindow = Duration(minutes: 15);

class AuthContext extends ChangeNotifier {
  AuthContext({DateTime Function()? now}) : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  Principal? _principal;
  DateTime? _establishedAt;
  DateTime? _lastActivity;

  static const _idleGrace = Duration(seconds: 30);

  Principal? get principal => _principal;

  DateTime now() => _now();

  void establish(Principal principal) {
    _principal = principal;
    _establishedAt = _now();
    _lastActivity = _establishedAt;
    notifyListeners();
  }

  void clear() {
    if (_principal == null) return;
    _principal = null;
    _establishedAt = null;
    _lastActivity = null;
    notifyListeners();
  }

  void touch() {
    if (_principal != null) _lastActivity = _now();
  }

  void markReauthenticated() {
    final p = _principal;
    if (p == null) return;
    _principal = p.reauthenticated(_now());
    _lastActivity = _now();
    notifyListeners();
  }

  SessionExpiredFailure? get expiry {
    final p = _principal;
    if (p == null) return const SessionExpiredFailure();
    final now = _now();
    if (now.difference(_establishedAt!) > kSessionAbsoluteLifetime) {
      return const SessionExpiredFailure(
        'Your session reached its time limit. Please sign in again.',
      );
    }
    if (now.difference(_lastActivity!) > kSessionIdleTimeout + _idleGrace) {
      return const SessionExpiredFailure();
    }
    return null;
  }

  Principal requireActive() {
    final failure = expiry;
    if (failure != null) throw failure;
    return _principal!;
  }

  bool get recentlyAuthenticated {
    final p = _principal;
    return p != null && _now().difference(p.authenticatedAt) <= kReauthWindow;
  }
}
