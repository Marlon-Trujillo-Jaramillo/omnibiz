import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/shared/providers/breb_key_provider.dart';

void main() {
  test('reconoce cada tipo de llave', () {
    expect(BrebKey.typeOf('300 123 4567'), BrebKeyType.phone);
    expect(BrebKey.typeOf('ana@correo.com'), BrebKeyType.email);
    expect(BrebKey.typeOf('1.036.789.123'), BrebKeyType.document);
    expect(BrebKey.typeOf('@tiendapepe'), BrebKeyType.alphanumeric);
  });

  test('rechaza llaves que no son de ningún tipo', () {
    expect(BrebKey.typeOf('hola'), isNull);
    expect(BrebKey.typeOf('@ab'), isNull);
    expect(BrebKey.typeOf('123'), isNull);
  });

  test('validate da un mensaje útil o null', () {
    expect(BrebKey.validate(''), isNotNull);
    expect(BrebKey.validate('hola'), contains('celular'));
    expect(BrebKey.validate('3001234567'), isNull);
  });

  test('clean quita separadores de números pero no toca correos', () {
    expect(BrebKey.clean(' 300-123 4567 '), '3001234567');
    expect(BrebKey.clean('ana.p@correo.com'), 'ana.p@correo.com');
  });
}
