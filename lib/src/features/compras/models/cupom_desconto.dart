/// Escopo de aplicação do cupom (por loja específica ou global do Nous).
enum EscopoCupom {
  loja,
  global,
}

/// Tipo de cálculo do desconto do cupom.
enum TipoDescontoCupom {
  /// Percentual em pontos-base (ex.: 1000 = 10%, 550 = 5,5%).
  percentualBps,

  /// Valor fixo em centavos inteiros (ex.: 1500 = R$ 15,00).
  valorFixoCentavos,
}

/// Modelo persistido de Cupom de Desconto (estilo Mercado Livre / Shopee).
/// Pronto para sincronização com Servidor Mãe (ID único + `atualizadaEm` + `excluido`).
class CupomDesconto {
  final String id;
  final String codigo;
  final String descricao;
  final EscopoCupom escopo;

  /// Obrigatório quando [escopo] == [EscopoCupom.loja].
  final String? lojaId;
  final TipoDescontoCupom tipo;

  /// Se [percentualBps]: 1000 = 10% (máx 10000 = 100%).
  /// Se [valorFixoCentavos]: 1500 = R$ 15,00.
  final int valor;
  final int valorMinimoCentavos;

  /// Teto opcional de desconto (0 = sem teto além do próprio subtotal).
  final int descontoMaximoCentavos;

  /// Limite global de usos (0 = ilimitado).
  final int limiteUsosTotal;
  final int usosAtuais;

  /// Limite de usos por CPF (0 = ilimitado).
  final int limitePorCpf;
  final DateTime? validoDe;
  final DateTime? validoAte;
  final bool ativo;
  final bool excluido;
  final DateTime atualizadaEm;

  const CupomDesconto({
    required this.id,
    required this.codigo,
    this.descricao = '',
    this.escopo = EscopoCupom.loja,
    this.lojaId,
    this.tipo = TipoDescontoCupom.percentualBps,
    required this.valor,
    this.valorMinimoCentavos = 0,
    this.descontoMaximoCentavos = 0,
    this.limiteUsosTotal = 0,
    this.usosAtuais = 0,
    this.limitePorCpf = 1,
    this.validoDe,
    this.validoAte,
    this.ativo = true,
    this.excluido = false,
    required this.atualizadaEm,
  });

  String get codigoNormalizado => codigo.trim().toUpperCase();

  /// Calcula o desconto em centavos sobre [subtotalCentavos], nunca negativo
  /// e nunca maior que o próprio subtotal elegível.
  int calcularDescontoCentavos(int subtotalCentavos) {
    if (subtotalCentavos <= 0 || valor <= 0) return 0;
    int bruto;
    if (tipo == TipoDescontoCupom.percentualBps) {
      final bpsSeguro = valor.clamp(0, 10000);
      bruto = (subtotalCentavos * bpsSeguro) ~/ 10000;
    } else {
      bruto = valor;
    }
    if (descontoMaximoCentavos > 0 && bruto > descontoMaximoCentavos) {
      bruto = descontoMaximoCentavos;
    }
    return bruto.clamp(0, subtotalCentavos);
  }

  CupomDesconto copyWith({
    String? id,
    String? codigo,
    String? descricao,
    EscopoCupom? escopo,
    String? lojaId,
    TipoDescontoCupom? tipo,
    int? valor,
    int? valorMinimoCentavos,
    int? descontoMaximoCentavos,
    int? limiteUsosTotal,
    int? usosAtuais,
    int? limitePorCpf,
    DateTime? validoDe,
    DateTime? validoAte,
    bool? ativo,
    bool? excluido,
    DateTime? atualizadaEm,
  }) {
    return CupomDesconto(
      id: id ?? this.id,
      codigo: codigo ?? this.codigo,
      descricao: descricao ?? this.descricao,
      escopo: escopo ?? this.escopo,
      lojaId: lojaId ?? this.lojaId,
      tipo: tipo ?? this.tipo,
      valor: valor ?? this.valor,
      valorMinimoCentavos: valorMinimoCentavos ?? this.valorMinimoCentavos,
      descontoMaximoCentavos:
          descontoMaximoCentavos ?? this.descontoMaximoCentavos,
      limiteUsosTotal: limiteUsosTotal ?? this.limiteUsosTotal,
      usosAtuais: usosAtuais ?? this.usosAtuais,
      limitePorCpf: limitePorCpf ?? this.limitePorCpf,
      validoDe: validoDe ?? this.validoDe,
      validoAte: validoAte ?? this.validoAte,
      ativo: ativo ?? this.ativo,
      excluido: excluido ?? this.excluido,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'codigo': codigoNormalizado,
        'descricao': descricao,
        'escopo': escopo.name,
        'lojaId': lojaId,
        'tipo': tipo.name,
        'valor': valor,
        'valorMinimoCentavos': valorMinimoCentavos,
        'descontoMaximoCentavos': descontoMaximoCentavos,
        'limiteUsosTotal': limiteUsosTotal,
        'usosAtuais': usosAtuais,
        'limitePorCpf': limitePorCpf,
        'validoDe': validoDe?.toUtc().toIso8601String(),
        'validoAte': validoAte?.toUtc().toIso8601String(),
        'ativo': ativo,
        'excluido': excluido,
        'atualizadaEm': atualizadaEm.toUtc().toIso8601String(),
      };

  factory CupomDesconto.fromJson(Map<String, dynamic> json) {
    final agora = DateTime.now().toUtc();
    return CupomDesconto(
      id: json['id'] as String? ?? '',
      codigo: (json['codigo'] as String? ?? '').trim().toUpperCase(),
      descricao: json['descricao'] as String? ?? '',
      escopo: EscopoCupom.values.firstWhere(
        (e) => e.name == json['escopo'],
        orElse: () => EscopoCupom.loja,
      ),
      lojaId: json['lojaId'] as String?,
      tipo: TipoDescontoCupom.values.firstWhere(
        (e) => e.name == json['tipo'],
        orElse: () => TipoDescontoCupom.percentualBps,
      ),
      valor: (json['valor'] as num?)?.toInt() ?? 0,
      valorMinimoCentavos: (json['valorMinimoCentavos'] as num?)?.toInt() ?? 0,
      descontoMaximoCentavos:
          (json['descontoMaximoCentavos'] as num?)?.toInt() ?? 0,
      limiteUsosTotal: (json['limiteUsosTotal'] as num?)?.toInt() ?? 0,
      usosAtuais: (json['usosAtuais'] as num?)?.toInt() ?? 0,
      limitePorCpf: (json['limitePorCpf'] as num?)?.toInt() ?? 1,
      validoDe: DateTime.tryParse(json['validoDe'] as String? ?? '')?.toUtc(),
      validoAte: DateTime.tryParse(json['validoAte'] as String? ?? '')?.toUtc(),
      ativo: json['ativo'] as bool? ?? true,
      excluido: json['excluido'] as bool? ?? false,
      atualizadaEm:
          DateTime.tryParse(json['atualizadaEm'] as String? ?? '')?.toUtc() ??
              agora,
    );
  }
}
