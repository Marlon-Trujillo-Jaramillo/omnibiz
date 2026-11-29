import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'package:inventario_app/core/utils/app_currency.dart';
import 'package:inventario_app/core/utils/currency_formatter.dart';
import 'package:inventario_app/features/customers/domain/entities/customer_entity.dart';
import 'package:inventario_app/features/customers/domain/entities/debt_payment_entity.dart';
import 'package:inventario_app/features/sales/domain/entities/sale_entity.dart';

/// Una fila del estado de cuenta: una compra a crédito (cargo) o un abono.
class StatementMovement {
  const StatementMovement({
    required this.date,
    required this.detail,
    this.charge,
    this.payment,
  });

  final DateTime date;
  final String detail;

  /// Centavos.
  final int? charge;

  /// Centavos.
  final int? payment;
}

/// Datos del estado de cuenta de un cliente con fiado.
///
/// Los abonos se guardan como movimientos desde que existe
/// `CustomerRepository.getPayments`; los anteriores solo bajaron el saldo.
/// Por eso el PDF aclara que el saldo es el dato que manda.
class DebtStatement {
  const DebtStatement({
    required this.customer,
    required this.creditSales,
    this.payments = const [],
    required this.currency,
    required this.generatedAt,
    this.storeName,
    this.brebKey,
    this.brebQrPng,
  });

  final CustomerEntity customer;

  /// Compras con [PaymentMethods.credit], de la más reciente a la más antigua.
  final List<SaleEntity> creditSales;

  /// Abonos, del más reciente al más antiguo.
  final List<DebtPaymentEntity> payments;
  final AppCurrency currency;
  final DateTime generatedAt;
  final String? storeName;
  final String? brebKey;
  final Uint8List? brebQrPng;

  /// Cuántos movimientos entran en el PDF.
  static const maxMovements = 40;

  /// Compras y abonos juntos, del más reciente al más antiguo.
  List<StatementMovement> get movements {
    final all = [
      for (final sale in creditSales)
        StatementMovement(
          date: sale.createdAt,
          detail: 'Compra #${sale.id} · ${itemsSummary(sale)}',
          charge: sale.totalAmount,
        ),
      for (final p in payments)
        StatementMovement(
          date: p.createdAt,
          detail: 'Abono',
          payment: p.amount,
        ),
    ]..sort((a, b) => b.date.compareTo(a.date));
    return all;
  }

  String get fileName {
    final slug = customer.name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9áéíóúñü]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final date = DateFormat('yyyyMMdd').format(generatedAt);
    return 'estado_cuenta_${slug.isEmpty ? customer.id : slug}_$date.pdf';
  }

  String money(int cents) => CurrencyFormatter.format(cents, currency);

  /// Resumen de los productos de una venta: "2x Leche, 1x Pan y 3 más".
  static String itemsSummary(SaleEntity sale, {int shown = 2}) {
    final parts = sale.items
        .take(shown)
        .map((i) => '${i.quantity}x ${i.productName}')
        .join(', ');
    final rest = sale.items.length - shown;
    return rest > 0 ? '$parts y $rest más' : parts;
  }
}

abstract final class DebtStatementService {
  /// Outfit (la fuente de la app): Helvetica, la del PDF por defecto, no
  /// tiene todos los caracteres de nombres y textos en español.
  static Future<pw.ThemeData> _theme() async {
    Future<pw.Font> font(String weight) async => pw.Font.ttf(
      await rootBundle.load('assets/fonts/outfit/Outfit-$weight.ttf'),
    );
    return pw.ThemeData.withFont(
      base: await font('Regular'),
      bold: await font('Bold'),
    );
  }

  static Future<Uint8List> buildPdf(DebtStatement s) async {
    final doc = pw.Document(
      title: 'Estado de cuenta · ${s.customer.name}',
      creator: 'OmniBiz',
      theme: await _theme(),
    );
    final date = DateFormat('dd/MM/yyyy');
    final all = s.movements;
    final rows = all.take(DebtStatement.maxMovements).toList();
    final muted = PdfColors.grey700;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (ctx) => [
          pw.Text(
            s.storeName?.trim().isNotEmpty == true ? s.storeName! : 'Tienda',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Estado de cuenta · ${date.format(s.generatedAt)}',
            style: pw.TextStyle(color: muted),
          ),
          pw.SizedBox(height: 20),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Cliente', style: pw.TextStyle(color: muted)),
                    pw.Text(
                      s.customer.name,
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Saldo pendiente',
                      style: pw.TextStyle(color: muted),
                    ),
                    pw.Text(
                      s.money(s.customer.totalDebt),
                      style: pw.TextStyle(
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Movimientos',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          if (rows.isEmpty)
            pw.Text(
              'No hay compras a crédito ni abonos registrados en esta app.',
              style: pw.TextStyle(color: muted),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: ['Fecha', 'Detalle', 'Cargo', 'Abono'],
              data: [
                for (final m in rows)
                  [
                    date.format(m.date),
                    m.detail,
                    m.charge == null ? '' : s.money(m.charge!),
                    m.payment == null ? '' : s.money(m.payment!),
                  ],
              ],
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.grey200,
              ),
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerRight,
                3: pw.Alignment.centerRight,
              },
              columnWidths: {
                0: const pw.FixedColumnWidth(70),
                1: const pw.FlexColumnWidth(),
                2: const pw.FixedColumnWidth(85),
                3: const pw.FixedColumnWidth(85),
              },
            ),
          if (all.length > DebtStatement.maxMovements)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 4),
              child: pw.Text(
                'Se muestran los ${DebtStatement.maxMovements} movimientos '
                'más recientes.',
                style: pw.TextStyle(color: muted, fontSize: 9),
              ),
            ),
          pw.SizedBox(height: 8),
          pw.Text(
            'El saldo pendiente es el que vale: ya descuenta todos los abonos, '
            'incluidos los registrados antes de que la app guardara su detalle.',
            style: pw.TextStyle(color: muted, fontSize: 9),
          ),
          if (s.brebKey != null) ...[
            pw.SizedBox(height: 24),
            pw.Text(
              'Puedes pagar por Bre-B',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                if (s.brebQrPng != null) ...[
                  pw.Image(pw.MemoryImage(s.brebQrPng!), width: 120),
                  pw.SizedBox(width: 16),
                ],
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('Llave', style: pw.TextStyle(color: muted)),
                      pw.Text(
                        s.brebKey!,
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                      pw.SizedBox(height: 6),
                      pw.Text(
                        'Transfiere desde la app de tu banco o billetera y '
                        'avísanos para registrar el abono.',
                        style: pw.TextStyle(color: muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
    return doc.save();
  }

  /// Abre la hoja de compartir del sistema (WhatsApp, correo, imprimir).
  static Future<void> share(DebtStatement s) async {
    final bytes = await buildPdf(s);
    await Printing.sharePdf(bytes: bytes, filename: s.fileName);
  }
}
