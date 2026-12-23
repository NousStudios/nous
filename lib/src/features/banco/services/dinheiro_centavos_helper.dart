/// Utilitário de precisão financeira absoluta em centavos inteiros (`int`).
/// Evita erros clássicos de ponto flutuante (`0.1 + 0.2 == 0.30000000000000004`).
class DinheiroCentavosHelper {
  DinheiroCentavosHelper._();

  /// Converte `double` (ex.: 19.90) para centavos inteiros (1990).
  static int deDouble(double valor) {
    if (valor.isNaN || valor.isInfinite) return 0;
    return (valor * 100).round();
  }

  /// Converte centavos inteiros (1990) para `double` (19.90).
  static double paraDouble(int centavos) => centavos / 100.0;

  /// Converte texto monetário (ex.: "R$ 1.250,90", "12,50", "19.90") para centavos.
  static int deTexto(String raw) {
    final limpoBase = raw
        .replaceAll('R\$', '')
        .replaceAll('USD', '')
        .replaceAll('EUR', '')
        .replaceAll('\$', '')
        .replaceAll('€', '')
        .replaceAll(' ', '')
        .trim();
    if (limpoBase.isEmpty) return 0;

    final negativo = limpoBase.startsWith('-');
    final semSinal = negativo ? limpoBase.substring(1) : limpoBase;

    double? valor;
    if (!semSinal.contains(',') && semSinal.contains('.')) {
      valor = double.tryParse(semSinal);
    } else {
      final normalizado = semSinal.replaceAll('.', '').replaceAll(',', '.');
      valor = double.tryParse(normalizado);
    }
    if (valor == null) return 0;
    final cents = (valor * 100).round();
    return negativo ? -cents : cents;
  }

  /// Formata centavos no padrão brasileiro (ex.: 125090 -> "R$ 1.250,90").
  static String formatarBrl(int centavos, {bool incluirSimbolo = true}) {
    final negativo = centavos < 0;
    final abs = centavos.abs();
    final reais = abs ~/ 100;
    final resto = (abs % 100).toString().padLeft(2, '0');
    final reaisStr = _formatarMilhares(reais);
    final sinal = negativo ? '-' : '';
    final prefixo = incluirSimbolo ? 'R\$ ' : '';
    return '$sinal$prefixo$reaisStr,$resto';
  }

  static String _formatarMilhares(int inteiro) {
    final s = inteiro.toString();
    if (s.length <= 3) return s;
    final buffer = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final posDireita = s.length - i;
      buffer.write(s[i]);
      if (posDireita > 1 && posDireita % 3 == 1) {
        buffer.write('.');
      }
    }
    return buffer.toString();
  }

  /// Rateia [totalCentavos] proporcionalmente aos [pesos] garantindo que a soma
  /// do resultado seja **exatamente** igual a [totalCentavos] (o resto vai para o maior peso).
  static List<int> ratearProporcionalmente({
    required int totalCentavos,
    required List<int> pesos,
  }) {
    if (pesos.isEmpty || totalCentavos == 0) {
      return List<int>.filled(pesos.length, 0);
    }
    final somaPesos = pesos.fold<int>(0, (acc, p) => acc + (p > 0 ? p : 0));
    if (somaPesos <= 0) {
      return List<int>.filled(pesos.length, 0);
    }

    final partes = List<int>.filled(pesos.length, 0);
    int distribuido = 0;
    int idxMaior = 0;
    int maiorPeso = -1;

    for (int i = 0; i < pesos.length; i++) {
      final p = pesos[i] > 0 ? pesos[i] : 0;
      if (p > maiorPeso) {
        maiorPeso = p;
        idxMaior = i;
      }
      final parte = (totalCentavos * p) ~/ somaPesos;
      partes[i] = parte;
      distribuido += parte;
    }

    final resto = totalCentavos - distribuido;
    partes[idxMaior] += resto;
    return partes;
  }
}
