import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido_componentes.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';

export 'package:nous/src/features/autogestao/educacao/models/curso_autogerido_componentes.dart';
/// Curso livre e autogerido na Educação do Nous.
class CursoAutogerido {
  final String id;
  final String titulo;
  final String tema;
  final String descricao;
  final String professorCpf;
  final String professorNome;
  final String perfilProfissionalId;
  final String perfilProfissionalNome;
  final String projetoVinculadoId;
  final ModeloFinanciamentoCurso modeloFinanciamento;
  final String pastaFinanciadoraId;
  final String pastaFinanciadoraNome;
  final double valorCurso;
  final double remuneracaoProfessor;
  final String contratoProfessorResumo;
  final List<ModuloCurso> modulos;
  final List<EventoCalendarioCurso> eventosCalendario;
  final List<String> alunosMatriculadosCpfs;
  final Map<String, String> nomesAlunosPorCpf;
  final List<String> alunosPendentesCpfs;
  final Map<String, String> nomesAlunosPendentesPorCpf;
  final List<NotaAvaliacaoAluno> notasPrivadas;
  final List<RelatorioTurmaCurso> relatoriosTurma;
  final List<AvaliacaoServicoPublico> avaliacoesCurso;
  final List<CanalForumCurso> canaisForum;
  final List<CargoCurso> cargosCurso;
  final Map<String, String> cargosPorAlunoCpf;
  final List<LivroBibliografiaCurso> bibliografia;
  final String topicoForumId;
  final bool ativo;
  final DateTime criadoEm;
  final DateTime atualizadaEm;
  final bool excluido;

  const CursoAutogerido({
    required this.id,
    required this.titulo,
    this.tema = 'Geral',
    required this.descricao,
    required this.professorCpf,
    required this.professorNome,
    this.perfilProfissionalId = '',
    this.perfilProfissionalNome = '',
    this.projetoVinculadoId = '',
    this.modeloFinanciamento = ModeloFinanciamentoCurso.gratuitoVoluntario,
    this.pastaFinanciadoraId = '',
    this.pastaFinanciadoraNome = '',
    this.valorCurso = 0.0,
    this.remuneracaoProfessor = 0.0,
    this.contratoProfessorResumo = '',
    this.modulos = const [],
    this.eventosCalendario = const [],
    this.alunosMatriculadosCpfs = const [],
    this.nomesAlunosPorCpf = const {},
    this.alunosPendentesCpfs = const [],
    this.nomesAlunosPendentesPorCpf = const {},
    this.notasPrivadas = const [],
    this.relatoriosTurma = const [],
    this.avaliacoesCurso = const [],
    this.canaisForum = const [],
    this.cargosCurso = const [],
    this.cargosPorAlunoCpf = const {},
    this.bibliografia = const [],
    this.topicoForumId = '',
    this.ativo = true,
    required this.criadoEm,
    required this.atualizadaEm,
    this.excluido = false,
  });

  String get rotuloFinanciamento => switch (modeloFinanciamento) {
        ModeloFinanciamentoCurso.gratuitoVoluntario => 'Gratuito / Voluntário',
        ModeloFinanciamentoCurso.financiadoPasta => 'Financiado por Pasta',
        ModeloFinanciamentoCurso.pagoDireto => 'Pagamento Direto',
        ModeloFinanciamentoCurso.misto => 'Misto (Pasta + Direto)',
      };

  static const List<CanalForumCurso> canaisForumPadrao = [
    CanalForumCurso(
      id: 'geral',
      nome: 'geral',
      descricao: 'Conversa aberta e convivência da turma',
    ),
    CanalForumCurso(
      id: 'avisos',
      nome: 'avisos',
      descricao: 'Comunicados, cronograma e orientações',
    ),
    CanalForumCurso(
      id: 'duvidas',
      nome: 'duvidas',
      descricao: 'Perguntas sobre aulas, leituras e atividades',
    ),
    CanalForumCurso(
      id: 'materiais',
      nome: 'materiais',
      descricao: 'Links, bibliografia e referências extras',
    ),
    CanalForumCurso(
      id: 'apresentacao',
      nome: 'apresentacao',
      descricao: 'Apresente-se para os colegas da turma',
    ),
  ];

  List<CanalForumCurso> get canaisForumAtivos {
    if (canaisForum.isEmpty) return canaisForumPadrao;
    final ativos = canaisForum.where((c) => !c.excluido).toList();
    return ativos.isNotEmpty ? ativos : canaisForumPadrao;
  }

  List<CargoCurso> get cargosCursoAtivos =>
      cargosCurso.where((c) => !c.excluido).toList();

