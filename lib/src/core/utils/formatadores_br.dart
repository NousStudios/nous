/// Formatadores centrais brasileiros (moeda, data, hora, CPF e CNPJ).
/// Evita implementações privadas duplicadas em telas e diálogos.
class FormatadoresBr {
  FormatadoresBr._();

  static String moeda(double valor) {
    final negativo = valor < 0;
    final abs = valor.abs();
    final partes = abs.toStringAsFixed(2).split('.');
    final inteiro = partes[0];
    final centavos = partes[1];
    final buffer = StringBuffer();
    for (int i = 0; i < inteiro.length; i++) {
      final posRestante = inteiro.length - i;
      if (i > 0 && posRestante % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(inteiro[i]);
    }
    return '${negativo ? '- ' : ''}R\$ ${buffer.toString()},$centavos';
  }

  static String data(DateTime dt) {
    final l = dt.toLocal();
    final d = l.day.toString().padLeft(2, '0');
    final m = l.month.toString().padLeft(2, '0');
    return '$d/$m/${l.year}';
  }

  static String hora(DateTime dt) {
    final l = dt.toLocal();
    final h = l.hour.toString().padLeft(2, '0');
    final min = l.minute.toString().padLeft(2, '0');
    return '$h:$min';
  }

  static String dataHora(DateTime dt) => '${data(dt)} às ${hora(dt)}';

  static String cpf(String raw) {
    final d = raw.replaceAll(RegExp(r'\D'), '');
    if (d.length != 11) return raw;
    return '${d.substring(0, 3)}.${d.substring(3, 6)}.${d.substring(6, 9)}-${d.substring(9)}';
  }

  static String cnpj(String raw) {
    final d = raw.replaceAll(RegExp(r'\D'), '');
    if (d.length != 14) return raw;
    return '${d.substring(0, 2)}.${d.substring(2, 5)}.${d.substring(5, 8)}/${d.substring(8, 12)}-${d.substring(12)}';
  }
}
