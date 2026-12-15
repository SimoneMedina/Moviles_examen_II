import '../models/app_user.dart';

class AccessCodeService {
  static const int codeLength = 6;

  static const Map<String, AppUser> _registered = {
    '482915': AppUser(name: 'Administrador', role: 'Administrador'),
    '135790': AppUser(name: 'Usuario Demo', role: 'Usuario'),
  };

  bool hasValidFormat(String code) => RegExp(
    r'^\d{'
    '$codeLength'
    r'}$',
  ).hasMatch(code);

  AppUser? validate(String code) => _registered[code];
}
