/// Tipos de movimentação do Razão Contábil (Ledger) da Carteira Nous.
/// O saldo real é sempre calculado pela soma dos lançamentos imutáveis.
enum TipoLancamentoCarteira {
  creditoDeposito,
  debitoCompra,
  creditoEstorno,
  creditoCashback,
  transferenciaEnviada,
  transferenciaRecebida,
}

extension TipoLancamentoCarteiraExt on TipoLancamentoCarteira {
  /// Indica se o lançamento soma (`true`) ou subtrai (`false`) do saldo.
  bool get ehCredito {
    switch (this) {
      case TipoLancamentoCarteira.creditoDeposito:
      case TipoLancamentoCarteira.creditoEstorno:
      case TipoLancamentoCarteira.creditoCashback:
      case TipoLancamentoCarteira.transferenciaRecebida:
        return true;
      case TipoLancamentoCarteira.debitoCompra:
      case TipoLancamentoCarteira.transferenciaEnviada:
        return false;
    }
  }
}

/// Lançamento financeiro imutável (append-only) pronto para sincronização
/// com Servidor Mãe (ID único + `atualizadaEm` + `excluido` lógico).
class LancamentoCarteira {
  final String id;
  final String cpfTitular;
  final String moeda;
  final TipoLancamentoCarteira tipo;

  /// Sempre positivo em centavos. O sinal vem de [tipo.ehCredito].
  final int valorCentavos;

  /// Chave única que impede cobrança ou depósito duplicado (idempotência).
  final String chaveIdempotencia;
  final String? checkoutId;
  final String? transacaoId;
  final String? referenciaId;
  final String descricao;
  final bool sandbox;
  final bool excluido;
  final DateTime criadaEm;
  final DateTime atualizadaEm;

  const LancamentoCarteira({
    required this.id,
    required this.cpfTitular,
    this.moeda = 'BRL',
    required this.tipo,
    required this.valorCentavos,
    required this.chaveIdempotencia,
    this.checkoutId,
    this.transacaoId,
    this.referenciaId,
    this.descricao = '',
    this.sandbox = true,
    this.excluido = false,
    required this.criadaEm,
    required this.atualizadaEm,
  });

  /// Efeito assinado no saldo em centavos (+ para crédito, - para débito).
  int get valorComSinalCentavos =>
      tipo.ehCredito ? valorCentavos : -valorCentavos;

  LancamentoCarteira copyWith({
    String? id,
    String? cpfTitular,
    String? moeda,
    TipoLancamentoCarteira? tipo,
    int? valorCentavos,
    String? chaveIdempotencia,
    String? checkoutId,
    String? transacaoId,
    String? referenciaId,
    String? descricao,
    bool? sandbox,
    bool? excluido,
    DateTime? criadaEm,
    DateTime? atualizadaEm,
  }) {
    return LancamentoCarteira(
      id: id ?? this.id,
      cpfTitular: cpfTitular ?? this.cpfTitular,
      moeda: moeda ?? this.moeda,
      tipo: tipo ?? this.tipo,
      valorCentavos: valorCentavos ?? this.valorCentavos,
      chaveIdempotencia: chaveIdempotencia ?? this.chaveIdempotencia,
      checkoutId: checkoutId ?? this.checkoutId,
      transacaoId: transacaoId ?? this.transacaoId,
      referenciaId: referenciaId ?? this.referenciaId,
      descricao: descricao ?? this.descricao,
      sandbox: sandbox ?? this.sandbox,
      excluido: excluido ?? this.excluido,
      criadaEm: criadaEm ?? this.criadaEm,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'cpfTitular': cpfTitular,
        'moeda': moeda,
        'tipo': tipo.name,
        'valorCentavos': valorCentavos,
        'chaveIdempotencia': chaveIdempotencia,
        'checkoutId': checkoutId,
        'transacaoId': transacaoId,
        'referenciaId': referenciaId,
        'descricao': descricao,
        'sandbox': sandbox,
        'excluido': excluido,
        'criadaEm': criadaEm.toUtc().toIso8601String(),
        'atualizadaEm': atualizadaEm.toUtc().toIso8601String(),
      };

  factory LancamentoCarteira.fromJson(Map<String, dynamic> json) {
    final agora = DateTime.now().toUtc();
    return LancamentoCarteira(
      id: json['id'] as String? ?? '',
      cpfTitular: json['cpfTitular'] as String? ?? '',
      moeda: json['moeda'] as String? ?? 'BRL',
      tipo: TipoLancamentoCarteira.values.firstWhere(
        (e) => e.name == json['tipo'],
        orElse: () => TipoLancamentoCarteira.creditoDeposito,
      ),
      valorCentavos: (json['valorCentavos'] as num?)?.toInt() ?? 0,
      chaveIdempotencia: json['chaveIdempotencia'] as String? ?? '',
      checkoutId: json['checkoutId'] as String?,
      transacaoId: json['transacaoId'] as String?,
      referenciaId: json['referenciaId'] as String?,
      descricao: json['descricao'] as String? ?? '',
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
