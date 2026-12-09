import 'dart:math';

import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';

enum TipoCorridaFrete {
  entregaLoja,
  freteAvulso,
  viagemPassageiro,
}

enum StatusCorridaFrete {
  aguardando,
  negociando,
  aceita,
  coletando,
  emRota,
  concluida,
  cancelada,
}

extension StatusCorridaFreteExt on StatusCorridaFrete {
  String get rotulo {
    switch (this) {
      case StatusCorridaFrete.aguardando:
        return 'Aguardando motorista';
      case StatusCorridaFrete.negociando:
        return 'Em negociação';
      case StatusCorridaFrete.aceita:
        return 'Aceita';
      case StatusCorridaFrete.coletando:
        return 'Indo retirar';
      case StatusCorridaFrete.emRota:
        return 'Em rota de entrega';
      case StatusCorridaFrete.concluida:
        return 'Concluída';
      case StatusCorridaFrete.cancelada:
        return 'Cancelada';
    }
  }

  bool get estaAtiva =>
      this == StatusCorridaFrete.aceita ||
      this == StatusCorridaFrete.coletando ||
      this == StatusCorridaFrete.emRota;
}

class CorridaFrete {
  final String id;
  final String codigoExibicao;
  final TipoCorridaFrete tipo;
  final StatusCorridaFrete status;
  final TipoVeiculo? modalidadeSolicitada;
  final bool precisaBag;
  final bool precisaCapaceteExtra;
  final bool ehTransportePassageiros;
  final int quantidadePassageiros;
  final String descricaoItemTransportado;
  final String porteItem;
  final bool itemFragil;

  final String solicitanteCpf;
  final String solicitanteNome;
  final String solicitanteTelefone;
  final String lojaSolicitanteId;
  final String lojaSolicitanteNome;
  final String pedidoId;

  final String motoristaLojaId;
  final String motoristaCpf;
  final String motoristaNome;
  final String veiculoResumo;

  final String origemEndereco;
  final String origemNumero;
  final String origemBairro;
  final double? origemLat;
  final double? origemLng;
  final String origemReferencia;

  final String destinoEndereco;
  final String destinoNumero;
  final String destinoBairro;
  final double? destinoLat;
  final double? destinoLng;
  final String destinoReferencia;

  final double distanciaKm;
  final double distanciaDeslocamentoKm;
  final int duracaoMinutos;
  final double valorProposto;
  final double? valorNegociado;
  final double valorFinal;
  final double taxaPlataformaPercentual;
  final double taxaPlataformaValor;
  final double valorMotoristaLiquido;
  final bool pagoOnline;
  final String formaPagamento;
  final String codigoConfirmacaoEntrega;
  final String observacoes;

  final DateTime criadaEm;
  final DateTime? aceitaEm;
  final DateTime? retiradaEm;
  final DateTime? concluidaEm;
  final DateTime atualizadaEm;
  final bool excluido;

  static String gerarCodigo4Digitos() {
    final n = 1000 + Random.secure().nextInt(9000);
    return n.toString();
  }

  const CorridaFrete({
    required this.id,
    this.codigoExibicao = '',
    this.tipo = TipoCorridaFrete.entregaLoja,
    this.status = StatusCorridaFrete.aguardando,
    this.modalidadeSolicitada,
    this.precisaBag = false,
    this.precisaCapaceteExtra = false,
    this.ehTransportePassageiros = true,
    this.quantidadePassageiros = 1,
    this.descricaoItemTransportado = '',
    this.porteItem = '',
    this.itemFragil = false,
    this.solicitanteCpf = '',
    this.solicitanteNome = '',
    this.solicitanteTelefone = '',
    this.lojaSolicitanteId = '',
    this.lojaSolicitanteNome = '',
    this.pedidoId = '',
    this.motoristaLojaId = '',
    this.motoristaCpf = '',
    this.motoristaNome = '',
    this.veiculoResumo = '',
    this.origemEndereco = '',
    this.origemNumero = '',
    this.origemBairro = '',
    this.origemLat,
    this.origemLng,
    this.origemReferencia = '',
    this.destinoEndereco = '',
    this.destinoNumero = '',
    this.destinoBairro = '',
    this.destinoLat,
    this.destinoLng,
    this.destinoReferencia = '',
    this.distanciaKm = 0.0,
    this.distanciaDeslocamentoKm = 0.0,
    this.duracaoMinutos = 0,
    this.valorProposto = 0.0,
    this.valorNegociado,
    this.valorFinal = 0.0,
    this.taxaPlataformaPercentual = 1.0,
    this.taxaPlataformaValor = 0.0,
    this.valorMotoristaLiquido = 0.0,
    this.pagoOnline = false,
    this.formaPagamento = '',
    this.codigoConfirmacaoEntrega = '',
    this.observacoes = '',
    required this.criadaEm,
    this.aceitaEm,
    this.retiradaEm,
    this.concluidaEm,
    required this.atualizadaEm,
    this.excluido = false,
  });

