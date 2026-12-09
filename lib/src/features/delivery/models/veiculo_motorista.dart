import 'package:flutter/material.dart';
import 'package:nous/src/features/delivery/models/registros_veiculo.dart';

enum TipoVeiculo {
  moto,
  carro,
  utilitario,
  van,
  bicicleta,
  outro,
}

extension TipoVeiculoExt on TipoVeiculo {
  String get rotulo {
    switch (this) {
      case TipoVeiculo.moto:
        return 'Moto';
      case TipoVeiculo.carro:
        return 'Carro';
      case TipoVeiculo.utilitario:
        return 'Utilitário';
      case TipoVeiculo.van:
        return 'Van';
      case TipoVeiculo.bicicleta:
        return 'Bicicleta';
      case TipoVeiculo.outro:
        return 'Outro';
    }
  }

  IconData get icone {
    switch (this) {
      case TipoVeiculo.moto:
        return Icons.two_wheeler_rounded;
      case TipoVeiculo.carro:
        return Icons.directions_car_rounded;
      case TipoVeiculo.utilitario:
        return Icons.local_shipping_rounded;
      case TipoVeiculo.van:
        return Icons.airport_shuttle_rounded;
      case TipoVeiculo.bicicleta:
        return Icons.pedal_bike_rounded;
      case TipoVeiculo.outro:
        return Icons.commute_rounded;
    }
  }

  bool get aceitaPassageiro {
    return this == TipoVeiculo.moto ||
        this == TipoVeiculo.carro ||
        this == TipoVeiculo.van;
  }

  bool get podeUsarCapaceteExtra => this == TipoVeiculo.moto;
}

class VeiculoMotorista {
  final String id;
  final TipoVeiculo tipo;
  final String modelo;
  final String placa;
  final String renavam;
  final String cor;
  final String anoFabricacao;
  final String ano;
  final String combustivel;
  final String ultimoLicenciamento;
  final String numeroSegurancaCrv;
  final String proprietarioNome;
  final String proprietarioCpfCnpj;
  final String foto;
  final String documentoPdf;
  final List<MultaVeiculo> multas;
  final List<PedagioVeiculo> pedagios;
  final List<RevisaoVeiculo> revisoes;
  final List<PendenciaVeiculo> pendencias;
  final DateTime? atualizadaEm;
  final bool excluido;

  const VeiculoMotorista({
    required this.id,
    this.tipo = TipoVeiculo.moto,
    required this.modelo,
    this.placa = '',
    this.renavam = '',
    this.cor = '',
    this.anoFabricacao = '',
    this.ano = '',
    this.combustivel = '',
    this.ultimoLicenciamento = '',
    this.numeroSegurancaCrv = '',
    this.proprietarioNome = '',
    this.proprietarioCpfCnpj = '',
    this.foto = '',
    this.documentoPdf = '',
    this.multas = const [],
    this.pedagios = const [],
    this.revisoes = const [],
    this.pendencias = const [],
    this.atualizadaEm,
    this.excluido = false,
  });

  String get anoFabricacaoModeloExibicao {
    final fab = anoFabricacao.trim();
    final mod = ano.trim();
    if (fab.isNotEmpty && mod.isNotEmpty) return '$fab/$mod';
    return fab.isNotEmpty ? fab : mod;
  }

  List<MultaVeiculo> get multasAtivas =>
      multas.where((m) => !m.excluido).toList();

  List<PedagioVeiculo> get pedagiosAtivos =>
      pedagios.where((p) => !p.excluido).toList();

  List<RevisaoVeiculo> get revisoesAtivas =>
      revisoes.where((r) => !r.excluido).toList();

  List<PendenciaVeiculo> get pendenciasAtivas =>
      pendencias.where((p) => !p.excluido).toList();

  String get resumoExibicao {
    final partes = [
      modelo.trim(),
      if (cor.trim().isNotEmpty) cor.trim(),
      if (placa.trim().isNotEmpty) placa.trim().toUpperCase(),
    ].where((p) => p.isNotEmpty).toList();
    return partes.isEmpty ? tipo.rotulo : partes.join(' • ');
  }

