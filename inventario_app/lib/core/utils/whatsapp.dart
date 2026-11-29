/// Enlaces `wa.me` para escribir por WhatsApp sin la API de pago: abren el
/// chat con el mensaje ya escrito y el tendero lo revisa y lo envía. No cuesta
/// nada y no necesita internet hasta que se abre WhatsApp.
abstract final class WhatsApp {
  /// Teléfono en formato internacional sin `+` (lo que pide `wa.me`), o
  /// `null` si no parece un número válido.
  ///
  /// - Celular colombiano de 10 dígitos (`3xx…`) → se antepone [countryCode].
  /// - Con `+` o con indicativo (11 a 15 dígitos) → se respeta tal cual.
  static String? normalizePhone(String? raw, {String countryCode = '57'}) {
    if (raw == null) return null;
    final hasPlus = raw.trim().startsWith('+');
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return null;
    if (hasPlus) {
      return digits.length >= 8 && digits.length <= 15 ? digits : null;
    }
    if (digits.length == 10 && digits.startsWith('3')) {
      return '$countryCode$digits';
    }
    if (digits.length >= 11 && digits.length <= 15) return digits;
    return null;
  }

  /// Enlace que abre el chat con [phone] (ya normalizado) y [message].
  static Uri chatUri(String phone, String message) =>
      Uri.https('wa.me', '/$phone', {'text': message});

  /// Recordatorio amable de saldo pendiente (fiado).
  static String debtReminder({
    required String customerName,
    required String debt,
    String? storeName,
  }) {
    final firstName = customerName.trim().split(RegExp(r'\s+')).first;
    final from = (storeName == null || storeName.trim().isEmpty)
        ? 'la tienda'
        : storeName.trim();
    return 'Hola $firstName, te saluda $from. '
        'Te recordamos que tienes un saldo pendiente de $debt. '
        'Puedes pasar a abonar cuando te quede bien. ¡Gracias!';
  }
}