  double get valorEfetivo =>
      valorFinal > 0 ? valorFinal : (valorNegociado ?? valorProposto);

  CorridaFrete copyWith({
    String? codigoExibicao,
    TipoCorridaFrete? tipo,
    StatusCorridaFrete? status,
    TipoVeiculo? modalidadeSolicitada,
    bool? precisaBag,
    bool? precisaCapaceteExtra,
    bool? ehTransportePassageiros,
    int? quantidadePassageiros,
    String? descricaoItemTransportado,
    String? porteItem,
    bool? itemFragil,
    String? solicitanteCpf,
    String? solicitanteNome,
    String? solicitanteTelefone,
    String? lojaSolicitanteId,
    String? lojaSolicitanteNome,
    String? pedidoId,
    String? motoristaLojaId,
    String? motoristaCpf,
    String? motoristaNome,
    String? veiculoResumo,
    String? origemEndereco,
    String? origemNumero,
    String? origemBairro,
    double? origemLat,
    double? origemLng,
    String? origemReferencia,
    String? destinoEndereco,
    String? destinoNumero,
    String? destinoBairro,
    double? destinoLat,
    double? destinoLng,
    String? destinoReferencia,
    double? distanciaKm,
    double? distanciaDeslocamentoKm,
    int? duracaoMinutos,
    double? valorProposto,
    double? valorNegociado,
    double? valorFinal,
    double? taxaPlataformaPercentual,
    double? taxaPlataformaValor,
    double? valorMotoristaLiquido,
    bool? pagoOnline,
    String? formaPagamento,
    String? codigoConfirmacaoEntrega,
    String? observacoes,
    DateTime? aceitaEm,
    DateTime? retiradaEm,
    DateTime? concluidaEm,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return CorridaFrete(
      id: id,
      codigoExibicao: codigoExibicao ?? this.codigoExibicao,
      tipo: tipo ?? this.tipo,
      status: status ?? this.status,
      modalidadeSolicitada: modalidadeSolicitada ?? this.modalidadeSolicitada,
      precisaBag: precisaBag ?? this.precisaBag,
      precisaCapaceteExtra: precisaCapaceteExtra ?? this.precisaCapaceteExtra,
      ehTransportePassageiros:
          ehTransportePassageiros ?? this.ehTransportePassageiros,
      quantidadePassageiros:
          quantidadePassageiros ?? this.quantidadePassageiros,
      descricaoItemTransportado:
          descricaoItemTransportado ?? this.descricaoItemTransportado,
      porteItem: porteItem ?? this.porteItem,
      itemFragil: itemFragil ?? this.itemFragil,
      solicitanteCpf: solicitanteCpf ?? this.solicitanteCpf,
      solicitanteNome: solicitanteNome ?? this.solicitanteNome,
      solicitanteTelefone: solicitanteTelefone ?? this.solicitanteTelefone,
      lojaSolicitanteId: lojaSolicitanteId ?? this.lojaSolicitanteId,
      lojaSolicitanteNome: lojaSolicitanteNome ?? this.lojaSolicitanteNome,
      pedidoId: pedidoId ?? this.pedidoId,
      motoristaLojaId: motoristaLojaId ?? this.motoristaLojaId,
      motoristaCpf: motoristaCpf ?? this.motoristaCpf,
      motoristaNome: motoristaNome ?? this.motoristaNome,
      veiculoResumo: veiculoResumo ?? this.veiculoResumo,
      origemEndereco: origemEndereco ?? this.origemEndereco,
      origemNumero: origemNumero ?? this.origemNumero,
      origemBairro: origemBairro ?? this.origemBairro,
      origemLat: origemLat ?? this.origemLat,
      origemLng: origemLng ?? this.origemLng,
      origemReferencia: origemReferencia ?? this.origemReferencia,
      destinoEndereco: destinoEndereco ?? this.destinoEndereco,
      destinoNumero: destinoNumero ?? this.destinoNumero,
      destinoBairro: destinoBairro ?? this.destinoBairro,
      destinoLat: destinoLat ?? this.destinoLat,
      destinoLng: destinoLng ?? this.destinoLng,
      destinoReferencia: destinoReferencia ?? this.destinoReferencia,
      distanciaKm: distanciaKm ?? this.distanciaKm,
      distanciaDeslocamentoKm:
          distanciaDeslocamentoKm ?? this.distanciaDeslocamentoKm,
      duracaoMinutos: duracaoMinutos ?? this.duracaoMinutos,
      valorProposto: valorProposto ?? this.valorProposto,
      valorNegociado: valorNegociado ?? this.valorNegociado,
      valorFinal: valorFinal ?? this.valorFinal,
      taxaPlataformaPercentual:
          taxaPlataformaPercentual ?? this.taxaPlataformaPercentual,
      taxaPlataformaValor: taxaPlataformaValor ?? this.taxaPlataformaValor,
      valorMotoristaLiquido:
          valorMotoristaLiquido ?? this.valorMotoristaLiquido,
      pagoOnline: pagoOnline ?? this.pagoOnline,
      formaPagamento: formaPagamento ?? this.formaPagamento,
      codigoConfirmacaoEntrega:
          codigoConfirmacaoEntrega ?? this.codigoConfirmacaoEntrega,
      observacoes: observacoes ?? this.observacoes,
      criadaEm: criadaEm,
      aceitaEm: aceitaEm ?? this.aceitaEm,
      retiradaEm: retiradaEm ?? this.retiradaEm,
      concluidaEm: concluidaEm ?? this.concluidaEm,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'codigoExibicao': codigoExibicao,
      'tipo': tipo.name,
      'status': status.name,
      if (modalidadeSolicitada != null)
        'modalidadeSolicitada': modalidadeSolicitada!.name,
      'precisaBag': precisaBag,
      'precisaCapaceteExtra': precisaCapaceteExtra,
      'ehTransportePassageiros': ehTransportePassageiros,
      'quantidadePassageiros': quantidadePassageiros,
      'descricaoItemTransportado': descricaoItemTransportado,
      'porteItem': porteItem,
      'itemFragil': itemFragil,
      'solicitanteCpf': solicitanteCpf,
      'solicitanteNome': solicitanteNome,
      'solicitanteTelefone': solicitanteTelefone,
      'lojaSolicitanteId': lojaSolicitanteId,
      'lojaSolicitanteNome': lojaSolicitanteNome,
      'pedidoId': pedidoId,
      'motoristaLojaId': motoristaLojaId,
      'motoristaCpf': motoristaCpf,
      'motoristaNome': motoristaNome,
      'veiculoResumo': veiculoResumo,
      'origemEndereco': origemEndereco,
      'origemNumero': origemNumero,
      'origemBairro': origemBairro,
      if (origemLat != null) 'origemLat': origemLat,
      if (origemLng != null) 'origemLng': origemLng,
      'origemReferencia': origemReferencia,
      'destinoEndereco': destinoEndereco,
      'destinoNumero': destinoNumero,
      'destinoBairro': destinoBairro,
      if (destinoLat != null) 'destinoLat': destinoLat,
      if (destinoLng != null) 'destinoLng': destinoLng,
      'destinoReferencia': destinoReferencia,
      'distanciaKm': distanciaKm,
      'distanciaDeslocamentoKm': distanciaDeslocamentoKm,
      'duracaoMinutos': duracaoMinutos,
      'valorProposto': valorProposto,
      if (valorNegociado != null) 'valorNegociado': valorNegociado,
      'valorFinal': valorFinal,
      'taxaPlataformaPercentual': taxaPlataformaPercentual,
      'taxaPlataformaValor': taxaPlataformaValor,
      'valorMotoristaLiquido': valorMotoristaLiquido,
      'pagoOnline': pagoOnline,
      'formaPagamento': formaPagamento,
      'codigoConfirmacaoEntrega': codigoConfirmacaoEntrega,
      'observacoes': observacoes,
      'criadaEm': criadaEm.toIso8601String(),
      if (aceitaEm != null) 'aceitaEm': aceitaEm!.toIso8601String(),
      if (retiradaEm != null) 'retiradaEm': retiradaEm!.toIso8601String(),
      if (concluidaEm != null) 'concluidaEm': concluidaEm!.toIso8601String(),
      'atualizadaEm': atualizadaEm.toIso8601String(),
      'excluido': excluido,
    };
  }

  factory CorridaFrete.fromJson(Map<String, dynamic> json) {
    final modStr = json['modalidadeSolicitada'] as String?;
    return CorridaFrete(
      id: json['id'] as String? ?? '',
      codigoExibicao: json['codigoExibicao'] as String? ?? '',
      tipo: TipoCorridaFrete.values.firstWhere(
        (e) => e.name == json['tipo'],
        orElse: () => TipoCorridaFrete.entregaLoja,
      ),
      status: StatusCorridaFrete.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => StatusCorridaFrete.aguardando,
      ),
      modalidadeSolicitada: modStr == null
          ? null
          : TipoVeiculo.values.firstWhere(
              (e) => e.name == modStr,
              orElse: () => TipoVeiculo.moto,
            ),
      precisaBag: json['precisaBag'] as bool? ?? false,
      precisaCapaceteExtra: json['precisaCapaceteExtra'] as bool? ?? false,
      ehTransportePassageiros:
          json['ehTransportePassageiros'] as bool? ?? true,
      quantidadePassageiros:
          (json['quantidadePassageiros'] as num?)?.toInt() ?? 1,
      descricaoItemTransportado:
          json['descricaoItemTransportado'] as String? ?? '',
      porteItem: json['porteItem'] as String? ?? '',
      itemFragil: json['itemFragil'] as bool? ?? false,
      solicitanteCpf: json['solicitanteCpf'] as String? ?? '',
      solicitanteNome: json['solicitanteNome'] as String? ?? '',
      solicitanteTelefone: json['solicitanteTelefone'] as String? ?? '',
      lojaSolicitanteId: json['lojaSolicitanteId'] as String? ?? '',
      lojaSolicitanteNome: json['lojaSolicitanteNome'] as String? ?? '',
      pedidoId: json['pedidoId'] as String? ?? '',
      motoristaLojaId: json['motoristaLojaId'] as String? ?? '',
      motoristaCpf: json['motoristaCpf'] as String? ?? '',
      motoristaNome: json['motoristaNome'] as String? ?? '',
      veiculoResumo: json['veiculoResumo'] as String? ?? '',
      origemEndereco: json['origemEndereco'] as String? ?? '',
      origemNumero: json['origemNumero'] as String? ?? '',
      origemBairro: json['origemBairro'] as String? ?? '',
      origemLat: (json['origemLat'] as num?)?.toDouble(),
      origemLng: (json['origemLng'] as num?)?.toDouble(),
      origemReferencia: json['origemReferencia'] as String? ?? '',
      destinoEndereco: json['destinoEndereco'] as String? ?? '',
      destinoNumero: json['destinoNumero'] as String? ?? '',
      destinoBairro: json['destinoBairro'] as String? ?? '',
      destinoLat: (json['destinoLat'] as num?)?.toDouble(),
      destinoLng: (json['destinoLng'] as num?)?.toDouble(),
      destinoReferencia: json['destinoReferencia'] as String? ?? '',
      distanciaKm: (json['distanciaKm'] as num?)?.toDouble() ?? 0.0,
      distanciaDeslocamentoKm:
          (json['distanciaDeslocamentoKm'] as num?)?.toDouble() ?? 0.0,
      duracaoMinutos: (json['duracaoMinutos'] as num?)?.toInt() ?? 0,
      valorProposto: (json['valorProposto'] as num?)?.toDouble() ?? 0.0,
      valorNegociado: (json['valorNegociado'] as num?)?.toDouble(),
      valorFinal: (json['valorFinal'] as num?)?.toDouble() ?? 0.0,
      taxaPlataformaPercentual:
          (json['taxaPlataformaPercentual'] as num?)?.toDouble() ?? 1.0,
      taxaPlataformaValor:
          (json['taxaPlataformaValor'] as num?)?.toDouble() ?? 0.0,
      valorMotoristaLiquido:
          (json['valorMotoristaLiquido'] as num?)?.toDouble() ?? 0.0,
      pagoOnline: json['pagoOnline'] as bool? ?? false,
      formaPagamento: json['formaPagamento'] as String? ?? '',
      codigoConfirmacaoEntrega:
          json['codigoConfirmacaoEntrega'] as String? ?? '',
      observacoes: json['observacoes'] as String? ?? '',
      criadaEm: DateTime.tryParse(json['criadaEm'] as String? ?? '') ??
          DateTime.now().toUtc(),
      aceitaEm: json['aceitaEm'] != null
          ? DateTime.tryParse(json['aceitaEm'] as String)
          : null,
      retiradaEm: json['retiradaEm'] != null
          ? DateTime.tryParse(json['retiradaEm'] as String)
          : null,
      concluidaEm: json['concluidaEm'] != null
          ? DateTime.tryParse(json['concluidaEm'] as String)
          : null,
      atualizadaEm: DateTime.tryParse(json['atualizadaEm'] as String? ?? '') ??
          DateTime.now().toUtc(),
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}
