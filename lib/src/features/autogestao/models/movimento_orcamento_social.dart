enum TipoMovimentoOrcamentoSocial {
  doacao,
  repasseProjeto,
  ajusteAuditoria,
}

/// Registro transparente e auditável de movimentação financeira em uma Pasta ou Projeto.
class MovimentoOrcamentoSocial {
  final String id;
  final TipoMovimentoOrcamentoSocial tipo;
  final double valor;
  final String autorCpf;
  final String autorNome;
  final String motivo;
  final String comentario;
  final String descricao;
  final String projetoId;
  final DateTime dataHora;

  const MovimentoOrcamentoSocial({
    required this.id,
    required this.tipo,
    required this.valor,
    required this.autorCpf,
    this.autorNome = '',
    this.motivo = '',
    this.comentario = '',
    this.descricao = '',
    this.projetoId = '',
    required this.dataHora,
  });

  bool get ehEntrada => tipo == TipoMovimentoOrcamentoSocial.doacao;

  String get motivoEfetivo =>
      motivo.trim().isNotEmpty ? motivo.trim() : descricao.trim();

  MovimentoOrcamentoSocial copyWith({
    String? id,
    TipoMovimentoOrcamentoSocial? tipo,
    double? valor,
    String? autorCpf,
    String? autorNome,
    String? motivo,
    String? comentario,
    String? descricao,
    String? projetoId,
    DateTime? dataHora,
  }) {
    return MovimentoOrcamentoSocial(
      id: id ?? this.id,
      tipo: tipo ?? this.tipo,
      valor: valor ?? this.valor,
      autorCpf: autorCpf ?? this.autorCpf,
      autorNome: autorNome ?? this.autorNome,
      motivo: motivo ?? this.motivo,
      comentario: comentario ?? this.comentario,
      descricao: descricao ?? this.descricao,
      projetoId: projetoId ?? this.projetoId,
      dataHora: dataHora ?? this.dataHora,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tipo': tipo.name,
      'valor': valor,
      'autorCpf': autorCpf,
      'autorNome': autorNome,
      'motivo': motivo,
      'comentario': comentario,
      'descricao': descricao,
      'projetoId': projetoId,
      'dataHora': dataHora.toIso8601String(),
    };
  }

  factory MovimentoOrcamentoSocial.fromJson(Map<String, dynamic> json) {
    final tipoRaw = (json['tipo'] as String? ?? 'doacao').trim();
    return MovimentoOrcamentoSocial(
      id: json['id'] as String? ?? '',
      tipo: TipoMovimentoOrcamentoSocial.values.firstWhere(
        (t) => t.name == tipoRaw,
        orElse: () => TipoMovimentoOrcamentoSocial.doacao,
      ),
      valor: (json['valor'] as num?)?.toDouble() ?? 0.0,
      autorCpf: json['autorCpf'] as String? ?? '',
      autorNome: json['autorNome'] as String? ?? '',
      motivo: json['motivo'] as String? ?? '',
      comentario: json['comentario'] as String? ?? '',
      descricao: json['descricao'] as String? ?? '',
      projetoId: json['projetoId'] as String? ?? '',
      dataHora:
          DateTime.tryParse(json['dataHora'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
