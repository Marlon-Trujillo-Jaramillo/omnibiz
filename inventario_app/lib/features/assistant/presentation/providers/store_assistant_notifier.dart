import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:inventario_app/core/utils/currency_formatter.dart';
import 'package:inventario_app/features/assistant/domain/store_assistant.dart';
import 'package:inventario_app/features/customers/presentation/providers/customers_notifier.dart';
import 'package:inventario_app/features/inventory/presentation/providers/products_notifier.dart';
import 'package:inventario_app/features/sales/presentation/providers/sales_notifier.dart';
import 'package:inventario_app/shared/providers/currency_provider.dart';

/// Un mensaje del chat con el asistente.
class MensajeAsistente {
  const MensajeAsistente({required this.texto, required this.delTendero});

  final String texto;
  final bool delTendero;
}

class StoreAssistantState {
  const StoreAssistantState({this.mensajes = const [], this.pensando = false});

  final List<MensajeAsistente> mensajes;
  final bool pensando;
}

final storeAssistantProvider =
    NotifierProvider.autoDispose<StoreAssistantNotifier, StoreAssistantState>(
      StoreAssistantNotifier.new,
    );

/// Une el "cerebro" ([StoreAssistant], Dart puro) con los datos del celular.
/// Carga SOLO lo que la pregunta necesita: los productos (ya en memoria si
/// el panel los mostró), los clientes si pregunta por fiado, y las ventas del
/// rango justo (un día para "hoy", 28 para el pedido), con los mismos
/// providers por rango del panel.
class StoreAssistantNotifier extends AutoDisposeNotifier<StoreAssistantState> {
  @override
  StoreAssistantState build() => const StoreAssistantState();

  Future<void> preguntar(String texto) async {
    final pregunta = texto.trim();
    if (pregunta.isEmpty || state.pensando) return;
    state = StoreAssistantState(
      mensajes: [
        ...state.mensajes,
        MensajeAsistente(texto: pregunta, delTendero: true),
      ],
      pensando: true,
    );

    String respuesta;
    try {
      final productos = await ref.read(productsProvider.future);
      final interpretada = StoreAssistant.entender(
        pregunta,
        productos.map((p) => p.name),
      );
      final clientes = interpretada.necesitaClientes
          ? await ref.read(customersProvider.future)
          : null;
      final ventas = interpretada.diasDeVentas > 0
          ? await ref.read(
              salesInRangeProvider(
                lastDaysRange(interpretada.diasDeVentas),
              ).future,
            )
          : null;
      final moneda = ref.read(currencyProvider);
      respuesta = StoreAssistant.responder(
        interpretada,
        dinero: (cents) => CurrencyFormatter.format(cents, moneda),
        productos: productos,
        clientes: clientes ?? const [],
        ventas: ventas ?? const [],
      );
    } catch (_) {
      respuesta = 'No pude leer los datos de la tienda. Intenta de nuevo.';
    }

    state = StoreAssistantState(
      mensajes: [
        ...state.mensajes,
        MensajeAsistente(texto: respuesta, delTendero: false),
      ],
    );
  }
}
