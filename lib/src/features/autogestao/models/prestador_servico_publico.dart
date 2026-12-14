/// Modalidade econômica transparente de atuação do prestador de Serviço Público.
enum TipoVinculoServicoPublico {
  voluntario,
  remuneradoPasta,
  remuneradoDireto,
  misto,
}

/// Avaliação transparente deixada por alunos, pacientes ou cidadãos.
class AvaliacaoServicoPublico {
  final String id;
  final String autorCpf;
  final String autorNome;
  final int nota;
  final String comentario;
  final DateTime data;

  const AvaliacaoServicoPublico({
    required this.id,
    required this.autorCpf,
    required this.autorNome,
    required this.nota,
    this.comentario = '',
    required this.data,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'autorCpf': autorCpf,
        'autorNome': autorNome,
        'nota': nota,
        'comentario': comentario,
        'data': data.toIso8601String(),
      };

  factory AvaliacaoServicoPublico.fromJson(Map<String, dynamic> json) {
    return AvaliacaoServicoPublico(
      id: json['id'] as String? ?? '',
      autorCpf: json['autorCpf'] as String? ?? '',
      autorNome: json['autorNome'] as String? ?? '',
      nota: (json['nota'] as num?)?.toInt().clamp(1, 5) ?? 5,
      comentario: json['comentario'] as String? ?? '',
      data: DateTime.tryParse(json['data'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

/// Cadastro soberano de um prestador habilitado em uma área de Serviço Público
/// (ex.: Professor em Educação, Médico em Saúde), sempre vinculado ao seu
/// Perfil Profissional e exposto com transparência na Gerência.
class PrestadorServicoPublico {
  final String id;
  final String servicoPublicoId;
  final String cpf;
  final String nome;
  final String perfilProfissionalId;
  final String perfilProfissionalNome;
  final String cnpj;
  final String cargo;
  final String especialidade;
  final String numeroRegistroOficial;
  final List<String> documentosComprobatorios;
  final String qualificacaoResumo;
  final TipoVinculoServicoPublico tipoVinculo;
  final String pastaFinanciadoraId;
  final String pastaFinanciadoraNome;
  final double valorRemuneracaoMensal;
  final String contratoResumo;
  final List<AvaliacaoServicoPublico> avaliacoes;
  final bool ativo;
  final DateTime criadoEm;
  final DateTime atualizadaEm;
  final bool excluido;

  const PrestadorServicoPublico({
    required this.id,
    required this.servicoPublicoId,
    required this.cpf,
    required this.nome,
    this.perfilProfissionalId = '',
    this.perfilProfissionalNome = '',
    this.cnpj = '',
    required this.cargo,
    this.especialidade = '',
    this.numeroRegistroOficial = '',
    this.documentosComprobatorios = const [],
    this.qualificacaoResumo = '',
    this.tipoVinculo = TipoVinculoServicoPublico.voluntario,
    this.pastaFinanciadoraId = '',
    this.pastaFinanciadoraNome = '',
    this.valorRemuneracaoMensal = 0.0,
    this.contratoResumo = '',
    this.avaliacoes = const [],
    this.ativo = true,
    required this.criadoEm,
    required this.atualizadaEm,
    this.excluido = false,
  });

  double get notaMedia {
    if (avaliacoes.isEmpty) return 0.0;
    final soma = avaliacoes.fold<int>(0, (acc, a) => acc + a.nota);
    return soma / avaliacoes.length;
  }

  String get rotuloVinculo => switch (tipoVinculo) {
        TipoVinculoServicoPublico.voluntario => 'Voluntário',
        TipoVinculoServicoPublico.remuneradoPasta => 'Financiado por Pasta',
        TipoVinculoServicoPublico.remuneradoDireto => 'Remuneração Direta',
        TipoVinculoServicoPublico.misto => 'Misto (Pasta + Direto)',
      };

  PrestadorServicoPublico copyWith({
    String? nome,
    String? perfilProfissionalId,
    String? perfilProfissionalNome,
    String? cnpj,
    String? cargo,
    String? especialidade,
    String? numeroRegistroOficial,
    List<String>? documentosComprobatorios,
    String? qualificacaoResumo,
    TipoVinculoServicoPublico? tipoVinculo,
    String? pastaFinanciadoraId,
    String? pastaFinanciadoraNome,
    double? valorRemuneracaoMensal,
    String? contratoResumo,
    List<AvaliacaoServicoPublico>? avaliacoes,
    bool? ativo,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return PrestadorServicoPublico(
      id: id,
      servicoPublicoId: servicoPublicoId,
      cpf: cpf,
      nome: nome ?? this.nome,
      perfilProfissionalId: perfilProfissionalId ?? this.perfilProfissionalId,
      perfilProfissionalNome:
          perfilProfissionalNome ?? this.perfilProfissionalNome,
      cnpj: cnpj ?? this.cnpj,
      cargo: cargo ?? this.cargo,
      especialidade: especialidade ?? this.especialidade,
      numeroRegistroOficial:
          numeroRegistroOficial ?? this.numeroRegistroOficial,
      documentosComprobatorios:
          documentosComprobatorios ?? this.documentosComprobatorios,
      qualificacaoResumo: qualificacaoResumo ?? this.qualificacaoResumo,
      tipoVinculo: tipoVinculo ?? this.tipoVinculo,
      pastaFinanciadoraId: pastaFinanciadoraId ?? this.pastaFinanciadoraId,
      pastaFinanciadoraNome:
          pastaFinanciadoraNome ?? this.pastaFinanciadoraNome,
      valorRemuneracaoMensal:
          valorRemuneracaoMensal ?? this.valorRemuneracaoMensal,
      contratoResumo: contratoResumo ?? this.contratoResumo,
      avaliacoes: avaliacoes ?? this.avaliacoes,
      ativo: ativo ?? this.ativo,
      criadoEm: criadoEm,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'servicoPublicoId': servicoPublicoId,
        'cpf': cpf,
        'nome': nome,
        'perfilProfissionalId': perfilProfissionalId,
        'perfilProfissionalNome': perfilProfissionalNome,
        'cnpj': cnpj,
        'cargo': cargo,
        'especialidade': especialidade,
        'numeroRegistroOficial': numeroRegistroOficial,
        'documentosComprobatorios': documentosComprobatorios,
        'qualificacaoResumo': qualificacaoResumo,
        'tipoVinculo': tipoVinculo.name,
        'pastaFinanciadoraId': pastaFinanciadoraId,
        'pastaFinanciadoraNome': pastaFinanciadoraNome,
        'valorRemuneracaoMensal': valorRemuneracaoMensal,
        'contratoResumo': contratoResumo,
        'avaliacoes': avaliacoes.map((a) => a.toJson()).toList(),
        'ativo': ativo,
        'criadoEm': criadoEm.toIso8601String(),
        'atualizadaEm': atualizadaEm.toIso8601String(),
        'excluido': excluido,
      };

  factory PrestadorServicoPublico.fromJson(Map<String, dynamic> json) {
    final criado =
        DateTime.tryParse(json['criadoEm'] as String? ?? '') ?? DateTime.now();
    return PrestadorServicoPublico(
      id: json['id'] as String? ?? '',
      servicoPublicoId: json['servicoPublicoId'] as String? ?? '',
      cpf: json['cpf'] as String? ?? '',
      nome: json['nome'] as String? ?? '',
      perfilProfissionalId: json['perfilProfissionalId'] as String? ?? '',
      perfilProfissionalNome: json['perfilProfissionalNome'] as String? ?? '',
      cnpj: json['cnpj'] as String? ?? '',
      cargo: json['cargo'] as String? ?? '',
      especialidade: json['especialidade'] as String? ?? '',
      numeroRegistroOficial: json['numeroRegistroOficial'] as String? ?? '',
      documentosComprobatorios:
          (json['documentosComprobatorios'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              const [],
      qualificacaoResumo: json['qualificacaoResumo'] as String? ?? '',
      tipoVinculo: TipoVinculoServicoPublico.values.firstWhere(
        (e) => e.name == (json['tipoVinculo'] as String? ?? ''),
        orElse: () => TipoVinculoServicoPublico.voluntario,
      ),
      pastaFinanciadoraId: json['pastaFinanciadoraId'] as String? ?? '',
      pastaFinanciadoraNome: json['pastaFinanciadoraNome'] as String? ?? '',
      valorRemuneracaoMensal:
          (json['valorRemuneracaoMensal'] as num?)?.toDouble() ?? 0.0,
      contratoResumo: json['contratoResumo'] as String? ?? '',
      avaliacoes: (json['avaliacoes'] as List<dynamic>?)
              ?.map(
                (e) =>
                    AvaliacaoServicoPublico.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const [],
      ativo: json['ativo'] as bool? ?? true,
      criadoEm: criado,
      atualizadaEm:
          DateTime.tryParse(json['atualizadaEm'] as String? ?? '') ?? criado,
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}
