/// Resultado da detecção conservadora de endereço legado concatenado
/// (ex.: `"Rua das Flores, 123 (Apto 4) (CEP 15000-000)"`).
class EnderecoLegadoSeparado {
  final String enderecoLimpo;
  final String numero;
  final String complemento;
  final String cep;
  final bool houveAlteracao;

  const EnderecoLegadoSeparado({
    required this.enderecoLimpo,
    this.numero = '',
    this.complemento = '',
    this.cep = '',
    this.houveAlteracao = false,
  });
}

/// Helper puro para detectar e separar endereços legados gravados em uma única
/// string (sem modificar nada automaticamente: o operador revisa e salva).
class NormalizadorEnderecoClienteHelper {
  const NormalizadorEnderecoClienteHelper._();

  static final RegExp _regexCep = RegExp(
    r'\s*\(?CEP\s*[:\-]?\s*(\d{5}-?\d{3})\)?\s*',
    caseSensitive: false,
  );
  static final RegExp _regexComplemento = RegExp(r'\(([^()]+)\)');
  static final RegExp _regexNumeroFinal = RegExp(
    r'^(.*?)(?:,\s*|\s+n[º°o\.]?\s*|\s+-\s*)(\d+[a-zA-Z]?)\s*$',
    caseSensitive: false,
  );

  static String _formatarCep(String bruto) {
    final d = bruto.replaceAll(RegExp(r'\D'), '');
    if (d.length != 8) return bruto.trim();
    return '${d.substring(0, 5)}-${d.substring(5)}';
  }

  /// Analisa `endereco` e `numero` atuais e propõe uma separação limpa quando
  /// detecta `(CEP ...)`, complemento entre parênteses ou número preso no fim.
  static EnderecoLegadoSeparado? analisar({
    required String endereco,
    String numeroAtual = '',
  }) {
    var trabalho = endereco.trim();
    if (trabalho.isEmpty) return null;

    var cep = '';
    final matchCep = _regexCep.firstMatch(trabalho);
    if (matchCep != null) {
      cep = _formatarCep(matchCep.group(1) ?? '');
      trabalho = trabalho.replaceFirst(matchCep.group(0) ?? '', ' ').trim();
    }

    final complementos = <String>[];
    trabalho = trabalho.replaceAllMapped(_regexComplemento, (m) {
      final conteudo = (m.group(1) ?? '').trim();
      if (conteudo.isNotEmpty) complementos.add(conteudo);
      return ' ';
    });
    trabalho = trabalho.replaceAll(RegExp(r'\s+'), ' ').trim();
    trabalho = trabalho.replaceAll(RegExp(r'[,\s]+$'), '').trim();

    var numero = numeroAtual.trim();
    if (numero.isEmpty) {
      final matchNum = _regexNumeroFinal.firstMatch(trabalho);
      if (matchNum != null) {
        final rua = (matchNum.group(1) ?? '')
            .replaceAll(RegExp(r'[,\s]+$'), '')
            .trim();
        final numExtraido = (matchNum.group(2) ?? '').trim();
        if (rua.isNotEmpty && numExtraido.isNotEmpty) {
          trabalho = rua;
          numero = numExtraido;
        }
      }
    }

    final complemento = complementos.join(', ');
    final mudou = trabalho != endereco.trim() ||
        numero != numeroAtual.trim() ||
        cep.isNotEmpty ||
        complemento.isNotEmpty;
    if (!mudou) return null;

    return EnderecoLegadoSeparado(
      enderecoLimpo: trabalho,
      numero: numero,
      complemento: complemento,
      cep: cep,
      houveAlteracao: true,
    );
  }
}
