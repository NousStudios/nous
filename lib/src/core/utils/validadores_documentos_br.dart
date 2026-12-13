/// Validadores de documentos e registros veiculares brasileiros (padrão SENATRAN / CNH Digital / CRLV-e).
class ValidadoresDocumentosBr {
  ValidadoresDocumentosBr._();

  static String apenasDigitos(String valor) =>
      valor.replaceAll(RegExp(r'\D'), '');

  /// Normaliza um CPF removendo pontuações e espaços (apenas dígitos).
  static String normalizarCpf(String cpf) => apenasDigitos(cpf);

  /// Compara dois CPFs após normalização (ignorando máscara).
  static bool mesmoCpf(String a, String b) {
    final na = normalizarCpf(a);
    final nb = normalizarCpf(b);
    return na.isNotEmpty && na == nb;
  }

  /// Valida número de registro da CNH brasileira (11 dígitos) usando o algoritmo
  /// oficial dos dois dígitos verificadores (SENATRAN/DENATRAN).
  static bool validarCnh(String valor) {
    final cnh = apenasDigitos(valor);
    if (cnh.length != 11) return false;
    // Rejeita sequências com todos os dígitos iguais (ex: 11111111111)
    if (RegExp(r'^(\d)\1{10}$').hasMatch(cnh)) return false;

    final digitos = cnh.split('').map(int.parse).toList();

    var soma1 = 0;
    for (var i = 0, peso = 9; i < 9; i++, peso--) {
      soma1 += digitos[i] * peso;
    }
    var dv1 = soma1 % 11;
    var dsc = 0;
    if (dv1 >= 10) {
      dv1 = 0;
      dsc = 2;
    }

    var soma2 = 0;
    for (var i = 0, peso = 1; i < 9; i++, peso++) {
      soma2 += digitos[i] * peso;
    }
    var dv2 = (soma2 % 11) - dsc;
    if (dv2 < 0) dv2 += 11;
    if (dv2 >= 10) dv2 = 0;

    return digitos[9] == dv1 && digitos[10] == dv2;
  }

  /// Valida o Código de Segurança do CRV/CRLV-e (11 dígitos numéricos, não repetidos).
  static bool validarCodigoSegurancaCrv(String valor) {
    final crv = apenasDigitos(valor);
    if (crv.length != 11) return false;
    if (RegExp(r'^(\d)\1{10}$').hasMatch(crv)) return false;
    return true;
  }

  /// Valida o RENAVAM brasileiro (9 ou 11 dígitos, módulo 11 oficial).
  static bool validarRenavam(String valor) {
    var renavam = apenasDigitos(valor);
    if (renavam.length == 9) {
      renavam = renavam.padLeft(11, '0');
    }
    if (renavam.length != 11) return false;
    if (RegExp(r'^(\d)\1{10}$').hasMatch(renavam)) return false;

    const pesos = [3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
    var soma = 0;
    for (var i = 0; i < 10; i++) {
      soma += int.parse(renavam[i]) * pesos[i];
    }
    var mod = (soma * 10) % 11;
    if (mod >= 10) mod = 0;
    return mod == int.parse(renavam[10]);
  }

  /// Valida data no formato brasileiro dd/mm/aaaa.
  static bool validarDataBr(String valor) {
    final texto = valor.trim();
    if (!RegExp(r'^\d{2}/\d{2}/\d{4}$').hasMatch(texto)) return false;
    final partes = texto.split('/');
    final dia = int.tryParse(partes[0]);
    final mes = int.tryParse(partes[1]);
    final ano = int.tryParse(partes[2]);
    if (dia == null || mes == null || ano == null) return false;
    if (ano < 1900 || ano > 2100) return false;
    final data = DateTime(ano, mes, dia);
    return data.year == ano && data.month == mes && data.day == dia;
  }

  /// Valida exercício de licenciamento (4 dígitos, ex: 2025).
  static bool validarAnoExercicio(String valor) {
    final limpo = apenasDigitos(valor);
    if (limpo.length != 4) return false;
    final ano = int.tryParse(limpo);
    if (ano == null) return false;
    final limite = DateTime.now().year + 2;
    return ano >= 1950 && ano <= limite;
  }

  /// Formata CPF de 11 dígitos para 000.000.000-00.
  static String formatarCpf(String cpf) {
    final d = apenasDigitos(cpf);
    if (d.length != 11) return cpf;
    return '${d.substring(0, 3)}.${d.substring(3, 6)}.${d.substring(6, 9)}-${d.substring(9, 11)}';
  }
}
