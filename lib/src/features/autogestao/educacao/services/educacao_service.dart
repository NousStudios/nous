import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/models/atuacao_cargo_publico.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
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
        final decifradas =
            await SigiloE2eeService.decifrarNotasParaVisualizador(
          curso.notasPrivadas,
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

  /// Registra solicitação de matrícula pendente para aprovação do professor.
  static Future<CursoAutogerido?> solicitarMatricula({
    required String cursoId,
    required String alunoCpf,
    required String alunoNome,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final cpfLimpo = ValidadoresDocumentosBr.normalizarCpf(alunoCpf);
    if (cpfLimpo.isEmpty) return curso;
    if (curso.alunoEstaMatriculado(cpfLimpo)) return curso;
    final jaPendente = curso.alunosPendentesCpfs.any(
      (c) => ValidadoresDocumentosBr.normalizarCpf(c) == cpfLimpo,
    );
    final novosPendentes = jaPendente
        ? curso.alunosPendentesCpfs
        : [...curso.alunosPendentesCpfs, cpfLimpo];
    final novosNomesPendentes =
        Map<String, String>.from(curso.nomesAlunosPendentesPorCpf)
          ..[cpfLimpo] = alunoNome.trim();
    final atualizado = curso.copyWith(
      alunosPendentesCpfs: novosPendentes,
      nomesAlunosPendentesPorCpf: novosNomesPendentes,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  /// Cancela ou recusa uma solicitação de matrícula pendente.
  static Future<CursoAutogerido?> recusarOuCancelarMatricula({
    required String cursoId,
    required String alunoCpf,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final cpfLimpo = ValidadoresDocumentosBr.normalizarCpf(alunoCpf);
    if (cpfLimpo.isEmpty) return curso;
    final novosPendentes = curso.alunosPendentesCpfs
        .where((c) => ValidadoresDocumentosBr.normalizarCpf(c) != cpfLimpo)
        .toList();
    final novosNomesPendentes =
        Map<String, String>.from(curso.nomesAlunosPendentesPorCpf)
          ..removeWhere(
            (k, _) => ValidadoresDocumentosBr.normalizarCpf(k) == cpfLimpo,
          );
    final atualizado = curso.copyWith(
      alunosPendentesCpfs: novosPendentes,
      nomesAlunosPendentesPorCpf: novosNomesPendentes,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  /// Aprova uma solicitação pendente, matriculando o aluno no curso e no fórum.
  static Future<CursoAutogerido?> aprovarMatricula({
    required String cursoId,
    required String alunoCpf,
    required String alunoNome,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final cpfLimpo = ValidadoresDocumentosBr.normalizarCpf(alunoCpf);
    if (cpfLimpo.isEmpty) return curso;
    final novosPendentes = curso.alunosPendentesCpfs
        .where((c) => ValidadoresDocumentosBr.normalizarCpf(c) != cpfLimpo)
        .toList();
    final novosNomesPendentes =
        Map<String, String>.from(curso.nomesAlunosPendentesPorCpf)
          ..removeWhere(
            (k, _) => ValidadoresDocumentosBr.normalizarCpf(k) == cpfLimpo,
          );
    final ja = curso.alunoEstaMatriculado(cpfLimpo);
    final novosCpfs = ja
        ? curso.alunosMatriculadosCpfs
        : [...curso.alunosMatriculadosCpfs, cpfLimpo];
    final nomeFinal = alunoNome.trim().isNotEmpty
        ? alunoNome.trim()
        : (curso.nomesAlunosPendentesPorCpf[cpfLimpo] ?? 'Aluno Nous');
    final novosNomes = Map<String, String>.from(curso.nomesAlunosPorCpf)
      ..[cpfLimpo] = nomeFinal;
    final atualizado = curso.copyWith(
      alunosMatriculadosCpfs: novosCpfs,
      nomesAlunosPorCpf: novosNomes,
      alunosPendentesCpfs: novosPendentes,
      nomesAlunosPendentesPorCpf: novosNomesPendentes,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    if (atualizado.topicoForumId.isNotEmpty) {
      try {
        await ComunidadeChatService.entrarTopicoComunidade(
          topicoId: atualizado.topicoForumId,
          cpf: cpfLimpo,
          nomeUsuario: nomeFinal,
        );
      } catch (_) {}
    }
    return atualizado;
  }

  static Future<CursoAutogerido?> matricularAluno({
    required String cursoId,
    required String alunoCpf,
    required String alunoNome,
  }) =>
      aprovarMatricula(
        cursoId: cursoId,
        alunoCpf: alunoCpf,
        alunoNome: alunoNome,
      );

  /// Remove a matrícula de um aluno do curso e sincroniza na rede local.
  static Future<CursoAutogerido?> sairDoCurso({
    required String cursoId,
    required String alunoCpf,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final cpfLimpo = ValidadoresDocumentosBr.normalizarCpf(alunoCpf);
    if (cpfLimpo.isEmpty) return curso;
    final novosCpfs = curso.alunosMatriculadosCpfs
        .where((c) => ValidadoresDocumentosBr.normalizarCpf(c) != cpfLimpo)
        .toList();
    final novosNomes = Map<String, String>.from(curso.nomesAlunosPorCpf)
      ..removeWhere(
        (k, _) => ValidadoresDocumentosBr.normalizarCpf(k) == cpfLimpo,
      );
    final atualizado = curso.copyWith(
      alunosMatriculadosCpfs: novosCpfs,
      nomesAlunosPorCpf: novosNomes,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  /// Garante que um curso existente tenha um Projeto na Ágora vinculado e publicação no Feed.
  static Future<CursoAutogerido?> publicarProjetoNaAgoraSeFaltar(
    String cursoId,
  ) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final agora = DateTime.now();
    final projId = curso.projetoVinculadoId.isNotEmpty
        ? curso.projetoVinculadoId
        : 'proj_${curso.id}';
    final existente = await ProjetosComunitariosService.obterPorId(projId);
    if (existente == null) {
      final projeto = ProjetoComunitario(
        id: projId,
        titulo: 'Curso: ${curso.titulo}',
        descricao:
            '${curso.descricao}\n\nProfessor(a): ${curso.professorNome.replaceFirst(RegExp(r'^prof\.?\s+', caseSensitive: false), '')} • Modalidade: ${curso.rotuloFinanciamento}.',
        categoria: 'Educação',
        latitude: 0.0,
        longitude: 0.0,
        criadorCpf: curso.professorCpf,
        criadorNome: curso.professorNome,
        pastaId: curso.pastaFinanciadoraId,
        pastaNome: curso.pastaFinanciadoraNome,
        orcamentoSolicitado: curso.remuneracaoProfessor,
        envolvidosCpfs: [curso.professorCpf],
        envolvidosNomes: [curso.professorNome],
        criadoEm: curso.criadoEm,
        atualizadoEm: agora,
      );
      await ProjetosComunitariosService.salvar(projeto);
    }
    final atualizado = curso.projetoVinculadoId == projId
        ? curso
        : curso.copyWith(projetoVinculadoId: projId, atualizadaEm: agora);
    if (atualizado != curso) {
      await salvarCurso(atualizado);
    }
    unawaited(
      PublicacaoEntidadeSocialHelper.publicarCursoAutomaticamente(atualizado),
    );
    return atualizado;
  }

  /// Sincroniza o nome do professor/perfil nos cursos e projetos vinculados
  /// quando o perfil profissional de educação é editado em "Dados".
  static Future<void> sincronizarNomeProfessorPorPerfil({
    required String perfilId,
    required String novoNome,
  }) async {
    final nomeLimpo = novoNome.trim();
    if (perfilId.trim().isEmpty || nomeLimpo.isEmpty) return;

    final cursos = await listarCursos();
    final agora = DateTime.now();
    for (final c in cursos) {
      if (c.perfilProfissionalId != perfilId) continue;
      if (c.professorNome == nomeLimpo &&
          c.perfilProfissionalNome == nomeLimpo) {
        continue;
      }
      final atualizado = CursoAutogerido.fromJson({
        ...c.toJson(),
        'professorNome': nomeLimpo,
        'perfilProfissionalNome': nomeLimpo,
        'atualizadaEm': agora.toIso8601String(),
      });
      await salvarCurso(atualizado);

      final projId = c.projetoVinculadoId.isNotEmpty
          ? c.projetoVinculadoId
          : 'proj_${c.id}';
      final proj = await ProjetosComunitariosService.obterPorId(projId);
      if (proj != null) {
        await ProjetosComunitariosService.salvar(
          proj.copyWith(
            descricao:
                '${atualizado.descricao}\n\nProfessor(a): ${nomeLimpo.replaceFirst(RegExp(r'^prof\.?\s+', caseSensitive: false), '')} • Modalidade: ${atualizado.rotuloFinanciamento}.',
            criadorNome: nomeLimpo,
            envolvidosNomes: [nomeLimpo],
            atualizadoEm: agora,
          ),
        );
      }
    }
  }

  static Future<CursoAutogerido?> adicionarModulo({
    required String cursoId,
    required String titulo,
    String descricao = '',
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final modulo = ModuloCurso(
      id: 'mod_${DateTime.now().microsecondsSinceEpoch}',
      titulo: titulo.trim(),
      descricao: descricao.trim(),
    );
    final atualizado = curso.copyWith(
      modulos: [...curso.modulos, modulo],
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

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
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final aula = AulaCurso(
      id: 'aula_${DateTime.now().microsecondsSinceEpoch}',
      titulo: titulo.trim(),
      descricao: descricao.trim(),
      tipoMidia: tipoMidia,
      conteudoTexto: conteudoTexto.trim(),
      caminhoMidia: caminhoMidia.trim(),
      tamanhoBytes: tamanhoBytes,
      baixadoLocalmente: caminhoMidia.isEmpty,
      duracaoMinutos: duracaoMinutos,
    );
    final novosModulos = curso.modulos.map((m) {
      if (m.id != moduloId) return m;
      return m.copyWith(aulas: [...m.aulas, aula]);
    }).toList();
    final atualizado = curso.copyWith(
      modulos: novosModulos,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  static Future<CursoAutogerido?> alternarAulaConcluida({
    required String cursoId,
    required String moduloId,
    required String aulaId,
    required String alunoCpf,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final cpfLimpo = ValidadoresDocumentosBr.normalizarCpf(alunoCpf);
    if (cpfLimpo.isEmpty) return curso;
    final novosModulos = curso.modulos.map((m) {
      if (m.id != moduloId) return m;
      final aulas = m.aulas.map((a) {
        if (a.id != aulaId) return a;
        final ja = a.estaConcluidaPor(cpfLimpo);
        final lista = ja
            ? a.concluidaPorCpfs
                .where(
                  (c) => ValidadoresDocumentosBr.normalizarCpf(c) != cpfLimpo,
                )
                .toList()
            : [...a.concluidaPorCpfs, cpfLimpo];
        return a.copyWith(concluidaPorCpfs: lista);
      }).toList();
      return m.copyWith(aulas: aulas);
    }).toList();
    final atualizado = curso.copyWith(
      modulos: novosModulos,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  static Future<CursoAutogerido?> adicionarEventoCalendario({
    required String cursoId,
    required String titulo,
    String descricao = '',
    required DateTime dataHoraInicio,
    int duracaoMinutos = 60,
    TipoEventoCalendarioCurso tipo = TipoEventoCalendarioCurso.aulaAoVivo,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final evento = EventoCalendarioCurso(
      id: 'ev_${DateTime.now().microsecondsSinceEpoch}',
      titulo: titulo.trim(),
      descricao: descricao.trim(),
      dataHoraInicio: dataHoraInicio,
      duracaoMinutos: duracaoMinutos,
      tipo: tipo,
    );
    final lista = [...curso.eventosCalendario, evento]
      ..sort((a, b) => a.dataHoraInicio.compareTo(b.dataHoraInicio));
    final atualizado = curso.copyWith(
      eventosCalendario: lista,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    await AtuacaoCargosService.registrarAtuacao(
      cpfProfissional: curso.professorCpf,
      nomeProfissional: curso.professorNome,
      perfilProfissionalId: curso.perfilProfissionalId,
      perfilProfissionalNome: curso.perfilProfissionalNome,
      cargoTitulo: 'Professor',
      areaServicoId: 'educacao',
      areaServicoTitulo: 'Educação',
      tipo: TipoAtuacaoCargo.aulaMinistrada,
      resumoPublico:
          'Agendou ${evento.rotuloTipo} "${evento.titulo}" no curso "${curso.titulo}".',
      referenciaEntidadeId: curso.id,
    );
    return atualizado;
  }

  static Future<CursoAutogerido?> lancarNotaAluno({
    required String cursoId,
    required String alunoCpf,
    required String alunoNome,
    required String tituloAtividade,
    required double nota,
    double notaMaxima = 10.0,
    String parecerProfessor = '',
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final parecerProtegido = await SigiloE2eeService.cifrarParecerNota(
      parecerProfessor.trim(),
      meuCpf: curso.professorCpf,
      outroCpf: alunoCpf,
    );
    final registro = NotaAvaliacaoAluno(
      id: 'nota_${DateTime.now().microsecondsSinceEpoch}',
      alunoCpf: ValidadoresDocumentosBr.normalizarCpf(alunoCpf),
      alunoNome: alunoNome.trim(),
      tituloAtividade: tituloAtividade.trim(),
      nota: nota,
      notaMaxima: notaMaxima,
      parecerProfessor: parecerProtegido,
      dataRegistro: DateTime.now(),
    );
    final atualizado = curso.copyWith(
      notasPrivadas: [...curso.notasPrivadas, registro],
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  /// Decifra as notas visíveis ao [cpfVisualizador] (professor ou aluno).
  static Future<List<NotaAvaliacaoAluno>> notasDecifradasParaUsuario(
    CursoAutogerido curso,
    String cpfVisualizador,
  ) async {
    final visiveis = curso.notasVisiveisPara(cpfVisualizador);
    return SigiloE2eeService.decifrarNotasParaVisualizador(
      visiveis,
      professorCpf: curso.professorCpf,
      visualizadorCpf: cpfVisualizador,
    );
  }

  static Future<CursoAutogerido?> publicarRelatorioTurma({
    required String cursoId,
    required String titulo,
    required String resumo,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final rel = RelatorioTurmaCurso(
      id: 'rel_${DateTime.now().microsecondsSinceEpoch}',
      titulo: titulo.trim(),
      resumo: resumo.trim(),
      autorNome: curso.professorNome,
      data: DateTime.now(),
    );
    final atualizado = curso.copyWith(
      relatoriosTurma: [rel, ...curso.relatoriosTurma],
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    await AtuacaoCargosService.registrarAtuacao(
      cpfProfissional: curso.professorCpf,
      nomeProfissional: curso.professorNome,
      perfilProfissionalId: curso.perfilProfissionalId,
      perfilProfissionalNome: curso.perfilProfissionalNome,
      cargoTitulo: 'Professor',
      areaServicoId: 'educacao',
      areaServicoTitulo: 'Educação',
      tipo: TipoAtuacaoCargo.relatorioTurma,
      resumoPublico:
          'Publicou relatório de turma "${rel.titulo}" no curso "${curso.titulo}".',
      referenciaEntidadeId: curso.id,
    );
    return atualizado;
  }

  static Future<CursoAutogerido?> avaliarCurso({
    required String cursoId,
    required String autorCpf,
    required String autorNome,
    required int nota,
    String comentario = '',
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final cpfLimpo = ValidadoresDocumentosBr.normalizarCpf(autorCpf);
    final novas = [
      ...curso.avaliacoesCurso.where(
        (a) => ValidadoresDocumentosBr.normalizarCpf(a.autorCpf) != cpfLimpo,
      ),
      AvaliacaoServicoPublico(
        id: 'avc_${cursoId}_$cpfLimpo',
        autorCpf: cpfLimpo,
        autorNome: autorNome,
        nota: nota.clamp(1, 5),
        comentario: comentario.trim(),
        data: DateTime.now(),
      ),
    ];
    final atualizado = curso.copyWith(
      avaliacoesCurso: novas,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
  }

  static Future<void> mesclarRemotos(List<CursoAutogerido> remotos) async {
    if (remotos.isEmpty) return;
    final locais = await listarCursos(incluirExcluidos: true);
    final mapa = {for (final c in locais) c.id: c};
    for (final r in remotos) {
      final local = mapa[r.id];
      if (local == null) {
        await salvarCurso(r, originadoDaRede: true);
        continue;
      }
      final base = r.atualizadaEm.isAfter(local.atualizadaEm) ? r : local;
      final outro = identical(base, r) ? local : r;
      final modulosMapa = <String, ModuloCurso>{
        for (final m in outro.modulos) m.id: m,
      };
      for (final m in base.modulos) {
        final prev = modulosMapa[m.id];
        if (prev == null) {
          modulosMapa[m.id] = m;
        } else {
          final aulasMapa = <String, AulaCurso>{
            for (final a in prev.aulas) a.id: a,
          };
          for (final a in m.aulas) {
            final aPrev = aulasMapa[a.id];
            aulasMapa[a.id] = aPrev == null
                ? a
                : a.copyWith(
                    concluidaPorCpfs: {
                      ...aPrev.concluidaPorCpfs,
                      ...a.concluidaPorCpfs,
                    }.toList(),
                  );
          }
          modulosMapa[m.id] = m.copyWith(aulas: aulasMapa.values.toList());
        }
      }
      final eventosMapa = <String, EventoCalendarioCurso>{
        for (final e in outro.eventosCalendario) e.id: e,
        for (final e in base.eventosCalendario) e.id: e,
      };
      final eventosOrdenados = eventosMapa.values.toList()
        ..sort((a, b) => a.dataHoraInicio.compareTo(b.dataHoraInicio));
      final alunos = local.atualizadaEm.isAtSameMomentAs(r.atualizadaEm)
          ? {
              ...local.alunosMatriculadosCpfs,
              ...r.alunosMatriculadosCpfs,
            }.toList()
          : base.alunosMatriculadosCpfs;
      final nomes = local.atualizadaEm.isAtSameMomentAs(r.atualizadaEm)
          ? {...local.nomesAlunosPorCpf, ...r.nomesAlunosPorCpf}
          : base.nomesAlunosPorCpf;
      final pendentes = local.atualizadaEm.isAtSameMomentAs(r.atualizadaEm)
          ? {
              ...local.alunosPendentesCpfs,
              ...r.alunosPendentesCpfs,
            }.toList()
          : base.alunosPendentesCpfs;
      final nomesPendentes = local.atualizadaEm.isAtSameMomentAs(r.atualizadaEm)
          ? {
              ...local.nomesAlunosPendentesPorCpf,
              ...r.nomesAlunosPendentesPorCpf,
            }
          : base.nomesAlunosPendentesPorCpf;
      final notas = {
        for (final n in local.notasPrivadas) n.id: n,
        for (final n in r.notasPrivadas) n.id: n,
      }.values.toList();
      final rels = {
        for (final x in local.relatoriosTurma) x.id: x,
        for (final x in r.relatoriosTurma) x.id: x,
      }.values.toList();
      final avsPorCpf = <String, AvaliacaoServicoPublico>{};
      for (final a in [...outro.avaliacoesCurso, ...base.avaliacoesCurso]) {
        final chave = ValidadoresDocumentosBr.normalizarCpf(a.autorCpf);
        final atual = avsPorCpf[chave];
        if (atual == null || a.data.isAfter(atual.data)) {
          avsPorCpf[chave] = a;
        }
      }
      await salvarCurso(
        base.copyWith(
          modulos: modulosMapa.values.toList(),
          eventosCalendario: eventosOrdenados,
          alunosMatriculadosCpfs: alunos,
          nomesAlunosPorCpf: nomes,
          alunosPendentesCpfs: pendentes.where((c) => !alunos.contains(c)).toList(),
          nomesAlunosPendentesPorCpf: nomesPendentes,
          notasPrivadas: notas,
          relatoriosTurma: rels,
          avaliacoesCurso: avsPorCpf.values.toList(),
          excluido: local.excluido || r.excluido,
        ),
        originadoDaRede: true,
      );
    }
  }
}