  VeiculoMotorista copyWith({
    TipoVeiculo? tipo,
    String? modelo,
    String? placa,
    String? renavam,
    String? cor,
    String? anoFabricacao,
    String? ano,
    String? combustivel,
    String? ultimoLicenciamento,
    String? numeroSegurancaCrv,
    String? proprietarioNome,
    String? proprietarioCpfCnpj,
    String? foto,
    String? documentoPdf,
    List<MultaVeiculo>? multas,
    List<PedagioVeiculo>? pedagios,
    List<RevisaoVeiculo>? revisoes,
    List<PendenciaVeiculo>? pendencias,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return VeiculoMotorista(
      id: id,
      tipo: tipo ?? this.tipo,
      modelo: modelo ?? this.modelo,
      placa: placa ?? this.placa,
      renavam: renavam ?? this.renavam,
      cor: cor ?? this.cor,
      anoFabricacao: anoFabricacao ?? this.anoFabricacao,
      ano: ano ?? this.ano,
      combustivel: combustivel ?? this.combustivel,
      ultimoLicenciamento: ultimoLicenciamento ?? this.ultimoLicenciamento,
      numeroSegurancaCrv: numeroSegurancaCrv ?? this.numeroSegurancaCrv,
      proprietarioNome: proprietarioNome ?? this.proprietarioNome,
      proprietarioCpfCnpj: proprietarioCpfCnpj ?? this.proprietarioCpfCnpj,
      foto: foto ?? this.foto,
      documentoPdf: documentoPdf ?? this.documentoPdf,
      multas: multas ?? this.multas,
      pedagios: pedagios ?? this.pedagios,
      revisoes: revisoes ?? this.revisoes,
      pendencias: pendencias ?? this.pendencias,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tipo': tipo.name,
      'modelo': modelo,
      'placa': placa,
      'renavam': renavam,
      'cor': cor,
      'anoFabricacao': anoFabricacao,
      'ano': ano,
      'combustivel': combustivel,
      'ultimoLicenciamento': ultimoLicenciamento,
      'numeroSegurancaCrv': numeroSegurancaCrv,
      'proprietarioNome': proprietarioNome,
      'proprietarioCpfCnpj': proprietarioCpfCnpj,
      'foto': foto,
      'documentoPdf': documentoPdf,
      'multas': multas.map((m) => m.toJson()).toList(),
      'pedagios': pedagios.map((p) => p.toJson()).toList(),
      'revisoes': revisoes.map((r) => r.toJson()).toList(),
      'pendencias': pendencias.map((p) => p.toJson()).toList(),
      if (atualizadaEm != null)
        'atualizadaEm': atualizadaEm!.toIso8601String(),
      'excluido': excluido,
    };
  }

  factory VeiculoMotorista.fromJson(Map<String, dynamic> json) {
    return VeiculoMotorista(
      id: json['id'] as String? ?? '',
      tipo: TipoVeiculo.values.firstWhere(
        (e) => e.name == json['tipo'],
        orElse: () => TipoVeiculo.moto,
      ),
      modelo: json['modelo'] as String? ?? '',
      placa: json['placa'] as String? ?? '',
      renavam: json['renavam'] as String? ?? '',
      cor: json['cor'] as String? ?? '',
      anoFabricacao: json['anoFabricacao'] as String? ?? '',
      ano: json['ano'] as String? ?? '',
      combustivel: json['combustivel'] as String? ?? '',
      ultimoLicenciamento: json['ultimoLicenciamento'] as String? ?? '',
      numeroSegurancaCrv: json['numeroSegurancaCrv'] as String? ?? '',
      proprietarioNome: json['proprietarioNome'] as String? ?? '',
      proprietarioCpfCnpj: json['proprietarioCpfCnpj'] as String? ?? '',
      foto: json['foto'] as String? ?? '',
      documentoPdf: json['documentoPdf'] as String? ?? '',
      multas: (json['multas'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => MultaVeiculo.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      pedagios: (json['pedagios'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => PedagioVeiculo.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      revisoes: (json['revisoes'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => RevisaoVeiculo.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      pendencias: (json['pendencias'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => PendenciaVeiculo.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      atualizadaEm: json['atualizadaEm'] != null
          ? DateTime.tryParse(json['atualizadaEm'] as String)
          : null,
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}
