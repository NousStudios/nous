import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/models/atuacao_cargo_publico.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/services/atuacao_cargos_service.dart';
import 'package:nous/src/features/autogestao/services/sigilo_e2ee_service.dart';

/// Operações de conteúdo, calendário, notas sigilosas, relatórios e avaliações de cursos.
class EducacaoConteudoHelper {
  EducacaoConteudoHelper._();

  static Future<CursoAutogerido?> obterPorId(String id) => EducacaoService.obterPorId(id);
  static Future<List<CursoAutogerido>> listarCursos({bool incluirExcluidos = false}) =>
      EducacaoService.listarCursos(incluirExcluidos: incluirExcluidos);
  static Future<void> salvarCurso(CursoAutogerido c, {bool originadoDaRede = false}) =>
      EducacaoService.salvarCurso(c, originadoDaRede: originadoDaRede);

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
