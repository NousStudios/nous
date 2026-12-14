enum StatusDemandaServico {
  aberta,
  emAtendimento,
  concluida,
  cancelada,
}

/// Demanda genérica de atendimento/serviço utilizada pelas áreas públicas
/// que herdam o motor universal da Trindade (ex.: Veterinário, Saneamento,
/// Balcão de Empregos, Justiça, Cultura, Meio Ambiente, etc.).
class DemandaServicoPublico {
  final String id;
  final String servicoPublicoId;
  final String titulo;
  final String descricao;
  final String localResumo;
  final String solicitanteCpf;
  final String solicitanteNome;
  final String prestadorCpf;
  final String prestadorNome;
  final String perfilProfissionalId;
  final String pastaFinanciadoraId;
  final StatusDemandaServico status;
  final String resumoConclusao;
  final DateTime criadaEm;
  final DateTime atualizadaEm;
  final bool excluido;

  const DemandaServicoPublico({
    required this.id,
    required this.servicoPublicoId,
    required this.titulo,
    required this.descricao,
    this.localResumo = '',
    required this.solicitanteCpf,
    required this.solicitanteNome,
    this.prestadorCpf = '',
    this.prestadorNome = '',
    this.perfilProfissionalId = '',
    this.pastaFinanciadoraId = '',
    this.status = StatusDemandaServico.aberta,
    this.resumoConclusao = '',
    required this.criadaEm,
    required this.atualizadaEm,
    this.excluido = false,
  });

  String get rotuloStatus => switch (status) {
        StatusDemandaServico.aberta => 'Aberta',
        StatusDemandaServico.emAtendimento => 'Em Atendimento',
        StatusDemandaServico.concluida => 'Concluída',
        StatusDemandaServico.cancelada => 'Cancelada',
      };

  DemandaServicoPublico copyWith({
    String? titulo,
    String? descricao,
    String? localResumo,
    String? prestadorCpf,
    String? prestadorNome,
    String? perfilProfissionalId,
    String? pastaFinanciadoraId,
    StatusDemandaServico? status,
    String? resumoConclusao,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return DemandaServicoPublico(
      id: id,
      servicoPublicoId: servicoPublicoId,
      titulo: titulo ?? this.titulo,
      descricao: descricao ?? this.descricao,
      localResumo: localResumo ?? this.localResumo,
      solicitanteCpf: solicitanteCpf,
      solicitanteNome: solicitanteNome,
      prestadorCpf: prestadorCpf ?? this.prestadorCpf,
      prestadorNome: prestadorNome ?? this.prestadorNome,
      perfilProfissionalId: perfilProfissionalId ?? this.perfilProfissionalId,
      pastaFinanciadoraId: pastaFinanciadoraId ?? this.pastaFinanciadoraId,
      status: status ?? this.status,
      resumoConclusao: resumoConclusao ?? this.resumoConclusao,
      criadaEm: criadaEm,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'servicoPublicoId': servicoPublicoId,
        'titulo': titulo,
        'descricao': descricao,
        'localResumo': localResumo,
        'solicitanteCpf': solicitanteCpf,
        'solicitanteNome': solicitanteNome,
        'prestadorCpf': prestadorCpf,
        'prestadorNome': prestadorNome,
        'perfilProfissionalId': perfilProfissionalId,
        'pastaFinanciadoraId': pastaFinanciadoraId,
        'status': status.name,
        'resumoConclusao': resumoConclusao,
        'criadaEm': criadaEm.toIso8601String(),
        'atualizadaEm': atualizadaEm.toIso8601String(),
        'excluido': excluido,
      };

  factory DemandaServicoPublico.fromJson(Map<String, dynamic> json) {
    final criada =
        DateTime.tryParse(json['criadaEm'] as String? ?? '') ?? DateTime.now();
    return DemandaServicoPublico(
      id: json['id'] as String? ?? '',
      servicoPublicoId: json['servicoPublicoId'] as String? ?? '',
      titulo: json['titulo'] as String? ?? '',
      descricao: json['descricao'] as String? ?? '',
      localResumo: json['localResumo'] as String? ?? '',
      solicitanteCpf: json['solicitanteCpf'] as String? ?? '',
      solicitanteNome: json['solicitanteNome'] as String? ?? '',
      prestadorCpf: json['prestadorCpf'] as String? ?? '',
      prestadorNome: json['prestadorNome'] as String? ?? '',
      perfilProfissionalId: json['perfilProfissionalId'] as String? ?? '',
      pastaFinanciadoraId: json['pastaFinanciadoraId'] as String? ?? '',
      status: StatusDemandaServico.values.firstWhere(
        (e) => e.name == (json['status'] as String? ?? ''),
        orElse: () => StatusDemandaServico.aberta,
      ),
      resumoConclusao: json['resumoConclusao'] as String? ?? '',
      criadaEm: criada,
      atualizadaEm:
          DateTime.tryParse(json['atualizadaEm'] as String? ?? '') ?? criada,
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}
