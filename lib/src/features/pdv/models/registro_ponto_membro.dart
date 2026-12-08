import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';

class RegistroPontoMembro {
  final String id;
  final String cpf;
  final DateTime dataHoraEntrada;
  final DateTime? dataHoraSaida;
  final String observacao;
  final String cpfAutor;
  final DateTime? atualizadaEm;
  final bool excluido;

  const RegistroPontoMembro({
    required this.id,
    required this.cpf,
    required this.dataHoraEntrada,
    this.dataHoraSaida,
    this.observacao = '',
    this.cpfAutor = '',
    this.atualizadaEm,
    this.excluido = false,
  });

  factory RegistroPontoMembro.novo({
    required String cpf,
    required DateTime dataHoraEntrada,
    DateTime? dataHoraSaida,
    String observacao = '',
    String cpfAutor = '',
  }) {
    return RegistroPontoMembro(
      id: gerarIdUnico(),
      cpf: cpf,
      dataHoraEntrada: dataHoraEntrada,
      dataHoraSaida: dataHoraSaida,
      observacao: observacao,
      cpfAutor: cpfAutor,
      atualizadaEm: RelogioRedeService.agora().toUtc(),
      excluido: false,
    );
  }

  RegistroPontoMembro copyWith({
    String? id,
    String? cpf,
    DateTime? dataHoraEntrada,
    DateTime? dataHoraSaida,
    bool limparSaida = false,
    String? observacao,
    String? cpfAutor,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return RegistroPontoMembro(
      id: id ?? this.id,
      cpf: cpf ?? this.cpf,
      dataHoraEntrada: dataHoraEntrada ?? this.dataHoraEntrada,
      dataHoraSaida: limparSaida ? null : (dataHoraSaida ?? this.dataHoraSaida),
      observacao: observacao ?? this.observacao,
      cpfAutor: cpfAutor ?? this.cpfAutor,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  bool get estaEmAberto => dataHoraSaida == null;

  Duration get duracaoTrabalhada {
    final fim = dataHoraSaida ?? DateTime.now();
    return fim.difference(dataHoraEntrada);
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'cpf': cpf,
      'dataHoraEntrada': dataHoraEntrada.toIso8601String(),
      if (dataHoraSaida != null) 'dataHoraSaida': dataHoraSaida!.toIso8601String(),
      'observacao': observacao,
      'cpfAutor': cpfAutor,
      if (atualizadaEm != null) 'atualizadaEm': atualizadaEm!.toIso8601String(),
      'excluido': excluido,
    };
  }

  factory RegistroPontoMembro.fromJson(Map<String, dynamic> json) {
    return RegistroPontoMembro(
      id: json['id'] as String? ?? '',
      cpf: json['cpf'] as String? ?? '',
      dataHoraEntrada: json['dataHoraEntrada'] != null
          ? DateTime.tryParse(json['dataHoraEntrada'] as String) ?? DateTime.now()
          : DateTime.now(),
      dataHoraSaida: json['dataHoraSaida'] != null
          ? DateTime.tryParse(json['dataHoraSaida'] as String)
          : null,
      observacao: json['observacao'] as String? ?? '',
      cpfAutor: json['cpfAutor'] as String? ?? '',
      atualizadaEm: json['atualizadaEm'] != null
          ? DateTime.tryParse(json['atualizadaEm'] as String)
          : null,
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}
