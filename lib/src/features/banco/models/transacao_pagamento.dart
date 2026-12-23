/// Métodos de pagamento aceitos na camada de Checkout Unificado.
enum MetodoPagamentoCheckout {
  combinarComLoja,
  carteiraNous,
  pixOnline,
}

extension MetodoPagamentoCheckoutExt on MetodoPagamentoCheckout {
  String get rotulo {
    switch (this) {
      case MetodoPagamentoCheckout.combinarComLoja:
        return 'Combinar com a loja / Na entrega';
      case MetodoPagamentoCheckout.carteiraNous:
        return 'Saldo da Carteira Nous';
      case MetodoPagamentoCheckout.pixOnline:
        return 'Pix Online (em preparação)';
    }
  }
}

/// Máquina de estados explícita para evitar transições financeiras inválidas.
enum StatusTransacaoPagamento {
  pendente,
  processando,
  confirmado,
  falhou,
  estornadoParcial,
  estornado,
  cancelado,
}

/// Registro auditável de uma intenção/execução de pagamento.
class TransacaoPagamento {
  final String id;
  final String checkoutId;
  final String cpfPagador;
  final MetodoPagamentoCheckout metodo;
  final StatusTransacaoPagamento status;
  final int valorCentavos;
  final int valorEstornadoCentavos;
  final String moeda;
  final String chaveIdempotencia;
  final String provedor;
  final String codigoExterno;
  final String copiaColaPix;
  final String mensagemErro;
  final bool sandbox;
  final bool excluido;
  final DateTime criadaEm;
  final DateTime atualizadaEm;

  const TransacaoPagamento({
    required this.id,
    required this.checkoutId,
    required this.cpfPagador,
    required this.metodo,
    this.status = StatusTransacaoPagamento.pendente,
    required this.valorCentavos,
    this.valorEstornadoCentavos = 0,
    this.moeda = 'BRL',
    required this.chaveIdempotencia,
    this.provedor = 'nous_sandbox_local',
    this.codigoExterno = '',
    this.copiaColaPix = '',
    this.mensagemErro = '',
    this.sandbox = true,
    this.excluido = false,
    required this.criadaEm,
    required this.atualizadaEm,
  });

  int get valorLiquidoCentavos =>
      (valorCentavos - valorEstornadoCentavos).clamp(0, valorCentavos);

  TransacaoPagamento copyWith({
    String? id,
    String? checkoutId,
    String? cpfPagador,
    MetodoPagamentoCheckout? metodo,
    StatusTransacaoPagamento? status,
    int? valorCentavos,
    int? valorEstornadoCentavos,
    String? moeda,
    String? chaveIdempotencia,
    String? provedor,
    String? codigoExterno,
    String? copiaColaPix,
    String? mensagemErro,
    bool? sandbox,
    bool? excluido,
    DateTime? criadaEm,
    DateTime? atualizadaEm,
  }) {
    return TransacaoPagamento(
      id: id ?? this.id,
      checkoutId: checkoutId ?? this.checkoutId,
      cpfPagador: cpfPagador ?? this.cpfPagador,
      metodo: metodo ?? this.metodo,
      status: status ?? this.status,
      valorCentavos: valorCentavos ?? this.valorCentavos,
      valorEstornadoCentavos:
          valorEstornadoCentavos ?? this.valorEstornadoCentavos,
      moeda: moeda ?? this.moeda,
      chaveIdempotencia: chaveIdempotencia ?? this.chaveIdempotencia,
      provedor: provedor ?? this.provedor,
      codigoExterno: codigoExterno ?? this.codigoExterno,
      copiaColaPix: copiaColaPix ?? this.copiaColaPix,
      mensagemErro: mensagemErro ?? this.mensagemErro,
      sandbox: sandbox ?? this.sandbox,
      excluido: excluido ?? this.excluido,
      criadaEm: criadaEm ?? this.criadaEm,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'checkoutId': checkoutId,
        'cpfPagador': cpfPagador,
        'metodo': metodo.name,
        'status': status.name,
        'valorCentavos': valorCentavos,
        'valorEstornadoCentavos': valorEstornadoCentavos,
        'moeda': moeda,
        'chaveIdempotencia': chaveIdempotencia,
        'provedor': provedor,
        'codigoExterno': codigoExterno,
        'copiaColaPix': copiaColaPix,
        'mensagemErro': mensagemErro,
        'sandbox': sandbox,
        'excluido': excluido,
        'criadaEm': criadaEm.toUtc().toIso8601String(),
        'atualizadaEm': atualizadaEm.toUtc().toIso8601String(),
      };

  factory TransacaoPagamento.fromJson(Map<String, dynamic> json) {
    final agora = DateTime.now().toUtc();
    return TransacaoPagamento(
      id: json['id'] as String? ?? '',
      checkoutId: json['checkoutId'] as String? ?? '',
      cpfPagador: json['cpfPagador'] as String? ?? '',
      metodo: MetodoPagamentoCheckout.values.firstWhere(
        (e) => e.name == json['metodo'],
        orElse: () => MetodoPagamentoCheckout.combinarComLoja,
      ),
      status: StatusTransacaoPagamento.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => StatusTransacaoPagamento.pendente,
      ),
      valorCentavos: (json['valorCentavos'] as num?)?.toInt() ?? 0,
      valorEstornadoCentavos:
          (json['valorEstornadoCentavos'] as num?)?.toInt() ?? 0,
      moeda: json['moeda'] as String? ?? 'BRL',
      chaveIdempotencia: json['chaveIdempotencia'] as String? ?? '',
      provedor: json['provedor'] as String? ?? 'nous_sandbox_local',
      codigoExterno: json['codigoExterno'] as String? ?? '',
      copiaColaPix: json['copiaColaPix'] as String? ?? '',
      mensagemErro: json['mensagemErro'] as String? ?? '',
      sandbox: json['sandbox'] as bool? ?? true,
      excluido: json['excluido'] as bool? ?? false,
      criadaEm: DateTime.tryParse(json['criadaEm'] as String? ?? '')?.toUtc() ??
          agora,
      atualizadaEm:
          DateTime.tryParse(json['atualizadaEm'] as String? ?? '')?.toUtc() ??
              agora,
    );
  }
}
