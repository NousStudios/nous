import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';

/// Livro ou material PDF cadastrado na aba Bibliografia de um curso/projeto.
class LivroBibliografiaCurso {
  final String id;
  final String titulo;
  final String autor;
  final String descricao;
  final String caminhoRelativo;
  final int totalPalavras;
  final int totalPaginas;
  final bool obrigatorio;
  final DateTime adicionadoEm;
  final bool excluido;

  const LivroBibliografiaCurso({
    required this.id,
    required this.titulo,
    this.autor = '',
    this.descricao = '',
    required this.caminhoRelativo,
    this.totalPalavras = 0,
    this.totalPaginas = 0,
    this.obrigatorio = true,
    required this.adicionadoEm,
    this.excluido = false,
  });

  LivroBibliografiaCurso copyWith({
    String? titulo,
    String? autor,
    String? descricao,
    String? caminhoRelativo,
    int? totalPalavras,
    int? totalPaginas,
    bool? obrigatorio,
    bool? excluido,
  }) {
    return LivroBibliografiaCurso(
      id: id,
      titulo: titulo ?? this.titulo,
      autor: autor ?? this.autor,
      descricao: descricao ?? this.descricao,
      caminhoRelativo: caminhoRelativo ?? this.caminhoRelativo,
      totalPalavras: totalPalavras ?? this.totalPalavras,
      totalPaginas: totalPaginas ?? this.totalPaginas,
      obrigatorio: obrigatorio ?? this.obrigatorio,
      adicionadoEm: adicionadoEm,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'titulo': titulo,
        'autor': autor,
        'descricao': descricao,
        'caminhoRelativo': caminhoRelativo,
        'totalPalavras': totalPalavras,
        'totalPaginas': totalPaginas,
        'obrigatorio': obrigatorio,
        'adicionadoEm': adicionadoEm.toIso8601String(),
        'excluido': excluido,
      };

  factory LivroBibliografiaCurso.fromJson(Map<String, dynamic> json) {
    return LivroBibliografiaCurso(
      id: json['id'] as String? ?? '',
      titulo: json['titulo'] as String? ?? '',
      autor: json['autor'] as String? ?? '',
      descricao: json['descricao'] as String? ?? '',
      caminhoRelativo: json['caminhoRelativo'] as String? ?? '',
      totalPalavras: (json['totalPalavras'] as num?)?.toInt() ?? 0,
      totalPaginas: (json['totalPaginas'] as num?)?.toInt() ?? 0,
      obrigatorio: json['obrigatorio'] as bool? ?? true,
      adicionadoEm:
          DateTime.tryParse(json['adicionadoEm'] as String? ?? '') ??
              DateTime.now(),
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}

/// Canal de texto do Fórum estilo Discord dentro de um curso/projeto.
class CanalForumCurso {
  final String id;
  final String nome;
  final String descricao;
  final bool excluido;

  const CanalForumCurso({
    required this.id,
    required this.nome,
    this.descricao = '',
    this.excluido = false,
  });

  CanalForumCurso copyWith({
    String? nome,
    String? descricao,
    bool? excluido,
  }) {
    return CanalForumCurso(
      id: id,
      nome: nome ?? this.nome,
      descricao: descricao ?? this.descricao,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'nome': nome,
        'descricao': descricao,
        'excluido': excluido,
      };

  factory CanalForumCurso.fromJson(Map<String, dynamic> json) {
    return CanalForumCurso(
      id: json['id'] as String? ?? '',
      nome: json['nome'] as String? ?? '',
      descricao: json['descricao'] as String? ?? '',
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}

/// Cargo configurável dentro do curso/projeto com permissões granulares para alunos.
class CargoCurso {
  final String id;
  final String nome;
  final bool podeCriarCanais;
  final bool podeEditarCanais;
  final bool podeExcluirCanais;
  final bool podeGerenciarCargos;
  final bool excluido;

  const CargoCurso({
    required this.id,
    required this.nome,
    this.podeCriarCanais = false,
    this.podeEditarCanais = false,
    this.podeExcluirCanais = false,
    this.podeGerenciarCargos = false,
    this.excluido = false,
  });

  CargoCurso copyWith({
    String? nome,
    bool? podeCriarCanais,
    bool? podeEditarCanais,
    bool? podeExcluirCanais,
    bool? podeGerenciarCargos,
    bool? excluido,
  }) {
    return CargoCurso(
      id: id,
      nome: nome ?? this.nome,
      podeCriarCanais: podeCriarCanais ?? this.podeCriarCanais,
      podeEditarCanais: podeEditarCanais ?? this.podeEditarCanais,
      podeExcluirCanais: podeExcluirCanais ?? this.podeExcluirCanais,
      podeGerenciarCargos: podeGerenciarCargos ?? this.podeGerenciarCargos,
      excluido: excluido ?? this.excluido,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'nome': nome,
        'podeCriarCanais': podeCriarCanais,
        'podeEditarCanais': podeEditarCanais,
        'podeExcluirCanais': podeExcluirCanais,
        'podeGerenciarCargos': podeGerenciarCargos,
        'excluido': excluido,
      };

  factory CargoCurso.fromJson(Map<String, dynamic> json) {
    return CargoCurso(
      id: json['id'] as String? ?? '',
      nome: json['nome'] as String? ?? '',
      podeCriarCanais: json['podeCriarCanais'] as bool? ?? false,
      podeEditarCanais: json['podeEditarCanais'] as bool? ?? false,
      podeExcluirCanais: json['podeExcluirCanais'] as bool? ?? false,
      podeGerenciarCargos: json['podeGerenciarCargos'] as bool? ?? false,
      excluido: json['excluido'] as bool? ?? false,
    );
  }
}

enum ModeloFinanciamentoCurso {
  gratuitoVoluntario,
  financiadoPasta,
  pagoDireto,
  misto;

  String get rotulo => switch (this) {
        ModeloFinanciamentoCurso.gratuitoVoluntario => 'Gratuito / Voluntário',
        ModeloFinanciamentoCurso.financiadoPasta => 'Financiado por Pasta',
        ModeloFinanciamentoCurso.pagoDireto => 'Pago Diretamente',
        ModeloFinanciamentoCurso.misto => 'Misto (Pasta + Direto)',
      };
}

enum TipoMidiaAula {
  texto,
  video,
  pdf,
  audio,
  aoVivo;

  String get rotulo => switch (this) {
        TipoMidiaAula.texto => 'Texto',
        TipoMidiaAula.video => 'Vídeo',
        TipoMidiaAula.pdf => 'PDF',
        TipoMidiaAula.audio => 'Áudio',
        TipoMidiaAula.aoVivo => 'Ao Vivo',
      };
}

enum TipoEventoCalendarioCurso {
  aulaAoVivo,
  atividade,
  avaliacao,
  plantaoDuvidas,
}

class AulaCurso {
  final String id;
  final String titulo;
  final String descricao;
  final TipoMidiaAula tipoMidia;
  final String conteudoTexto;
  final String caminhoMidia;
  final int tamanhoBytes;
  final bool baixadoLocalmente;
  final int duracaoMinutos;
  final List<String> concluidaPorCpfs;

  const AulaCurso({
    required this.id,
    required this.titulo,
    this.descricao = '',
    this.tipoMidia = TipoMidiaAula.texto,
    this.conteudoTexto = '',
    this.caminhoMidia = '',
    this.tamanhoBytes = 0,
    this.baixadoLocalmente = false,
    this.duracaoMinutos = 15,
    this.concluidaPorCpfs = const [],
  });

  bool estaConcluidaPor(String cpf) {
    final norm = ValidadoresDocumentosBr.normalizarCpf(cpf);
    return norm.isNotEmpty &&
        concluidaPorCpfs.any(
          (c) => ValidadoresDocumentosBr.normalizarCpf(c) == norm,
        );
  }

  AulaCurso copyWith({
    String? titulo,
    String? descricao,
    TipoMidiaAula? tipoMidia,
    String? conteudoTexto,
    String? caminhoMidia,
    int? tamanhoBytes,
    bool? baixadoLocalmente,
    int? duracaoMinutos,
    List<String>? concluidaPorCpfs,
  }) {
    return AulaCurso(
      id: id,
      titulo: titulo ?? this.titulo,
      descricao: descricao ?? this.descricao,
      tipoMidia: tipoMidia ?? this.tipoMidia,
      conteudoTexto: conteudoTexto ?? this.conteudoTexto,
      caminhoMidia: caminhoMidia ?? this.caminhoMidia,
      tamanhoBytes: tamanhoBytes ?? this.tamanhoBytes,
      baixadoLocalmente: baixadoLocalmente ?? this.baixadoLocalmente,
      duracaoMinutos: duracaoMinutos ?? this.duracaoMinutos,
      concluidaPorCpfs: concluidaPorCpfs ?? this.concluidaPorCpfs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'titulo': titulo,
        'descricao': descricao,
        'tipoMidia': tipoMidia.name,
        'conteudoTexto': conteudoTexto,
        'caminhoMidia': caminhoMidia,
        'tamanhoBytes': tamanhoBytes,
        'baixadoLocalmente': baixadoLocalmente,
        'duracaoMinutos': duracaoMinutos,
        'concluidaPorCpfs': concluidaPorCpfs,
      };

  factory AulaCurso.fromJson(Map<String, dynamic> json) {
    return AulaCurso(
      id: json['id'] as String? ?? '',
      titulo: json['titulo'] as String? ?? '',
      descricao: json['descricao'] as String? ?? '',
      tipoMidia: TipoMidiaAula.values.firstWhere(
        (e) => e.name == (json['tipoMidia'] as String? ?? ''),
        orElse: () => TipoMidiaAula.texto,
      ),
      conteudoTexto: json['conteudoTexto'] as String? ?? '',
      caminhoMidia: json['caminhoMidia'] as String? ?? '',
      tamanhoBytes: (json['tamanhoBytes'] as num?)?.toInt() ?? 0,
      baixadoLocalmente: json['baixadoLocalmente'] as bool? ?? false,
      duracaoMinutos: (json['duracaoMinutos'] as num?)?.toInt() ?? 15,
      concluidaPorCpfs: (json['concluidaPorCpfs'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }
}

class ModuloCurso {
  final String id;
  final String titulo;
  final String descricao;
  final List<AulaCurso> aulas;

  const ModuloCurso({
    required this.id,
    required this.titulo,
    this.descricao = '',
    this.aulas = const [],
  });

  ModuloCurso copyWith({
    String? titulo,
    String? descricao,
    List<AulaCurso>? aulas,
  }) {
    return ModuloCurso(
      id: id,
      titulo: titulo ?? this.titulo,
      descricao: descricao ?? this.descricao,
      aulas: aulas ?? this.aulas,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'titulo': titulo,
        'descricao': descricao,
        'aulas': aulas.map((a) => a.toJson()).toList(),
      };

  factory ModuloCurso.fromJson(Map<String, dynamic> json) {
    return ModuloCurso(
      id: json['id'] as String? ?? '',
      titulo: json['titulo'] as String? ?? '',
      descricao: json['descricao'] as String? ?? '',
      aulas: (json['aulas'] as List<dynamic>?)
              ?.map((e) => AulaCurso.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }
}

class EventoCalendarioCurso {
  final String id;
  final String titulo;
  final String descricao;
  final DateTime dataHoraInicio;
  final int duracaoMinutos;
  final TipoEventoCalendarioCurso tipo;

  const EventoCalendarioCurso({
    required this.id,
    required this.titulo,
    this.descricao = '',
    required this.dataHoraInicio,
    this.duracaoMinutos = 60,
    this.tipo = TipoEventoCalendarioCurso.aulaAoVivo,
  });

  String get rotuloTipo => switch (tipo) {
        TipoEventoCalendarioCurso.aulaAoVivo => 'Aula ao Vivo',
        TipoEventoCalendarioCurso.atividade => 'Entrega / Atividade',
        TipoEventoCalendarioCurso.avaliacao => 'Avaliação',
        TipoEventoCalendarioCurso.plantaoDuvidas => 'Plantão de Dúvidas',
      };

  Map<String, dynamic> toJson() => {
        'id': id,
        'titulo': titulo,
        'descricao': descricao,
        'dataHoraInicio': dataHoraInicio.toIso8601String(),
        'duracaoMinutos': duracaoMinutos,
        'tipo': tipo.name,
      };

  factory EventoCalendarioCurso.fromJson(Map<String, dynamic> json) {
    return EventoCalendarioCurso(
      id: json['id'] as String? ?? '',
      titulo: json['titulo'] as String? ?? '',
      descricao: json['descricao'] as String? ?? '',
      dataHoraInicio:
          DateTime.tryParse(json['dataHoraInicio'] as String? ?? '') ??
              DateTime.now(),
      duracaoMinutos: (json['duracaoMinutos'] as num?)?.toInt() ?? 60,
      tipo: TipoEventoCalendarioCurso.values.firstWhere(
        (e) => e.name == (json['tipo'] as String? ?? ''),
        orElse: () => TipoEventoCalendarioCurso.aulaAoVivo,
      ),
    );
  }
}

/// Nota individual de um aluno — DADO SIGILOSO visível apenas ao próprio aluno
/// e ao professor do curso.
class NotaAvaliacaoAluno {
  final String id;
  final String alunoCpf;
  final String alunoNome;
  final String tituloAtividade;
  final double nota;
  final double notaMaxima;
  final String parecerProfessor;
  final DateTime dataRegistro;

  const NotaAvaliacaoAluno({
    required this.id,
    required this.alunoCpf,
    required this.alunoNome,
    required this.tituloAtividade,
    required this.nota,
    this.notaMaxima = 10.0,
    this.parecerProfessor = '',
    required this.dataRegistro,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'alunoCpf': alunoCpf,
        'alunoNome': alunoNome,
        'tituloAtividade': tituloAtividade,
        'nota': nota,
        'notaMaxima': notaMaxima,
        'parecerProfessor': parecerProfessor,
        'dataRegistro': dataRegistro.toIso8601String(),
      };

  factory NotaAvaliacaoAluno.fromJson(Map<String, dynamic> json) {
    return NotaAvaliacaoAluno(
      id: json['id'] as String? ?? '',
      alunoCpf: json['alunoCpf'] as String? ?? '',
      alunoNome: json['alunoNome'] as String? ?? '',
      tituloAtividade: json['tituloAtividade'] as String? ?? '',
      nota: (json['nota'] as num?)?.toDouble() ?? 0.0,
      notaMaxima: (json['notaMaxima'] as num?)?.toDouble() ?? 10.0,
      parecerProfessor: json['parecerProfessor'] as String? ?? '',
      dataRegistro: DateTime.tryParse(json['dataRegistro'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

/// Relatório coletivo da turma (público e transparente, sem expor notas individuais).
class RelatorioTurmaCurso {
  final String id;
  final String titulo;
  final String resumo;
  final String autorNome;
  final DateTime data;

  const RelatorioTurmaCurso({
    required this.id,
    required this.titulo,
    required this.resumo,
    required this.autorNome,
    required this.data,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'titulo': titulo,
        'resumo': resumo,
        'autorNome': autorNome,
        'data': data.toIso8601String(),
      };

  factory RelatorioTurmaCurso.fromJson(Map<String, dynamic> json) {
    return RelatorioTurmaCurso(
      id: json['id'] as String? ?? '',
      titulo: json['titulo'] as String? ?? '',
      resumo: json['resumo'] as String? ?? '',
      autorNome: json['autorNome'] as String? ?? '',
      data: DateTime.tryParse(json['data'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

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