  List<LivroBibliografiaCurso> get bibliografiaAtiva =>
      bibliografia.where((b) => !b.excluido).toList();

  CargoCurso? cargoDoUsuario(String cpf) {
    final norm = ValidadoresDocumentosBr.normalizarCpf(cpf);
    if (norm.isEmpty) return null;
    final cargoId = cargosPorAlunoCpf[norm] ?? '';
    if (cargoId.isEmpty) return null;
    return cargosCursoAtivos.where((c) => c.id == cargoId).firstOrNull;
  }

  bool ehProfessorUsuario(String cpf) {
    final norm = ValidadoresDocumentosBr.normalizarCpf(cpf);
    return norm.isNotEmpty &&
        norm == ValidadoresDocumentosBr.normalizarCpf(professorCpf);
  }

  bool usuarioPodeCriarCanais(String cpf) =>
      ehProfessorUsuario(cpf) || (cargoDoUsuario(cpf)?.podeCriarCanais ?? false);

  bool usuarioPodeEditarCanais(String cpf) =>
      ehProfessorUsuario(cpf) || (cargoDoUsuario(cpf)?.podeEditarCanais ?? false);

  bool usuarioPodeExcluirCanais(String cpf) =>
      ehProfessorUsuario(cpf) || (cargoDoUsuario(cpf)?.podeExcluirCanais ?? false);

  bool usuarioPodeGerenciarCargos(String cpf) =>
      ehProfessorUsuario(cpf) ||
      (cargoDoUsuario(cpf)?.podeGerenciarCargos ?? false);

  int get totalAulas =>
      modulos.fold<int>(0, (acc, m) => acc + m.aulas.length);

  double progressoDoAluno(String cpf) {
    final total = totalAulas;
    if (total == 0) return 0.0;
    var concluidas = 0;
    for (final m in modulos) {
      for (final a in m.aulas) {
        if (a.estaConcluidaPor(cpf)) concluidas++;
      }
    }
    return concluidas / total;
  }

  bool alunoEstaMatriculado(String cpf) {
    final norm = ValidadoresDocumentosBr.normalizarCpf(cpf);
    return norm.isNotEmpty &&
        alunosMatriculadosCpfs.any(
          (c) => ValidadoresDocumentosBr.normalizarCpf(c) == norm,
        );
  }

  bool alunoEstaPendente(String cpf) {
    final norm = ValidadoresDocumentosBr.normalizarCpf(cpf);
    return norm.isNotEmpty &&
        !alunoEstaMatriculado(norm) &&
        alunosPendentesCpfs.any(
          (c) => ValidadoresDocumentosBr.normalizarCpf(c) == norm,
        );
  }

  /// Retorna estritamente as notas autorizadas para o visualizador:
  /// - Professor do curso vê todas as notas da turma;
  /// - Aluno vê SOMENTE as próprias notas;
  /// - Terceiros recebem lista vazia (sigilo).
  List<NotaAvaliacaoAluno> notasVisiveisPara(String cpfVisualizador) {
    final norm = ValidadoresDocumentosBr.normalizarCpf(cpfVisualizador);
    if (norm.isEmpty) return const [];
    if (ValidadoresDocumentosBr.normalizarCpf(professorCpf) == norm) {
      return notasPrivadas;
    }
    return notasPrivadas
        .where((n) => ValidadoresDocumentosBr.normalizarCpf(n.alunoCpf) == norm)
        .toList();
  }

  /// Versão sanitizada para transmissão em rede local ou exibição pública,
  /// preservando apenas notas do destinatário autorizado.
  CursoAutogerido sanitizarParaVisualizador(String? cpfDestinatario) {
    if (cpfDestinatario == null || cpfDestinatario.trim().isEmpty) {
      return copyWith(notasPrivadas: const []);
    }
    return copyWith(notasPrivadas: notasVisiveisPara(cpfDestinatario));
  }

  double get notaMedia {
    if (avaliacoesCurso.isEmpty) return 0.0;
    final soma = avaliacoesCurso.fold<int>(0, (acc, a) => acc + a.nota);
    return soma / avaliacoesCurso.length;
  }

