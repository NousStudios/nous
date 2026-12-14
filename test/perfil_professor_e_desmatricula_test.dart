import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/services/atuacao_cargos_service.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('nous_prof_desmat_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => tempDir.path,
    );
    BancoDadosService.resetDbInstanciaParaTestes();
    EducacaoService.resetarEstadoParaTestes();
    AtuacaoCargosService.resetarEstadoParaTestes();
  });

  tearDownAll(() async {
    await (await BancoDadosService.db).close();
    BancoDadosService.resetDbInstanciaParaTestes();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Educação v1.2.1 — Desmatrícula, Projeto na Ágora e Tombstones', () {
    test(
      'sairDoCurso remove matrícula e mesclarRemotos respeita saída mais recente',
      () async {
        final curso = await EducacaoService.criarCurso(
          titulo: 'Filosofia Aplicada',
          tema: 'Filosofia',
          descricao: 'Estudo livre',
          professorCpf: '11122233344',
          professorNome: 'Prof. Leo',
          criarProjetoNaAgora: false,
        );

        final matriculado = await EducacaoService.matricularAluno(
          cursoId: curso.id,
          alunoCpf: '55566677788',
          alunoNome: 'Claudiane',
        );
        expect(matriculado, isNotNull);
        expect(matriculado!.alunoEstaMatriculado('55566677788'), isTrue);

        await Future<void>.delayed(const Duration(milliseconds: 5));
        final saiu = await EducacaoService.sairDoCurso(
          cursoId: curso.id,
          alunoCpf: '55566677788',
        );
        expect(saiu, isNotNull);
        expect(saiu!.alunoEstaMatriculado('55566677788'), isFalse);

        // Simula pacote antigo chegando da rede com o aluno ainda matriculado
        await EducacaoService.mesclarRemotos([matriculado]);
        final aposMescla = await EducacaoService.obterPorId(curso.id);
        expect(aposMescla!.alunoEstaMatriculado('55566677788'), isFalse);
      },
    );

    test(
      'publicarProjetoNaAgoraSeFaltar vincula curso antigo à Ágora',
      () async {
        final curso = await EducacaoService.criarCurso(
          titulo: 'Anarquismo Prático',
          tema: 'Política',
          descricao: 'Organização horizontal',
          professorCpf: '11122233344',
          professorNome: 'Prof. Leo',
          criarProjetoNaAgora: false,
        );
        expect(curso.projetoVinculadoId, isEmpty);

        final atualizado =
            await EducacaoService.publicarProjetoNaAgoraSeFaltar(curso.id);
        expect(atualizado, isNotNull);
        expect(atualizado!.projetoVinculadoId, 'proj_${curso.id}');

        final proj = await ProjetosComunitariosService.obterPorId(
          atualizado.projetoVinculadoId,
        );
        expect(proj, isNotNull);
        expect(proj!.categoria, 'Educação');
      },
    );

    test(
      'ProjetosComunitariosService.listarTodos(incluirExcluidos: true) inclui tombstones',
      () async {
        final agora = DateTime.now();
        final p = ProjetoComunitario(
          id: 'proj_tombstone_test',
          titulo: 'Projeto Removido',
          descricao: 'Teste',
          categoria: 'Educação',
          latitude: 0.0,
          longitude: 0.0,
          criadorCpf: '11122233344',
          criadorNome: 'Leo',
          criadoEm: agora,
          atualizadoEm: agora,
          excluido: true,
        );
        await ProjetosComunitariosService.salvar(p, originadoDaRede: true);

        final ativos = await ProjetosComunitariosService.listarTodos();
        expect(ativos.any((e) => e.id == p.id), isFalse);

        final todos = await ProjetosComunitariosService.listarTodos(
          incluirExcluidos: true,
        );
        expect(todos.any((e) => e.id == p.id && e.excluido), isTrue);
      },
    );
  });
}
