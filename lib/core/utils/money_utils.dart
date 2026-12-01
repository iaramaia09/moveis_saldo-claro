import 'package:intl/intl.dart';

class MoneyUtils {
  static String formatar(int centavos) {
    return NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$',
    ).format(centavos / 100);
  }

  static int? paraCentavos(String texto) {
    final valor = texto.trim();

    final formato = RegExp(
      r'^-?\d+(,\d{1,2})?$',
    );

    if (!formato.hasMatch(valor)) {
      return null;
    }

    final negativo = valor.startsWith('-');

    final partes = valor
        .replaceFirst('-', '')
        .split(',');

    final reais = int.tryParse(partes[0]);

    if (reais == null) return null;

    final centavos = partes.length > 1
        ? int.parse(partes[1].padRight(2, '0'))
        : 0;

    final total = reais * 100 + centavos;

    return negativo ? -total : total;
  }
}