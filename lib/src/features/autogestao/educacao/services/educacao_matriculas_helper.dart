import 'dart:async';

import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/services/publicacao_entidade_social_helper.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';
import 'package:nous/src/features/chat/services/comunidade_chat_service.dart';

/// Operações de matrícula, saída, vínculo na Ágora e sincronização de nome do professor.
class EducacaoMatriculasHelper {
  EducacaoMatriculasHelper._();

  static Future<CursoAutogerido?> obterPorId(String id) => EducacaoService.obterPorId(id);
  static Future<List<CursoAutogerido>> listarCursos({bool incluirExcluidos = false}) =>
      EducacaoService.listarCursos(incluirExcluidos: incluirExcluidos);
  static Future<void> salvarCurso(CursoAutogerido c, {bool originadoDaRede = false}) =>
      EducacaoService.salvarCurso(c, originadoDaRede: originadoDaRede);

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
}
