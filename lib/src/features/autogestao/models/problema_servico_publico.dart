/// Classificação dos problemas relatados na Gerência de um Serviço Público.
enum CategoriaProblemaServico {
  humano,
  tecnico,
  economico,
  infraestrutura,
}

enum StatusProblemaServico {
  aberto,
  emAnalise,
  encaminhadoAgora,
  resolvido,
}

/// Resposta pública e auditável em uma discussão de problema da Gerência.
class RespostaProblemaServico {
  final String id;
  final String autorCpf;
  final String autorNome;
  final String papelAutor;
  final String texto;
  final DateTime data;

  const RespostaProblemaServico({
    required this.id,
    required this.autorCpf,
    required this.autorNome,
    this.papelAutor = 'Cidadão',
    required this.texto,
    required this.data,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'autorCpf': autorCpf,
        'autorNome': autorNome,
        'papelAutor': papelAutor,
        'texto': texto,
        'data': data.toIso8601String(),
      };

  factory RespostaProblemaServico.fromJson(Map<String, dynamic> json) {
    return RespostaProblemaServico(
      id: json['id'] as String? ?? '',
      autorCpf: json['autorCpf'] as String? ?? '',
      autorNome: json['autorNome'] as String? ?? '',
      papelAutor: json['papelAutor'] as String? ?? 'Cidadão',
      texto: json['texto'] as String? ?? '',
      data: DateTime.tryParse(json['data'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

/// Registro público de problema humano, técnico, econômico ou de infraestrutura
/// ocorrido no uso de um Serviço Público, com opção de virar Projeto na Ágora.
class ProblemaServicoPublico {
  final String id;
  final String servicoPublicoId;
  final CategoriaProblemaServico categoria;
  final String titulo;
  final String descricao;
  final String autorCpf;
  final String autorNome;
  final String papelAutor;
  final StatusProblemaServico status;
  final String projetoAgoraId;
  final List<RespostaProblemaServico> respostas;
  final List<String> apoiadoresCpfs;
  final DateTime criadoEm;
  final DateTime atualizadaEm;
  final bool excluido;

  const ProblemaServicoPublico({
    required this.id,
    required this.servicoPublicoId,
    this.categoria = CategoriaProblemaServico.humano,
    required this.titulo,
    required this.descricao,
    required this.autorCpf,
    required this.autorNome,
    this.papelAutor = 'Cidadão',
    this.status = StatusProblemaServico.aberto,
    this.projetoAgoraId = '',
    this.respostas = const [],
    this.apoiadoresCpfs = const [],
    required this.criadoEm,
    required this.atualizadaEm,
    this.excluido = false,
  });

  String get rotuloCategoria => switch (categoria) {
        CategoriaProblemaServico.humano => 'Problema Humano',
        CategoriaProblemaServico.tecnico => 'Problema Técnico (Plataforma)',
        CategoriaProblemaServico.economico => 'Financiamento / Economia',
        CategoriaProblemaServico.infraestrutura => 'Infraestrutura Física',
      };

  String get rotuloStatus => switch (status) {
        StatusProblemaServico.aberto => 'Aberto',
        StatusProblemaServico.emAnalise => 'Em Análise',
        StatusProblemaServico.encaminhadoAgora => 'Em Votação na Ágora',
        StatusProblemaServico.resolvido => 'Resolvido',
      };

  ProblemaServicoPublico copyWith({
    CategoriaProblemaServico? categoria,
    String? titulo,
    String? descricao,
    StatusProblemaServico? status,
    String? projetoAgoraId,
    List<RespostaProblemaServico>? respostas,
    List<String>? apoiadoresCpfs,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return ProblemaServicoPublico(
      id: id,
      servicoPublicoId: servicoPublicoId,
      categoria: categoria ?? this.categoria,
      titulo: titulo ?? this.titulo,
      descricao: descricao ?? this.descricao,
      autorCpf: autorCpf,
      autorNome: autorNome,
      papelAutor: papelAutor,
      status: status ?? this.status,
      projetoAgoraId: projetoAgoraId ?? this.projetoAgoraId,
      respostas: respostas ?? this.respostas,
      apoiadoresCpfs: apoiadoresCpfs ?? this.apoiadoresCpfs,
      criadoEm: criadoEm,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'servicoPublicoId': servicoPublicoId,
        'categoria': categoria.name,
        'titulo': titulo,
        'descricao': descricao,
        'autorCpf': autorCpf,
        'autorNome': autorNome,
        'papelAutor': papelAutor,
        'status': status.name,
        'projetoAgoraId': projetoAgoraId,
        'respostas': respostas.map((r) => r.toJson()).toList(),
        'apoiadoresCpfs': apoiadoresCpfs,
        'criadoEm': criadoEm.toIso8601String(),
        'atualizadaEm': atualizadaEm.toIso8601String(),
        'excluido': excluido,
      };

  factory ProblemaServicoPublico.fromJson(Map<String, dynamic> json) {
    final criado =
        DateTime.tryParse(json['criadoEm'] as String? ?? '') ?? DateTime.now();
    return ProblemaServicoPublico(
      id: json['id'] as String? ?? '',
      servicoPublicoId: json['servicoPublicoId'] as String? ?? '',
      categoria: CategoriaProblemaServico.values.firstWhere(
        (e) => e.name == (json['categoria'] as String? ?? ''),
        orElse: () => CategoriaProblemaServico.humano,
      ),
      titulo: json['titulo'] as String? ?? '',
      descricao: json['descricao'] as String? ?? '',
      autorCpf: json['autorCpf'] as String? ?? '',
      autorNome: json['autorNome'] as String? ?? '',
      papelAutor: json['papelAutor'] as String? ?? 'Cidadão',
      status: StatusProblemaServico.values.firstWhere(
        (e) => e.name == (json['status'] as String? ?? ''),
        orElse: () => StatusProblemaServico.aberto,
      ),
      projetoAgoraId: json['projetoAgoraId'] as String? ?? '',
      respostas: (json['respostas'] as List<dynamic>?)
              ?.map(
                (e) =>
                    RespostaProblemaServico.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const [],
      apoiadoresCpfs: (json['apoiadoresCpfs'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      criadoEm: criado,
      atualizadaEm:
          DateTime.tryParse(json['atualizadaEm'] as String? ?? '') ?? criado,
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}
