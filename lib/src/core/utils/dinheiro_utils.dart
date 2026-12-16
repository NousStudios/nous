/// Utilitários puros para cálculos monetários exatos em centavos,
/// eliminando ruído binário de ponto flutuante (`0.1 + 0.2 = 0.30000000000000004`).
class DinheiroUtils {
  const DinheiroUtils._();

  /// Converte um valor em reais para centavos inteiros.
  static int paraCentavos(double valor) {
    if (valor.isNaN || valor.isInfinite) return 0;
    return (valor * 100).round();
  }

  /// Arredonda um valor em reais para 2 casas decimais exatas via centavos inteiros.
  static double arredondarCentavos(double valor) {
    if (valor.isNaN || valor.isInfinite) return 0.0;
    return paraCentavos(valor) / 100.0;
  }

  /// Soma uma sequência de valores em centavos inteiros e retorna o total exato em reais.
  static double somar(Iterable<double> valores) {
    var totalCentavos = 0;
    for (final v in valores) {
      totalCentavos += paraCentavos(v);
    }
    return totalCentavos / 100.0;
  }
}
