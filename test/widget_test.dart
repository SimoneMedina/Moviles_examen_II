import 'package:flutter_test/flutter_test.dart';
import 'package:pry_003_acceso_camara/services/access_code_service.dart';

void main() {
  final service = AccessCodeService();

  test('acepta solo códigos de 6 dígitos', () {
    expect(service.hasValidFormat('482915'), isTrue);
    expect(service.hasValidFormat('1234'), isFalse);
    expect(service.hasValidFormat('abc123'), isFalse);
  });

  test('valida códigos registrados', () {
    expect(service.validate('482915'), isNotNull);
    expect(service.validate('000000'), isNull);
  });
}
