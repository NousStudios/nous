import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_conteudo_helper.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_matriculas_helper.dart';
import 'package:nous/src/features/autogestao/models/atuacao_cargo_publico.dart';
import 'package:nous/src/features/autogestao/services/atuacao_cargos_service.dart';
import 'package:nous/src/features/autogestao/services/publicacao_entidade_social_helper.dart';
import 'package:nous/src/features/autogestao/services/sigilo_e2ee_service.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';
import 'package:nous/src/features/chat/services/comunidade_chat_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Repositório local-first, sincronização WS e regras de negócio de Educação.
class EducacaoService {
  EducacaoService._();

  static final ValueNotifier<int> versaoAtualizacao = ValueNotifier<int>(0);
  static bool _tabelaGarantida = false;

  @visibleForTesting
  static void resetarEstadoParaTestes() {
    _tabelaGarantida = false;
  }

  static Future<Database> _db() async {
    final db = await BancoDadosService.db;
    if (!_tabelaGarantida) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS cursos_autogeridos (
          id TEXT PRIMARY KEY,
          professor_cpf TEXT NOT NULL,
          dados_json TEXT NOT NULL,
          atualizada_em TEXT NOT NULL
        )
      ''');
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_cursos_autogeridos_prof ON cursos_autogeridos (professor_cpf, atualizada_em DESC);',
      );
      _tabelaGarantida = true;
    }
    return db;
  }

  static Future<List<CursoAutogerido>> listarCursos({
    bool incluirExcluidos = false,
  }) async {
    final db = await _db();
    final rows = await db.query(
      'cursos_autogeridos',
      orderBy: 'atualizada_em DESC',
    );
    final res = <CursoAutogerido>[];
    for (final r in rows) {
      try {
        final c = CursoAutogerido.fromJson(
          jsonDecode(r['dados_json'] as String) as Map<String, dynamic>,
        );
        if (incluirExcluidos || !c.excluido) res.add(c);
      } catch (_) {}
    }
    return res;
  }

  static Future<CursoAutogerido?> obterPorId(
    String id, {
    String? cpfVisualizador,
  }) async {
    final db = await _db();
    final rows = await db.query(
      'cursos_autogeridos',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    try {
      final curso = CursoAutogerido.fromJson(
        jsonDecode(rows.first['dados_json'] as String) as Map<String, dynamic>,
      );
      if (cpfVisualizador != null &&
          cpfVisualizador.trim().isNotEmpty &&
          curso.notasPrivadas.isNotEmpty) {
        final visiveis = curso.notasVisiveisPara(cpfVisualizador);
        final decifradas =
            await SigiloE2eeService.decifrarNotasParaVisualizador(
          visiveis,
          professorCpf: curso.professorCpf,
          visualizadorCpf: cpfVisualizador,
        );
        return curso.copyWith(notasPrivadas: decifradas);
      }
      return curso;
    } catch (_) {
      return null;
    }
  }

  static Future<CursoAutogerido> criarCurso({
    required String titulo,
    required String tema,
    required String descricao,
    required String professorCpf,
    required String professorNome,
    String perfilProfissionalId = '',
    String perfilProfissionalNome = '',
    ModeloFinanciamentoCurso modeloFinanciamento =
        ModeloFinanciamentoCurso.gratuitoVoluntario,
    String pastaFinanciadoraId = '',
    String pastaFinanciadoraNome = '',
    double valorCurso = 0.0,
    double remuneracaoProfessor = 0.0,
    String contratoProfessorResumo = '',
    bool criarProjetoNaAgora = false,
  }) async {
    final agora = DateTime.now();
    final cpfLimpo = ValidadoresDocumentosBr.normalizarCpf(professorCpf);
    final cursoId = 'curso_${agora.microsecondsSinceEpoch}';
    final topicoId = '${cursoId}_topico_geral';

    String projetoId = '';
    if (criarProjetoNaAgora) {
      final projeto = ProjetoComunitario(
        id: 'proj_$cursoId',
        titulo: 'Curso: ${titulo.trim()}',
        descricao:
            '${descricao.trim()}\n\nProfessor(a): ${professorNome.replaceFirst(RegExp(r'^prof\.?\s+', caseSensitive: false), '')} • Modalidade: ${modeloFinanciamento.rotulo}.',
        categoria: 'Educação',
        latitude: 0.0,
        longitude: 0.0,
        criadorCpf: cpfLimpo,
        criadorNome: professorNome,
        pastaId: pastaFinanciadoraId,
        pastaNome: pastaFinanciadoraNome,
        orcamentoSolicitado: remuneracaoProfessor,
        envolvidosCpfs: [cpfLimpo],
        envolvidosNomes: [professorNome],
        criadoEm: agora,
        atualizadoEm: agora,
      );
      await ProjetosComunitariosService.salvar(projeto);
      projetoId = projeto.id;
    }

    try {
      await ComunidadeChatService.criarOuObterTopicoComunidadeNous(
        topicoId,
        'Turma: ${titulo.trim()}',
        cpfLimpo,
        cursoId,
      );
    } catch (_) {}

    final curso = CursoAutogerido(
      id: cursoId,
      titulo: titulo.trim(),
      tema: tema.trim().isEmpty ? 'Geral' : tema.trim(),
      descricao: descricao.trim(),
      professorCpf: cpfLimpo,
      professorNome: professorNome.trim(),
      perfilProfissionalId: perfilProfissionalId,
      perfilProfissionalNome: perfilProfissionalNome,
      projetoVinculadoId: projetoId,
      modeloFinanciamento: modeloFinanciamento,
      pastaFinanciadoraId: pastaFinanciadoraId,
      pastaFinanciadoraNome: pastaFinanciadoraNome,
      valorCurso: valorCurso,
      remuneracaoProfessor: remuneracaoProfessor,
      contratoProfessorResumo: contratoProfessorResumo.trim(),
      topicoForumId: topicoId,
      criadoEm: agora,
      atualizadaEm: agora,
    );

    await salvarCurso(curso);
    await AtuacaoCargosService.registrarAtuacao(
      cpfProfissional: cpfLimpo,
      nomeProfissional: professorNome,
      perfilProfissionalId: perfilProfissionalId,
      perfilProfissionalNome: perfilProfissionalNome,
      cargoTitulo: 'Professor',
      areaServicoId: 'educacao',
      areaServicoTitulo: 'Educação',
      tipo: TipoAtuacaoCargo.cursoCriado,
      resumoPublico:
          'Publicou o curso "${curso.titulo}" (${curso.tema}) — ${curso.rotuloFinanciamento}.',
      referenciaEntidadeId: curso.id,
    );
    unawaited(
      PublicacaoEntidadeSocialHelper.publicarCursoAutomaticamente(curso),
    );
    return curso;
  }

  /// Atualiza os dados principais de um curso existente.
  static Future<CursoAutogerido?> atualizarCurso({
    required String cursoId,
    required String titulo,
    required String tema,
    required String descricao,
    required ModeloFinanciamentoCurso modeloFinanciamento,
    double valorCurso = 0.0,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final atualizado = curso.copyWith(
      titulo: titulo.trim(),
      tema: tema.trim().isEmpty ? 'Geral' : tema.trim(),
      descricao: descricao.trim(),
      modeloFinanciamento: modeloFinanciamento,
      valorCurso: valorCurso,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  /// Atualiza título e descrição de um módulo.
  static Future<CursoAutogerido?> atualizarModulo({
    required String cursoId,
    required String moduloId,
    required String titulo,
    required String descricao,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final modulos = curso.modulos.map((m) {
      if (m.id != moduloId) return m;
      return m.copyWith(
        titulo: titulo.trim(),
        descricao: descricao.trim(),
      );
    }).toList();
    final atualizado = curso.copyWith(
      modulos: modulos,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  /// Atualiza um evento do calendário da turma.
  static Future<CursoAutogerido?> atualizarEventoCalendario({
    required String cursoId,
    required EventoCalendarioCurso eventoAtualizado,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final atualizado = curso.copyWith(
      eventosCalendario: curso.eventosCalendario
          .map((e) => e.id == eventoAtualizado.id ? eventoAtualizado : e)
          .toList(),
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  /// Atualiza um relatório publicado da turma.
  static Future<CursoAutogerido?> atualizarRelatorioTurma({
    required String cursoId,
    required RelatorioTurmaCurso relatorioAtualizado,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final atualizado = curso.copyWith(
      relatoriosTurma: curso.relatoriosTurma
          .map((r) => r.id == relatorioAtualizado.id ? relatorioAtualizado : r)
          .toList(),
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  /// Cria ou atualiza um canal do fórum estilo Discord dentro do curso.
  static Future<CursoAutogerido?> salvarCanalForum({
    required String cursoId,
    required CanalForumCurso canal,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final base = curso.canaisForum.isEmpty
        ? List<CanalForumCurso>.from(CursoAutogerido.canaisForumPadrao)
        : List<CanalForumCurso>.from(curso.canaisForum);
    final idx = base.indexWhere((c) => c.id == canal.id);
    if (idx >= 0) {
      base[idx] = canal;
    } else {
      base.add(canal);
    }
    final atualizado = curso.copyWith(
      canaisForum: base,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  /// Exclusão lógica de um canal do fórum do curso.
  static Future<CursoAutogerido?> excluirCanalForum({
    required String cursoId,
    required String canalId,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final base = curso.canaisForum.isEmpty
        ? List<CanalForumCurso>.from(CursoAutogerido.canaisForumPadrao)
        : List<CanalForumCurso>.from(curso.canaisForum);
    final atualizada = base
        .map((c) => c.id == canalId ? c.copyWith(excluido: true) : c)
        .toList();
    final cursoAtualizado = curso.copyWith(
      canaisForum: atualizada,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(cursoAtualizado);
    return cursoAtualizado;
  }

  /// Cria ou atualiza um cargo do curso com suas permissões.
  static Future<CursoAutogerido?> salvarCargoCurso({
    required String cursoId,
    required CargoCurso cargo,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final lista = List<CargoCurso>.from(curso.cargosCurso);
    final idx = lista.indexWhere((c) => c.id == cargo.id);
    if (idx >= 0) {
      lista[idx] = cargo;
    } else {
      lista.add(cargo);
    }
    final atualizado = curso.copyWith(
      cargosCurso: lista,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  /// Exclusão lógica de um cargo do curso (e desvincula alunos atribuídos).
  static Future<CursoAutogerido?> excluirCargoCurso({
    required String cursoId,
    required String cargoId,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final lista = curso.cargosCurso
        .map((c) => c.id == cargoId ? c.copyWith(excluido: true) : c)
        .toList();
    final mapa = Map<String, String>.from(curso.cargosPorAlunoCpf)
      ..removeWhere((_, id) => id == cargoId);
    final atualizado = curso.copyWith(
      cargosCurso: lista,
      cargosPorAlunoCpf: mapa,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  /// Atribui ou remove um cargo para um aluno matriculado no curso.
  static Future<CursoAutogerido?> atribuirCargoAluno({
    required String cursoId,
    required String alunoCpf,
    String? cargoId,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final norm = ValidadoresDocumentosBr.normalizarCpf(alunoCpf);
    if (norm.isEmpty) return curso;
    final mapa = Map<String, String>.from(curso.cargosPorAlunoCpf);
    if (cargoId == null || cargoId.trim().isEmpty) {
      mapa.remove(norm);
    } else {
      mapa[norm] = cargoId;
    }
    final atualizado = curso.copyWith(
      cargosPorAlunoCpf: mapa,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  /// Adiciona ou edita um livro PDF na aba Bibliografia do curso.
  static Future<CursoAutogerido?> salvarLivroBibliografia({
    required String cursoId,
    required LivroBibliografiaCurso livro,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final lista = List<LivroBibliografiaCurso>.from(curso.bibliografia);
    final idx = lista.indexWhere((b) => b.id == livro.id);
    if (idx >= 0) {
      lista[idx] = livro;
    } else {
      lista.add(livro);
    }
    final atualizado = curso.copyWith(
      bibliografia: lista,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  /// Exclusão lógica de um livro da Bibliografia do curso.
  static Future<CursoAutogerido?> excluirLivroBibliografia({
    required String cursoId,
    required String livroId,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final lista = curso.bibliografia
        .map((b) => b.id == livroId ? b.copyWith(excluido: true) : b)
        .toList();
    final atualizado = curso.copyWith(
      bibliografia: lista,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  /// Exclusão lógica de um curso (propagada via rede local).
  static Future<void> excluirCurso(String cursoId) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return;
    await salvarCurso(
      curso.copyWith(excluido: true, atualizadaEm: DateTime.now()),
    );
  }

  /// Remove um módulo completo do curso.
  static Future<CursoAutogerido?> removerModulo({
    required String cursoId,
    required String moduloId,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final atualizados = curso.modulos.where((m) => m.id != moduloId).toList();
    final atualizado = curso.copyWith(
      modulos: atualizados,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  /// Remove uma aula específica de um módulo.
  static Future<CursoAutogerido?> removerAula({
    required String cursoId,
    required String moduloId,
    required String aulaId,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final modulos = curso.modulos.map((m) {
      if (m.id != moduloId) return m;
      return m.copyWith(
        aulas: m.aulas.where((a) => a.id != aulaId).toList(),
      );
    }).toList();
    final atualizado = curso.copyWith(
      modulos: modulos,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  /// Atualiza uma aula (texto/descrição ou remoção do arquivo/mídia anexo).
  static Future<CursoAutogerido?> atualizarAula({
    required String cursoId,
    required String moduloId,
    required AulaCurso aulaAtualizada,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final modulos = curso.modulos.map((m) {
      if (m.id != moduloId) return m;
      return m.copyWith(
        aulas: m.aulas
            .map((a) => a.id == aulaAtualizada.id ? aulaAtualizada : a)
            .toList(),
      );
    }).toList();
    final atualizado = curso.copyWith(
      modulos: modulos,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  /// Remove um evento do calendário da turma.
  static Future<CursoAutogerido?> removerEventoCalendario({
    required String cursoId,
    required String eventoId,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final atualizado = curso.copyWith(
      eventosCalendario:
          curso.eventosCalendario.where((e) => e.id != eventoId).toList(),
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  /// Remove um relatório publicado da turma.
  static Future<CursoAutogerido?> removerRelatorioTurma({
    required String cursoId,
    required String relatorioId,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final atualizado = curso.copyWith(
      relatoriosTurma:
          curso.relatoriosTurma.where((r) => r.id != relatorioId).toList(),
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  static Future<void> salvarCurso(
    CursoAutogerido curso, {
    bool originadoDaRede = false,
  }) async {
    final db = await _db();
    await db.insert(
      'cursos_autogeridos',
      {
        'id': curso.id,
        'professor_cpf':
            ValidadoresDocumentosBr.normalizarCpf(curso.professorCpf),
        'dados_json': jsonEncode(curso.toJson()),
        'atualizada_em': curso.atualizadaEm.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    versaoAtualizacao.value++;
    if (!originadoDaRede) {
      final payload = {
        'tipo': 'curso_autogerido_salvo',
        'curso': curso.toJson(),
      };
      if (ServidorRedeLocal().ativo) {
        ServidorRedeLocal().notificarTodos(payload);
      } else if (ClienteRedeLocal().conectado) {
        ClienteRedeLocal().enviarEventoWs(payload);
      }
    }
  }


  static Future<CursoAutogerido?> solicitarMatricula({
    required String cursoId,
    required String alunoCpf,
    required String alunoNome,
  }) =>
      EducacaoMatriculasHelper.solicitarMatricula(
        cursoId: cursoId,
        alunoCpf: alunoCpf,
        alunoNome: alunoNome,
      );

  static Future<CursoAutogerido?> recusarOuCancelarMatricula({
    required String cursoId,
    required String alunoCpf,
  }) =>
      EducacaoMatriculasHelper.recusarOuCancelarMatricula(
        cursoId: cursoId,
        alunoCpf: alunoCpf,
      );

  static Future<CursoAutogerido?> aprovarMatricula({
    required String cursoId,
    required String alunoCpf,
    required String alunoNome,
  }) =>
      EducacaoMatriculasHelper.aprovarMatricula(
        cursoId: cursoId,
        alunoCpf: alunoCpf,
        alunoNome: alunoNome,
      );

  static Future<CursoAutogerido?> matricularAluno({
    required String cursoId,
    required String alunoCpf,
    required String alunoNome,
  }) =>
      EducacaoMatriculasHelper.matricularAluno(
        cursoId: cursoId,
        alunoCpf: alunoCpf,
        alunoNome: alunoNome,
      );

  static Future<CursoAutogerido?> sairDoCurso({
    required String cursoId,
    required String alunoCpf,
  }) =>
      EducacaoMatriculasHelper.sairDoCurso(
        cursoId: cursoId,
        alunoCpf: alunoCpf,
      );

  static Future<CursoAutogerido?> publicarProjetoNaAgoraSeFaltar(
    String cursoId,
  ) =>
      EducacaoMatriculasHelper.publicarProjetoNaAgoraSeFaltar(cursoId);

  static Future<void> sincronizarNomeProfessorPorPerfil({
    required String perfilId,
    required String novoNome,
  }) =>
      EducacaoMatriculasHelper.sincronizarNomeProfessorPorPerfil(
        perfilId: perfilId,
        novoNome: novoNome,
      );

  static Future<CursoAutogerido?> adicionarModulo({
    required String cursoId,
    required String titulo,
    String descricao = '',
  }) =>
      EducacaoConteudoHelper.adicionarModulo(
        cursoId: cursoId,
        titulo: titulo,
        descricao: descricao,
      );

  static Future<CursoAutogerido?> adicionarAula({
    required String cursoId,
    required String moduloId,
    required String titulo,
    String descricao = '',
    TipoMidiaAula tipoMidia = TipoMidiaAula.texto,
    String conteudoTexto = '',
    String caminhoMidia = '',
    int tamanhoBytes = 0,
    int duracaoMinutos = 20,
  }) =>
      EducacaoConteudoHelper.adicionarAula(
        cursoId: cursoId,
        moduloId: moduloId,
        titulo: titulo,
        descricao: descricao,
        tipoMidia: tipoMidia,
        conteudoTexto: conteudoTexto,
        caminhoMidia: caminhoMidia,
        tamanhoBytes: tamanhoBytes,
        duracaoMinutos: duracaoMinutos,
      );

  static Future<CursoAutogerido?> alternarAulaConcluida({
    required String cursoId,
    required String moduloId,
    required String aulaId,
    required String alunoCpf,
  }) =>
      EducacaoConteudoHelper.alternarAulaConcluida(
        cursoId: cursoId,
        moduloId: moduloId,
        aulaId: aulaId,
        alunoCpf: alunoCpf,
      );

  static Future<CursoAutogerido?> adicionarEventoCalendario({
    required String cursoId,
    required String titulo,
    String descricao = '',
    required DateTime dataHoraInicio,
    int duracaoMinutos = 60,
    TipoEventoCalendarioCurso tipo = TipoEventoCalendarioCurso.aulaAoVivo,
  }) =>
      EducacaoConteudoHelper.adicionarEventoCalendario(
        cursoId: cursoId,
        titulo: titulo,
        descricao: descricao,
        dataHoraInicio: dataHoraInicio,
        duracaoMinutos: duracaoMinutos,
        tipo: tipo,
      );

  static Future<CursoAutogerido?> lancarNotaAluno({
    required String cursoId,
    required String alunoCpf,
    required String alunoNome,
    required String tituloAtividade,
    required double nota,
    double notaMaxima = 10.0,
    String parecerProfessor = '',
  }) =>
      EducacaoConteudoHelper.lancarNotaAluno(
        cursoId: cursoId,
        alunoCpf: alunoCpf,
        alunoNome: alunoNome,
        tituloAtividade: tituloAtividade,
        nota: nota,
        notaMaxima: notaMaxima,
        parecerProfessor: parecerProfessor,
      );

  static Future<List<NotaAvaliacaoAluno>> notasDecifradasParaUsuario(
    CursoAutogerido curso,
    String cpfVisualizador,
  ) =>
      EducacaoConteudoHelper.notasDecifradasParaUsuario(curso, cpfVisualizador);

  static Future<CursoAutogerido?> publicarRelatorioTurma({
    required String cursoId,
    required String titulo,
    required String resumo,
  }) =>
      EducacaoConteudoHelper.publicarRelatorioTurma(
        cursoId: cursoId,
        titulo: titulo,
        resumo: resumo,
      );

  static Future<CursoAutogerido?> avaliarCurso({
    required String cursoId,
    required String autorCpf,
    required String autorNome,
    required int nota,
    String comentario = '',
  }) =>
      EducacaoConteudoHelper.avaliarCurso(
        cursoId: cursoId,
        autorCpf: autorCpf,
        autorNome: autorNome,
        nota: nota,
        comentario: comentario,
      );

  static Future<void> mesclarRemotos(List<CursoAutogerido> remotos) =>
      EducacaoConteudoHelper.mesclarRemotos(remotos);
}
