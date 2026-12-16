import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';

class PagamentoFuncionario {
  final String id;
  final String cpf;
  final String nome;
  final double valor;
  final DateTime dataHora;
  final String descricao;
  final String cpfAutor;
  final String nomeAutor;
  final String formaPagamento;
  final bool pago;
  final DateTime? atualizadaEm;
  final bool excluido;

  const PagamentoFuncionario({
    required this.id,
    required this.cpf,
    required this.nome,
    required this.valor,
    required this.dataHora,
    this.descricao = '',
    this.cpfAutor = '',
    this.nomeAutor = '',
    this.formaPagamento = 'Dinheiro',
    this.pago = true,
    this.atualizadaEm,
    this.excluido = false,
  });

  factory PagamentoFuncionario.novo({
    required String cpf,
    required String nome,
    required double valor,
    String descricao = '',
    String cpfAutor = '',
    String nomeAutor = '',
    String formaPagamento = 'Dinheiro',
    bool pago = true,
  }) {
    final agora = RelogioRedeService.agora();
    return PagamentoFuncionario(
      id: gerarIdUnico(),
      cpf: cpf,
      nome: nome,
      valor: valor,
      dataHora: agora,
      descricao: descricao,
      cpfAutor: cpfAutor,
      nomeAutor: nomeAutor,
      formaPagamento: formaPagamento,
      pago: pago,
      atualizadaEm: agora.toUtc(),
    );
  }

  PagamentoFuncionario copyWith({
    String? id,
    String? cpf,
    String? nome,
    double? valor,
    DateTime? dataHora,
    String? descricao,
    String? cpfAutor,
    String? nomeAutor,
    String? formaPagamento,
    bool? pago,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return PagamentoFuncionario(
      id: id ?? this.id,
      cpf: cpf ?? this.cpf,
      nome: nome ?? this.nome,
      valor: valor ?? this.valor,
      dataHora: dataHora ?? this.dataHora,
      descricao: descricao ?? this.descricao,
      cpfAutor: cpfAutor ?? this.cpfAutor,
      nomeAutor: nomeAutor ?? this.nomeAutor,
      formaPagamento: formaPagamento ?? this.formaPagamento,
      pago: pago ?? this.pago,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'cpf': cpf,
      'nome': nome,
      'valor': valor,
      'dataHora': dataHora.toIso8601String(),
      'descricao': descricao,
      'cpfAutor': cpfAutor,
      'nomeAutor': nomeAutor,
      'formaPagamento': formaPagamento,
      'pago': pago,
      if (atualizadaEm != null)
        'atualizadaEm': atualizadaEm!.toIso8601String(),
      'excluido': excluido,
    };
  }

  factory PagamentoFuncionario.fromJson(Map<String, dynamic> json) {
    return PagamentoFuncionario(
      id: json['id'] as String? ?? '',
      cpf: json['cpf'] as String? ?? '',
      nome: json['nome'] as String? ?? '',
      valor: (json['valor'] as num?)?.toDouble() ?? 0.0,
      dataHora: json['dataHora'] != null
          ? DateTime.tryParse(json['dataHora'] as String) ?? DateTime.now()
          : DateTime.now(),
      descricao: json['descricao'] as String? ?? '',
      cpfAutor: json['cpfAutor'] as String? ?? '',
      nomeAutor: json['nomeAutor'] as String? ?? '',
      formaPagamento: json['formaPagamento'] as String? ?? 'Dinheiro',
      pago: json['pago'] as bool? ?? true,
      atualizadaEm: json['atualizadaEm'] != null
          ? DateTime.tryParse(json['atualizadaEm'] as String)
          : null,
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}
