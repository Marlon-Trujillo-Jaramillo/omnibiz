import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/shared/providers/receipt_after_sale_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('por defecto el recibo no se abre después de vender', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(receiptAfterSaleProvider), isFalse);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(receiptAfterSaleProvider), isFalse);
  });

  test('la preferencia se guarda y se lee al volver a abrir', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final first = ProviderContainer();
    await first.read(receiptAfterSaleProvider.notifier).set(true);
    first.dispose();

    final second = ProviderContainer();
    addTearDown(second.dispose);
    second.read(receiptAfterSaleProvider);
    await Future<void>.delayed(Duration.zero);
    expect(second.read(receiptAfterSaleProvider), isTrue);
  });
}
