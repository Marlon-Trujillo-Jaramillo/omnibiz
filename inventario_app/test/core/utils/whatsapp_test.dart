import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/core/utils/whatsapp.dart';

void main() {
  group('normalizePhone', () {
    test('celular colombiano de 10 dígitos recibe el indicativo 57', () {
      expect(WhatsApp.normalizePhone('300 123 4567'), '573001234567');
      expect(WhatsApp.normalizePhone('300-123-4567'), '573001234567');
    });

    test('respeta números con + o con indicativo', () {
      expect(WhatsApp.normalizePhone('+57 300 123 4567'), '573001234567');
      expect(WhatsApp.normalizePhone('+1 415 555 0100'), '14155550100');
      expect(WhatsApp.normalizePhone('573001234567'), '573001234567');
    });

    test('rechaza fijos cortos, vacíos y basura', () {
      expect(WhatsApp.normalizePhone(null), isNull);
      expect(WhatsApp.normalizePhone(''), isNull);
      expect(WhatsApp.normalizePhone('6041234'), isNull);
      expect(WhatsApp.normalizePhone('abc'), isNull);
    });
  });

  test('el enlace lleva el teléfono y el mensaje codificado', () {
    final uri = WhatsApp.chatUri('573001234567', 'Hola Ana, debes \$5.000');
    expect(uri.host, 'wa.me');
    expect(uri.path, '/573001234567');
    expect(uri.queryParameters['text'], 'Hola Ana, debes \$5.000');
  });

  test('el recordatorio usa el primer nombre y la tienda', () {
    final msg = WhatsApp.debtReminder(
      customerName: '  Ana María Pérez ',
      debt: r'$12.500',
      storeName: 'Tienda Don Pepe',
    );
    expect(msg, startsWith('Hola Ana, te saluda Tienda Don Pepe.'));
    expect(msg, contains(r'$12.500'));
  });

  test('sin nombre de tienda dice "la tienda"', () {
    final msg = WhatsApp.debtReminder(customerName: 'Luis', debt: r'$1');
    expect(msg, contains('te saluda la tienda.'));
  });
}
