import 'package:nous/src/core/utils/validadores_documentos_br.dart';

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

