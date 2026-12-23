import 'package:nous/src/features/banco/models/transacao_pagamento.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';

/// Status consolidado de um Checkout Unificado (Pedido Pai multi-loja).
enum StatusCheckoutUnificado {
  aguardandoPagamento,
  pago,
  parcialmenteCancelado,
  concluido,
  cancelado,
}

/// Status individual de um Subpedido (uma loja dentro do Checkout Pai).
enum StatusSubpedidoCheckout {
  aguardandoConfirmacao,
  pago,
  emPreparo,
  concluido,
  cancelado,
}

/// Subpedido de uma loja específica dentro de uma compra unificada multi-loja.
class SubpedidoCheckout {
  final String id;
  final String lojaId;
  final String nomeLoja;
  final List<ItemVendido> itens;
  final int subtotalCentavos;
  final String? cupomLojaCodigo;
  final int descontoLojaCentavos;

  /// Parcela proporcional do cupom global do Nous (rateada ao centavo exato).
  final int descontoGlobalRateadoCentavos;
  final int freteCentavos;
  final StatusSubpedidoCheckout status;
  final String motivoCancelamento;
  final int valorEstornadoCentavos;

  const SubpedidoCheckout({
    required this.id,
    required this.lojaId,
    required this.nomeLoja,
    required this.itens,
    required this.subtotalCentavos,
    this.cupomLojaCodigo,
    this.descontoLojaCentavos = 0,
    this.descontoGlobalRateadoCentavos = 0,
    this.freteCentavos = 0,
    this.status = StatusSubpedidoCheckout.aguardandoConfirmacao,
    this.motivoCancelamento = '',
    this.valorEstornadoCentavos = 0,
  });

  int get totalCentavos {
    final liquido = subtotalCentavos -
        descontoLojaCentavos -
        descontoGlobalRateadoCentavos +
        freteCentavos;
    return liquido < 0 ? 0 : liquido;
  }

