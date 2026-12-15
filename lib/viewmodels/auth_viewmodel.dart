import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../models/auth_status.dart';
import '../services/access_code_service.dart';
import '../services/biometric_service.dart';
import '../services/notification_service.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel({
    required AccessCodeService codeService,
    required BiometricService biometricService,
    required NotificationService notificationService,
  }) : _codes = codeService,
       _biometric = biometricService,
       _notifications = notificationService;

  static const int maxAttempts = 3;
  static const int lockSeconds = 30;

  final AccessCodeService _codes;
  final BiometricService _biometric;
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
  int get failedAttempts => _failedAttempts;
  int get remainingAttempts => maxAttempts - _failedAttempts;
  int get lockRemaining => _lockRemaining;
  AppUser? get user => _user;
  bool get isBusy =>
      _status == AuthStatus.validatingCode ||
      _status == AuthStatus.awaitingBiometric;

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
    await _runBiometricStage();
  }

  Future<void> retryBiometric() async {
    if (_pendingUser == null || isBusy || _status == AuthStatus.locked) return;
    await _runBiometricStage();
  }

  Future<void> _runBiometricStage() async {
    _status = AuthStatus.awaitingBiometric;
    _setMessage(
      'Código correcto. Verifica tu identidad con reconocimiento facial.',
    );

    final capability = await _biometric.checkCapability();

    if (capability == BiometricCapability.none) {
      await _completeLogin(
        info: 'Este dispositivo no admite biometría; se usó solo el código.',
      );
      return;
    }

    if (capability == BiometricCapability.otherBiometric) {
      _setMessage(
        'Reconocimiento facial no disponible; se usará la biometría registrada.',
      );
    }

    final result = await _biometric.authenticate(
      reason: 'Verifica tu identidad para ingresar',
    );

    switch (result) {
      case BiometricResult.success:
        await _completeLogin();
      case BiometricResult.rejected:
        _status = AuthStatus.biometricPending;
        _registerFailure('No se reconoció tu rostro.');
      case BiometricResult.canceled:
        _status = AuthStatus.biometricPending;
        _setMessage(
          'Verificación biométrica cancelada. Pulsa «Reintentar» para continuar.',
          error: true,
        );
      case BiometricResult.lockedOut:
        _status = AuthStatus.biometricPending;
        _setMessage(
          'Sensor biométrico bloqueado temporalmente. Inténtalo más tarde.',
          error: true,
        );
      case BiometricResult.error:
        _status = AuthStatus.biometricPending;
        _setMessage(
          'No se pudo completar la verificación biométrica. Reintenta.',
          error: true,
        );
    }
  }

  Future<void> _completeLogin({String? info}) async {
    _user = _pendingUser;
    _pendingUser = null;
    _failedAttempts = 0;
    _status = AuthStatus.authenticated;
    _setMessage(info ?? 'Autenticación completada.');
    await _notifications.showLoginSuccess();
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