  CursoAutogerido copyWith({
    String? titulo,
    String? tema,
    String? descricao,
    String? perfilProfissionalId,
    String? perfilProfissionalNome,
    String? projetoVinculadoId,
    ModeloFinanciamentoCurso? modeloFinanciamento,
    String? pastaFinanciadoraId,
    String? pastaFinanciadoraNome,
    double? valorCurso,
    double? remuneracaoProfessor,
    String? contratoProfessorResumo,
    List<ModuloCurso>? modulos,
    List<EventoCalendarioCurso>? eventosCalendario,
    List<String>? alunosMatriculadosCpfs,
    Map<String, String>? nomesAlunosPorCpf,
    List<String>? alunosPendentesCpfs,
    Map<String, String>? nomesAlunosPendentesPorCpf,
    List<NotaAvaliacaoAluno>? notasPrivadas,
    List<RelatorioTurmaCurso>? relatoriosTurma,
    List<AvaliacaoServicoPublico>? avaliacoesCurso,
    List<CanalForumCurso>? canaisForum,
    List<CargoCurso>? cargosCurso,
    Map<String, String>? cargosPorAlunoCpf,
    List<LivroBibliografiaCurso>? bibliografia,
    String? topicoForumId,
    bool? ativo,
    DateTime? atualizadaEm,
    bool? excluido,
  }) {
    return CursoAutogerido(
      id: id,
      titulo: titulo ?? this.titulo,
      tema: tema ?? this.tema,
      descricao: descricao ?? this.descricao,
      professorCpf: professorCpf,
      professorNome: professorNome,
      perfilProfissionalId: perfilProfissionalId ?? this.perfilProfissionalId,
      perfilProfissionalNome:
          perfilProfissionalNome ?? this.perfilProfissionalNome,
      projetoVinculadoId: projetoVinculadoId ?? this.projetoVinculadoId,
      modeloFinanciamento: modeloFinanciamento ?? this.modeloFinanciamento,
      pastaFinanciadoraId: pastaFinanciadoraId ?? this.pastaFinanciadoraId,
      pastaFinanciadoraNome:
          pastaFinanciadoraNome ?? this.pastaFinanciadoraNome,
      valorCurso: valorCurso ?? this.valorCurso,
      remuneracaoProfessor: remuneracaoProfessor ?? this.remuneracaoProfessor,
      contratoProfessorResumo:
          contratoProfessorResumo ?? this.contratoProfessorResumo,
      modulos: modulos ?? this.modulos,
      eventosCalendario: eventosCalendario ?? this.eventosCalendario,
      alunosMatriculadosCpfs:
          alunosMatriculadosCpfs ?? this.alunosMatriculadosCpfs,
      nomesAlunosPorCpf: nomesAlunosPorCpf ?? this.nomesAlunosPorCpf,
      alunosPendentesCpfs: alunosPendentesCpfs ?? this.alunosPendentesCpfs,
      nomesAlunosPendentesPorCpf:
          nomesAlunosPendentesPorCpf ?? this.nomesAlunosPendentesPorCpf,
      notasPrivadas: notasPrivadas ?? this.notasPrivadas,
      relatoriosTurma: relatoriosTurma ?? this.relatoriosTurma,
      avaliacoesCurso: avaliacoesCurso ?? this.avaliacoesCurso,
      canaisForum: canaisForum ?? this.canaisForum,
      cargosCurso: cargosCurso ?? this.cargosCurso,
      cargosPorAlunoCpf: cargosPorAlunoCpf ?? this.cargosPorAlunoCpf,
      bibliografia: bibliografia ?? this.bibliografia,
      topicoForumId: topicoForumId ?? this.topicoForumId,
      ativo: ativo ?? this.ativo,
      criadoEm: criadoEm,
      atualizadaEm: atualizadaEm ?? this.atualizadaEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'titulo': titulo,
        'tema': tema,
        'descricao': descricao,
        'professorCpf': professorCpf,
        'professorNome': professorNome,
        'perfilProfissionalId': perfilProfissionalId,
        'perfilProfissionalNome': perfilProfissionalNome,
        'projetoVinculadoId': projetoVinculadoId,
        'modeloFinanciamento': modeloFinanciamento.name,
        'pastaFinanciadoraId': pastaFinanciadoraId,
        'pastaFinanciadoraNome': pastaFinanciadoraNome,
        'valorCurso': valorCurso,
        'remuneracaoProfessor': remuneracaoProfessor,
        'contratoProfessorResumo': contratoProfessorResumo,
        'modulos': modulos.map((m) => m.toJson()).toList(),
        'eventosCalendario': eventosCalendario.map((e) => e.toJson()).toList(),
        'alunosMatriculadosCpfs': alunosMatriculadosCpfs,
        'nomesAlunosPorCpf': nomesAlunosPorCpf,
        'alunosPendentesCpfs': alunosPendentesCpfs,
        'nomesAlunosPendentesPorCpf': nomesAlunosPendentesPorCpf,
        'notasPrivadas': notasPrivadas.map((n) => n.toJson()).toList(),
        'relatoriosTurma': relatoriosTurma.map((r) => r.toJson()).toList(),
        'avaliacoesCurso': avaliacoesCurso.map((a) => a.toJson()).toList(),
        'canaisForum': canaisForum.map((c) => c.toJson()).toList(),
        'cargosCurso': cargosCurso.map((c) => c.toJson()).toList(),
        'cargosPorAlunoCpf': cargosPorAlunoCpf,
        'bibliografia': bibliografia.map((b) => b.toJson()).toList(),
        'topicoForumId': topicoForumId,
        'ativo': ativo,
        'criadoEm': criadoEm.toIso8601String(),
        'atualizadaEm': atualizadaEm.toIso8601String(),
        'excluido': excluido,
      };

  factory CursoAutogerido.fromJson(Map<String, dynamic> json) {
    final criado =
        DateTime.tryParse(json['criadoEm'] as String? ?? '') ?? DateTime.now();
    final nomesRaw = json['nomesAlunosPorCpf'] as Map<String, dynamic>? ?? {};
    final nomesPendentesRaw =
        json['nomesAlunosPendentesPorCpf'] as Map<String, dynamic>? ?? {};
    return CursoAutogerido(
      id: json['id'] as String? ?? '',
      titulo: json['titulo'] as String? ?? '',
      tema: json['tema'] as String? ?? 'Geral',
      descricao: json['descricao'] as String? ?? '',
      professorCpf: json['professorCpf'] as String? ?? '',
      professorNome: json['professorNome'] as String? ?? '',
      perfilProfissionalId: json['perfilProfissionalId'] as String? ?? '',
      perfilProfissionalNome: json['perfilProfissionalNome'] as String? ?? '',
      projetoVinculadoId: json['projetoVinculadoId'] as String? ?? '',
      modeloFinanciamento: ModeloFinanciamentoCurso.values.firstWhere(
        (e) => e.name == (json['modeloFinanciamento'] as String? ?? ''),
        orElse: () => ModeloFinanciamentoCurso.gratuitoVoluntario,
      ),
      pastaFinanciadoraId: json['pastaFinanciadoraId'] as String? ?? '',
      pastaFinanciadoraNome: json['pastaFinanciadoraNome'] as String? ?? '',
      valorCurso: (json['valorCurso'] as num?)?.toDouble() ?? 0.0,
      remuneracaoProfessor:
          (json['remuneracaoProfessor'] as num?)?.toDouble() ?? 0.0,
      contratoProfessorResumo: json['contratoProfessorResumo'] as String? ?? '',
      modulos: (json['modulos'] as List<dynamic>?)
              ?.map((e) => ModuloCurso.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      eventosCalendario: (json['eventosCalendario'] as List<dynamic>?)
              ?.map(
                (e) =>
                    EventoCalendarioCurso.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const [],
      alunosMatriculadosCpfs: (json['alunosMatriculadosCpfs'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      nomesAlunosPorCpf: nomesRaw.map((k, v) => MapEntry(k, v.toString())),
      alunosPendentesCpfs: (json['alunosPendentesCpfs'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      nomesAlunosPendentesPorCpf:
          nomesPendentesRaw.map((k, v) => MapEntry(k, v.toString())),
      notasPrivadas: (json['notasPrivadas'] as List<dynamic>?)
              ?.map(
                (e) => NotaAvaliacaoAluno.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const [],
      relatoriosTurma: (json['relatoriosTurma'] as List<dynamic>?)
              ?.map(
                (e) => RelatorioTurmaCurso.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const [],
      avaliacoesCurso: (json['avaliacoesCurso'] as List<dynamic>?)
              ?.map(
                (e) =>
                    AvaliacaoServicoPublico.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const [],
      canaisForum: (json['canaisForum'] as List<dynamic>?)
              ?.map((e) => CanalForumCurso.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      cargosCurso: (json['cargosCurso'] as List<dynamic>?)
              ?.map((e) => CargoCurso.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      cargosPorAlunoCpf:
          (json['cargosPorAlunoCpf'] as Map<String, dynamic>? ?? const {})
              .map((k, v) => MapEntry(k.toString(), v.toString())),
      bibliografia: (json['bibliografia'] as List<dynamic>?)
              ?.map(
                (e) =>
                    LivroBibliografiaCurso.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const [],
      topicoForumId: json['topicoForumId'] as String? ?? '',
      ativo: json['ativo'] as bool? ?? true,
      criadoEm: criado,
      atualizadaEm:
          DateTime.tryParse(json['atualizadaEm'] as String? ?? '') ?? criado,
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}
