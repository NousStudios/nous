import 'package:flutter/material.dart';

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
  final String ano;
  final String ultimoLicenciamento;
  final String numeroSegurancaCrv;
  final String proprietarioNome;
  final String proprietarioCpfCnpj;
  final String foto;
  final String documentoPdf;
  final DateTime? atualizadaEm;
  final bool excluido;

  const VeiculoMotorista({
    required this.id,
    this.tipo = TipoVeiculo.moto,
    required this.modelo,
    this.placa = '',
    this.renavam = '',
    this.cor = '',
    this.ano = '',
    this.ultimoLicenciamento = '',
    this.numeroSegurancaCrv = '',
    this.proprietarioNome = '',
    this.proprietarioCpfCnpj = '',
    this.foto = '',
    this.documentoPdf = '',
    this.atualizadaEm,
    this.excluido = false,
  });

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
    String? ano,
    String? ultimoLicenciamento,
    String? numeroSegurancaCrv,
    String? proprietarioNome,
    String? proprietarioCpfCnpj,
    String? foto,
    String? documentoPdf,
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
      ano: ano ?? this.ano,
      ultimoLicenciamento: ultimoLicenciamento ?? this.ultimoLicenciamento,
      numeroSegurancaCrv: numeroSegurancaCrv ?? this.numeroSegurancaCrv,
      proprietarioNome: proprietarioNome ?? this.proprietarioNome,
      proprietarioCpfCnpj: proprietarioCpfCnpj ?? this.proprietarioCpfCnpj,
      foto: foto ?? this.foto,
      documentoPdf: documentoPdf ?? this.documentoPdf,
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
      'ano': ano,
      'ultimoLicenciamento': ultimoLicenciamento,
      'numeroSegurancaCrv': numeroSegurancaCrv,
      'proprietarioNome': proprietarioNome,
      'proprietarioCpfCnpj': proprietarioCpfCnpj,
      'foto': foto,
      'documentoPdf': documentoPdf,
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
      ano: json['ano'] as String? ?? '',
      ultimoLicenciamento: json['ultimoLicenciamento'] as String? ?? '',
      numeroSegurancaCrv: json['numeroSegurancaCrv'] as String? ?? '',
      proprietarioNome: json['proprietarioNome'] as String? ?? '',
      proprietarioCpfCnpj: json['proprietarioCpfCnpj'] as String? ?? '',
      foto: json['foto'] as String? ?? '',
      documentoPdf: json['documentoPdf'] as String? ?? '',
      atualizadaEm: json['atualizadaEm'] != null
          ? DateTime.tryParse(json['atualizadaEm'] as String)
          : null,
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}
