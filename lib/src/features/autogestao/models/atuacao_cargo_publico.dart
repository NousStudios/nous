/// Tipos padronizados de atuação pública vinculada a um cargo no Nous.
enum TipoAtuacaoCargo {
  cargoAssumido,
  cursoCriado,
  aulaMinistrada,
  relatorioTurma,
  atendimentoSaude,
  plantaoAgenda,
  problemaResolvido,
  servicoPrestado,
}

/// Registro público e auditável da atuação de um cidadão ou perfil profissional
/// em um cargo (Professor, Médico, Coordenador, Sócio, etc.).
///
/// Regra de Sigilo: nunca armazena dados clínicos de pacientes ou notas
/// individuais de alunos — apenas o lastro público da atividade exercida.
class AtuacaoCargoPublico {
  final String id;
  final String cpfProfissional;
  final String nomeProfissional;
  final String perfilProfissionalId;
  final String perfilProfissionalNome;
  final String cargoTitulo;
  final String areaServicoId;
  final String areaServicoTitulo;
  final TipoAtuacaoCargo tipo;
  final String resumoPublico;
  final String referenciaEntidadeId;
  final double? notaAvaliacao;
  final DateTime criadaEm;
  final DateTime atualizadaEm;
  final bool excluido;

  const AtuacaoCargoPublico({
    required this.id,
    required this.cpfProfissional,
    required this.nomeProfissional,
    this.perfilProfissionalId = '',
    this.perfilProfissionalNome = '',
    required this.cargoTitulo,
    this.areaServicoId = '',
    this.areaServicoTitulo = '',
    this.tipo = TipoAtuacaoCargo.servicoPrestado,
    required this.resumoPublico,
    this.referenciaEntidadeId = '',
    this.notaAvaliacao,
    required this.criadaEm,
    required this.atualizadaEm,
    this.excluido = false,
  });

  AtuacaoCargoPublico copyWith({
    String? nomeProfissional,
    String? perfilProfissionalId,
    String? perfilProfissionalNome,
    String? cargoTitulo,
    String? areaServicoId,
    String? areaServicoTitulo,
    TipoAtuacaoCargo? tipo,
    String? resumoPublico,
    String? referenciaEntidadeId,
    double? notaAvaliacao,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return AtuacaoCargoPublico(
      id: id,
      cpfProfissional: cpfProfissional,
      nomeProfissional: nomeProfissional ?? this.nomeProfissional,
      perfilProfissionalId: perfilProfissionalId ?? this.perfilProfissionalId,
      perfilProfissionalNome:
          perfilProfissionalNome ?? this.perfilProfissionalNome,
      cargoTitulo: cargoTitulo ?? this.cargoTitulo,
      areaServicoId: areaServicoId ?? this.areaServicoId,
      areaServicoTitulo: areaServicoTitulo ?? this.areaServicoTitulo,
      tipo: tipo ?? this.tipo,
      resumoPublico: resumoPublico ?? this.resumoPublico,
      referenciaEntidadeId: referenciaEntidadeId ?? this.referenciaEntidadeId,
      notaAvaliacao: notaAvaliacao ?? this.notaAvaliacao,
      criadaEm: criadaEm,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'cpfProfissional': cpfProfissional,
        'nomeProfissional': nomeProfissional,
        'perfilProfissionalId': perfilProfissionalId,
        'perfilProfissionalNome': perfilProfissionalNome,
        'cargoTitulo': cargoTitulo,
        'areaServicoId': areaServicoId,
        'areaServicoTitulo': areaServicoTitulo,
        'tipo': tipo.name,
        'resumoPublico': resumoPublico,
        'referenciaEntidadeId': referenciaEntidadeId,
        if (notaAvaliacao != null) 'notaAvaliacao': notaAvaliacao,
        'criadaEm': criadaEm.toIso8601String(),
        'atualizadaEm': atualizadaEm.toIso8601String(),
        'excluido': excluido,
      };

  factory AtuacaoCargoPublico.fromJson(Map<String, dynamic> json) {
    final criada =
        DateTime.tryParse(json['criadaEm'] as String? ?? '') ?? DateTime.now();
    return AtuacaoCargoPublico(
      id: json['id'] as String? ?? '',
      cpfProfissional: json['cpfProfissional'] as String? ?? '',
      nomeProfissional: json['nomeProfissional'] as String? ?? '',
      perfilProfissionalId: json['perfilProfissionalId'] as String? ?? '',
      perfilProfissionalNome: json['perfilProfissionalNome'] as String? ?? '',
      cargoTitulo: json['cargoTitulo'] as String? ?? '',
      areaServicoId: json['areaServicoId'] as String? ?? '',
      areaServicoTitulo: json['areaServicoTitulo'] as String? ?? '',
      tipo: TipoAtuacaoCargo.values.firstWhere(
        (e) => e.name == (json['tipo'] as String? ?? ''),
        orElse: () => TipoAtuacaoCargo.servicoPrestado,
      ),
      resumoPublico: json['resumoPublico'] as String? ?? '',
      referenciaEntidadeId: json['referenciaEntidadeId'] as String? ?? '',
      notaAvaliacao: (json['notaAvaliacao'] as num?)?.toDouble(),
      criadaEm: criada,
      atualizadaEm:
          DateTime.tryParse(json['atualizadaEm'] as String? ?? '') ?? criada,
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}
