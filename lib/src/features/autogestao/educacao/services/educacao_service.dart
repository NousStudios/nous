import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/models/atuacao_cargo_publico.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/services/atuacao_cargos_service.dart';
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

  static Future<CursoAutogerido?> obterPorId(String id) async {
    final db = await _db();
    final rows = await db.query(
      'cursos_autogeridos',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    try {
      return CursoAutogerido.fromJson(
        jsonDecode(rows.first['dados_json'] as String) as Map<String, dynamic>,
      );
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
            '${descricao.trim()}\n\nProfessor(a): $professorNome • Modalidade: ${modeloFinanciamento.name}.',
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
    return curso;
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

  static Future<CursoAutogerido?> matricularAluno({
    required String cursoId,
    required String alunoCpf,
    required String alunoNome,
  }) async {
    final curso = await obterPorId(cursoId);
    if (curso == null) return null;
    final cpfLimpo = ValidadoresDocumentosBr.normalizarCpf(alunoCpf);
    if (cpfLimpo.isEmpty) return curso;
    if (cpfLimpo.isEmpty) return curso;
    final ja = curso.alunoEstaMatriculado(cpfLimpo);
    final novosCpfs = ja
        ? curso.alunosMatriculadosCpfs
        : [...curso.alunosMatriculadosCpfs, cpfLimpo];
    final novosNomes = Map<String, String>.from(curso.nomesAlunosPorCpf)
      ..[cpfLimpo] = alunoNome.trim();
    final atualizado = curso.copyWith(
      alunosMatriculadosCpfs: novosCpfs,
      nomesAlunosPorCpf: novosNomes,
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    if (atualizado.topicoForumId.isNotEmpty) {
      try {
        await ComunidadeChatService.entrarTopicoComunidade(
          topicoId: atualizado.topicoForumId,
          cpf: cpfLimpo,
          nomeUsuario: alunoNome,
        );
      } catch (_) {}
    }
    return atualizado;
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
    final registro = NotaAvaliacaoAluno(
      id: 'nota_${DateTime.now().microsecondsSinceEpoch}',
      alunoCpf: ValidadoresDocumentosBr.normalizarCpf(alunoCpf),
      alunoNome: alunoNome.trim(),
      tituloAtividade: tituloAtividade.trim(),
      nota: nota,
      notaMaxima: notaMaxima,
      parecerProfessor: parecerProfessor.trim(),
      dataRegistro: DateTime.now(),
    );
    final atualizado = curso.copyWith(
      notasPrivadas: [...curso.notasPrivadas, registro],
      atualizadaEm: DateTime.now(),
    );
    await salvarCurso(atualizado);
    return atualizado;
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
      final alunos = {
        ...local.alunosMatriculadosCpfs,
        ...r.alunosMatriculadosCpfs,
      }.toList();
      final nomes = {...local.nomesAlunosPorCpf, ...r.nomesAlunosPorCpf};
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
