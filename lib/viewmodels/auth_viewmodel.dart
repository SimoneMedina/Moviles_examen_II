import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../models/auth_status.dart';
import '../services/access_code_service.dart';
import '../services/notification_service.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel({
    required AccessCodeService codeService,
    required NotificationService notificationService,
  }) : _codes = codeService,
       _notifications = notificationService;

  static const int maxAttempts = 3;
  static const int lockSeconds = 30;

  final AccessCodeService _codes;
  final NotificationService _notifications;

  AuthStatus _status = AuthStatus.initial;
  String? _message;
  bool _isError = false;
  int _failedAttempts = 0;
  int _lockRemaining = 0;
  AppUser? _pendingUser;
  AppUser? _user;
  Timer? _lockTimer;

  AuthStatus get status => _status;
  String? get message => _message;
  bool get isError => _isError;
  int get remainingAttempts => maxAttempts - _failedAttempts;
  int get lockRemaining => _lockRemaining;
  AppUser? get user => _user;
  bool get isBusy => _status == AuthStatus.validatingCode;

  Future<void> submitCode(String rawCode) async {
    if (_status == AuthStatus.locked || isBusy) return;
    final code = rawCode.trim();

    if (code.isEmpty) {
      _setMessage('Ingresa tu código de acceso.', error: true);
      return;
    }
    if (!_codes.hasValidFormat(code)) {
      _setMessage(
        'El código debe tener ${AccessCodeService.codeLength} dígitos numéricos.',
        error: true,
      );
      return;
    }

    _status = AuthStatus.validatingCode;
    _setMessage('Validando código…');

    final user = _codes.validate(code);
    if (user == null) {
      _status = AuthStatus.initial;
      _registerFailure('Código incorrecto.');
      return;
    }

    _pendingUser = user;
    _status = AuthStatus.awaitingFace;
    _setMessage('Código correcto. Ahora verifica tu rostro con la cámara.');
  }

  void retryFace() {
    if (_pendingUser == null || _status != AuthStatus.facePending) return;
    _status = AuthStatus.awaitingFace;
    _setMessage('Verifica tu rostro con la cámara.');
  }

  Future<void> faceVerified() async {
    _user = _pendingUser;
    _pendingUser = null;
    _failedAttempts = 0;
    _status = AuthStatus.authenticated;
    _setMessage('Autenticación completada.');
    await _notifications.showLoginSuccess();
  }

  void faceRejected(String reason) {
    _status = AuthStatus.facePending;
    _registerFailure(reason);
  }

  void faceUnavailable(String reason) {
    _status = AuthStatus.facePending;
    _setMessage(reason, error: true);
  }

  void faceCanceled() {
    _status = AuthStatus.facePending;
    _setMessage(
      'Verificación facial cancelada. Pulsa «Reintentar» para continuar.',
      error: true,
    );
  }

  void _registerFailure(String reason) {
    _failedAttempts++;
    if (_failedAttempts >= maxAttempts) {
      _startLock();
    } else {
      _setMessage(
        '$reason Intentos restantes: $remainingAttempts.',
        error: true,
      );
    }
  }

  void _startLock() {
    _pendingUser = null;
    _status = AuthStatus.locked;
    _lockRemaining = lockSeconds;
    _setMessage(
      'Demasiados intentos fallidos. Acceso bloqueado por $_lockRemaining s.',
      error: true,
    );
    _lockTimer?.cancel();
    _lockTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      _lockRemaining--;
      if (_lockRemaining <= 0) {
        t.cancel();
        _failedAttempts = 0;
        _status = AuthStatus.initial;
        _setMessage('Puedes volver a intentarlo.');
      } else {
        _setMessage(
          'Demasiados intentos fallidos. Acceso bloqueado por $_lockRemaining s.',
          error: true,
        );
      }
    });
  }

  void logout() {
    _user = null;
    _pendingUser = null;
    _failedAttempts = 0;
    _status = AuthStatus.initial;
    _setMessage(null);
  }

  void cancelPending() {
    _pendingUser = null;
    _status = AuthStatus.initial;
    _setMessage(null);
  }

  void _setMessage(String? text, {bool error = false}) {
    _message = text;
    _isError = error;
    notifyListeners();
  }

  @override
  void dispose() {
    _lockTimer?.cancel();
    super.dispose();
  }
}