  SubpedidoCheckout copyWith({
    String? id,
    String? lojaId,
    String? nomeLoja,
    List<ItemVendido>? itens,
    int? subtotalCentavos,
    String? cupomLojaCodigo,
    int? descontoLojaCentavos,
    int? descontoGlobalRateadoCentavos,
    int? freteCentavos,
    StatusSubpedidoCheckout? status,
    String? motivoCancelamento,
    int? valorEstornadoCentavos,
  }) {
    return SubpedidoCheckout(
      id: id ?? this.id,
      lojaId: lojaId ?? this.lojaId,
      nomeLoja: nomeLoja ?? this.nomeLoja,
      itens: itens ?? this.itens,
      subtotalCentavos: subtotalCentavos ?? this.subtotalCentavos,
      cupomLojaCodigo: cupomLojaCodigo ?? this.cupomLojaCodigo,
      descontoLojaCentavos: descontoLojaCentavos ?? this.descontoLojaCentavos,
      descontoGlobalRateadoCentavos:
          descontoGlobalRateadoCentavos ?? this.descontoGlobalRateadoCentavos,
      freteCentavos: freteCentavos ?? this.freteCentavos,
      status: status ?? this.status,
      motivoCancelamento: motivoCancelamento ?? this.motivoCancelamento,
      valorEstornadoCentavos:
          valorEstornadoCentavos ?? this.valorEstornadoCentavos,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'lojaId': lojaId,
        'nomeLoja': nomeLoja,
        'itens': itens.map((i) => i.toJson()).toList(),
        'subtotalCentavos': subtotalCentavos,
        'cupomLojaCodigo': cupomLojaCodigo,
        'descontoLojaCentavos': descontoLojaCentavos,
        'descontoGlobalRateadoCentavos': descontoGlobalRateadoCentavos,
        'freteCentavos': freteCentavos,
        'status': status.name,
        'motivoCancelamento': motivoCancelamento,
        'valorEstornadoCentavos': valorEstornadoCentavos,
      };

  factory SubpedidoCheckout.fromJson(Map<String, dynamic> json) {
    return SubpedidoCheckout(
      id: json['id'] as String? ?? '',
      lojaId: json['lojaId'] as String? ?? '',
      nomeLoja: json['nomeLoja'] as String? ?? '',
      itens: (json['itens'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((e) => ItemVendido.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          const [],
      subtotalCentavos: (json['subtotalCentavos'] as num?)?.toInt() ?? 0,
      cupomLojaCodigo: json['cupomLojaCodigo'] as String?,
      descontoLojaCentavos:
          (json['descontoLojaCentavos'] as num?)?.toInt() ?? 0,
      descontoGlobalRateadoCentavos:
          (json['descontoGlobalRateadoCentavos'] as num?)?.toInt() ?? 0,
      freteCentavos: (json['freteCentavos'] as num?)?.toInt() ?? 0,
      status: StatusSubpedidoCheckout.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => StatusSubpedidoCheckout.aguardandoConfirmacao,
      ),
      motivoCancelamento: json['motivoCancelamento'] as String? ?? '',
      valorEstornadoCentavos:
          (json['valorEstornadoCentavos'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Pedido Pai que agrupa vários [SubpedidoCheckout] de lojas distintas
/// sob uma única intenção de pagamento e chave de idempotência.
class CheckoutUnificado {
  final String id;
  final String cpfComprador;
  final List<SubpedidoCheckout> subpedidos;
  final String? cupomGlobalCodigo;
  final int descontoGlobalCentavos;
  final MetodoPagamentoCheckout metodoPagamento;
  final StatusCheckoutUnificado status;
  final String? transacaoPagamentoId;
  final String chaveIdempotencia;
  final String enderecoEntrega;
  final String observacao;
  final bool excluido;
  final DateTime criadaEm;
  final DateTime atualizadaEm;

  const CheckoutUnificado({
    required this.id,
    required this.cpfComprador,
    required this.subpedidos,
    this.cupomGlobalCodigo,
    this.descontoGlobalCentavos = 0,
    this.metodoPagamento = MetodoPagamentoCheckout.combinarComLoja,
    this.status = StatusCheckoutUnificado.aguardandoPagamento,
    this.transacaoPagamentoId,
    required this.chaveIdempotencia,
    this.enderecoEntrega = '',
    this.observacao = '',
    this.excluido = false,
    required this.criadaEm,
    required this.atualizadaEm,
  });

  int get subtotalTotalCentavos =>
      subpedidos.fold(0, (s, sub) => s + sub.subtotalCentavos);

  int get descontosLojaTotalCentavos =>
      subpedidos.fold(0, (s, sub) => s + sub.descontoLojaCentavos);

  int get freteTotalCentavos =>
      subpedidos.fold(0, (s, sub) => s + sub.freteCentavos);

  int get totalFinalCentavos {
    final total = subtotalTotalCentavos -
        descontosLojaTotalCentavos -
        descontoGlobalCentavos +
        freteTotalCentavos;
    return total < 0 ? 0 : total;
  }

  CheckoutUnificado copyWith({
    String? id,
    String? cpfComprador,
    List<SubpedidoCheckout>? subpedidos,
    String? cupomGlobalCodigo,
    int? descontoGlobalCentavos,
    MetodoPagamentoCheckout? metodoPagamento,
    StatusCheckoutUnificado? status,
    String? transacaoPagamentoId,
    String? chaveIdempotencia,
    String? enderecoEntrega,
    String? observacao,
    bool? excluido,
    DateTime? criadaEm,
    DateTime? atualizadaEm,
  }) {
    return CheckoutUnificado(
      id: id ?? this.id,
      cpfComprador: cpfComprador ?? this.cpfComprador,
      subpedidos: subpedidos ?? this.subpedidos,
      cupomGlobalCodigo: cupomGlobalCodigo ?? this.cupomGlobalCodigo,
      descontoGlobalCentavos:
          descontoGlobalCentavos ?? this.descontoGlobalCentavos,
      metodoPagamento: metodoPagamento ?? this.metodoPagamento,
      status: status ?? this.status,
      transacaoPagamentoId: transacaoPagamentoId ?? this.transacaoPagamentoId,
      chaveIdempotencia: chaveIdempotencia ?? this.chaveIdempotencia,
      enderecoEntrega: enderecoEntrega ?? this.enderecoEntrega,
      observacao: observacao ?? this.observacao,
      excluido: excluido ?? this.excluido,
      criadaEm: criadaEm ?? this.criadaEm,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'cpfComprador': cpfComprador,
        'subpedidos': subpedidos.map((s) => s.toJson()).toList(),
        'cupomGlobalCodigo': cupomGlobalCodigo,
        'descontoGlobalCentavos': descontoGlobalCentavos,
        'metodoPagamento': metodoPagamento.name,
        'status': status.name,
        'transacaoPagamentoId': transacaoPagamentoId,
        'chaveIdempotencia': chaveIdempotencia,
        'enderecoEntrega': enderecoEntrega,
        'observacao': observacao,
        'excluido': excluido,
        'criadaEm': criadaEm.toUtc().toIso8601String(),
        'atualizadaEm': atualizadaEm.toUtc().toIso8601String(),
      };

  factory CheckoutUnificado.fromJson(Map<String, dynamic> json) {
    final agora = DateTime.now().toUtc();
    return CheckoutUnificado(
      id: json['id'] as String? ?? '',
      cpfComprador: json['cpfComprador'] as String? ?? '',
      subpedidos: (json['subpedidos'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((e) =>
                  SubpedidoCheckout.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          const [],
      cupomGlobalCodigo: json['cupomGlobalCodigo'] as String?,
      descontoGlobalCentavos:
          (json['descontoGlobalCentavos'] as num?)?.toInt() ?? 0,
      metodoPagamento: MetodoPagamentoCheckout.values.firstWhere(
        (e) => e.name == json['metodoPagamento'],
        orElse: () => MetodoPagamentoCheckout.combinarComLoja,
      ),
      status: StatusCheckoutUnificado.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => StatusCheckoutUnificado.aguardandoPagamento,
      ),
      transacaoPagamentoId: json['transacaoPagamentoId'] as String?,
      chaveIdempotencia: json['chaveIdempotencia'] as String? ?? '',
      enderecoEntrega: json['enderecoEntrega'] as String? ?? '',
      observacao: json['observacao'] as String? ?? '',
      excluido: json['excluido'] as bool? ?? false,
      criadaEm: DateTime.tryParse(json['criadaEm'] as String? ?? '')?.toUtc() ??
          agora,
      atualizadaEm:
          DateTime.tryParse(json['atualizadaEm'] as String? ?? '')?.toUtc() ??
              agora,
    );
  }
}
