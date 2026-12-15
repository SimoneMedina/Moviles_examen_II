import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

enum BiometricCapability { face, otherBiometric, none }

enum BiometricResult { success, rejected, canceled, lockedOut, error }

class BiometricService {
  BiometricService({LocalAuthentication? auth})
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  Future<BiometricCapability> checkCapability() async {
    try {
      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      if (!supported || !canCheck) return BiometricCapability.none;

      final types = await _auth.getAvailableBiometrics();
      if (types.contains(BiometricType.face)) return BiometricCapability.face;
      if (types.isNotEmpty) return BiometricCapability.otherBiometric;
      return BiometricCapability.none;
    } on PlatformException {
      return BiometricCapability.none;
    } on LocalAuthException {
      return BiometricCapability.none;
    }
  }

  Future<BiometricResult> authenticate({required String reason}) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
      return ok ? BiometricResult.success : BiometricResult.rejected;
    } on LocalAuthException catch (e) {
      switch (e.code) {
        case LocalAuthExceptionCode.userCanceled:
        case LocalAuthExceptionCode.systemCanceled:
        case LocalAuthExceptionCode.timeout:
          return BiometricResult.canceled;
        case LocalAuthExceptionCode.temporaryLockout:
        case LocalAuthExceptionCode.biometricLockout:
          return BiometricResult.lockedOut;
        default:
          return BiometricResult.error;
      }
    } on PlatformException {
      return BiometricResult.error;
    }
  }
}
