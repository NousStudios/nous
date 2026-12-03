import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';

/// Registro de gastos operacionais diários declarados pelo lojista (ex: carnes, feira,
/// insumos avulsos do dia) sem necessidade de cadastro individual no Kardex de estoque.
class GastoDiario {
  final String id;
  final DateTime dataHora;
  final double valor;
  final String descricao;
  final String autorNome;
  final String autorCpf;
  final String formaPagamento;
  final bool pago;
  final DateTime? atualizadaEm;
  final bool excluido;

  const GastoDiario({
    required this.id,
    required this.dataHora,
    required this.valor,
    this.descricao = '',
    this.autorNome = '',
    this.autorCpf = '',
    this.formaPagamento = 'Dinheiro',
    this.pago = true,
    this.atualizadaEm,
    this.excluido = false,
  });

  factory GastoDiario.novo({
    required double valor,
    DateTime? dataHora,
    String descricao = '',
    String autorNome = '',
    String autorCpf = '',
    String formaPagamento = 'Dinheiro',
    bool pago = true,
  }) {
    final agora = RelogioRedeService.agora();
    return GastoDiario(
      id: gerarIdUnico(),
      dataHora: dataHora ?? agora,
      valor: valor,
      descricao: descricao,
      autorNome: autorNome,
      autorCpf: autorCpf,
      formaPagamento: formaPagamento,
      pago: pago,
      atualizadaEm: agora.toUtc(),
    );
  }

  GastoDiario copyWith({
    String? id,
    DateTime? dataHora,
    double? valor,
    String? descricao,
    String? autorNome,
    String? autorCpf,
    String? formaPagamento,
    bool? pago,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return GastoDiario(
      id: id ?? this.id,
      dataHora: dataHora ?? this.dataHora,
      valor: valor ?? this.valor,
      descricao: descricao ?? this.descricao,
      autorNome: autorNome ?? this.autorNome,
      autorCpf: autorCpf ?? this.autorCpf,
      formaPagamento: formaPagamento ?? this.formaPagamento,
      pago: pago ?? this.pago,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'dataHora': dataHora.toIso8601String(),
      'valor': valor,
      'descricao': descricao,
      'autorNome': autorNome,
      'autorCpf': autorCpf,
      'formaPagamento': formaPagamento,
      'pago': pago,
      if (atualizadaEm != null)
        'atualizadaEm': atualizadaEm!.toIso8601String(),
      'excluido': excluido,
    };
  }

  factory GastoDiario.fromJson(Map<String, dynamic> json) {
    final dataStr = json['dataHora'] as String?;
    final data = dataStr != null ? DateTime.tryParse(dataStr) : null;
    final atualizadaEmStr = json['atualizadaEm'] as String?;
    return GastoDiario(
      id: json['id'] as String? ?? '',
      dataHora: data ?? DateTime.now(),
      valor: (json['valor'] as num?)?.toDouble() ?? 0.0,
      descricao: json['descricao'] as String? ?? '',
      autorNome: json['autorNome'] as String? ?? '',
      autorCpf: json['autorCpf'] as String? ?? '',
      formaPagamento: json['formaPagamento'] as String? ?? 'Dinheiro',
      pago: json['pago'] as bool? ?? true,
      atualizadaEm:
          atualizadaEmStr != null ? DateTime.tryParse(atualizadaEmStr) : null,
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}
