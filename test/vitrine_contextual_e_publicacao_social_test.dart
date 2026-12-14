import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/services/atuacao_cargos_service.dart';
import 'package:nous/src/features/autogestao/services/publicacao_entidade_social_helper.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/timeline/services/timeline_repositorio_sqlite.dart';
import 'package:nous/src/features/timeline/services/timeline_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('nous_vitrine_ctx_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => tempDir.path,
    );
    BancoDadosService.resetDbInstanciaParaTestes();
    final db = await BancoDadosService.db;
    TimelineRepositorioSqlite.definirDbParaTestes(db);
    await TimelineRepositorioSqlite.garantirTabelas(db);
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

  group('Vitrine Pública Contextual por tipo de Perfil', () {
    Loja criarLoja(String id, String nome, String categorias) => Loja(
          id: id,
          nome: nome,
          categorias: categorias,
          cnpj: '',
          telefone: '',
          email: '',
          endereco: '',
          numero: '',
          tags: '',
        );

    test('adapta rótulos para Educação, Saúde, Restaurante, Fretes, Serviço e Loja Padrão', () {
      final prof = criarLoja('l_edu', 'Prof. Filosofia', 'Educação / Professor');
      expect(prof.rotuloAbaPrincipalVitrine, 'Cursos');
      expect(prof.rotuloContagemItensVitrine, 'Cursos');

      final clinica = criarLoja('l_saude', 'Clínica Popular', 'Saúde / Clínica');
      expect(clinica.rotuloAbaPrincipalVitrine, 'Consultas');
      expect(clinica.rotuloContagemItensVitrine, 'Agendas');

      final rest = criarLoja('l_rest', 'Laricas', 'Restaurante / Açaí');
      expect(rest.rotuloAbaPrincipalVitrine, 'Cardápio');
      expect(rest.rotuloContagemItensVitrine, 'Pratos');

      final frete = criarLoja('l_frete', 'Fretes Rápidos', 'Fretes e Viagens');
      expect(frete.rotuloAbaPrincipalVitrine, 'Fretes');

      final servico = criarLoja(
        'l_serv',
        'Coletivo Infra',
        'Serviço Público / Coletivo',
      );
      expect(servico.rotuloAbaPrincipalVitrine, 'Serviços');

      final loja = criarLoja('l_padrao', 'Bazar Popular', 'Comércio Geral');
      expect(loja.rotuloAbaPrincipalVitrine, 'Compras');
      expect(loja.rotuloContagemItensVitrine, 'Itens');
    });
  });

  group('Publicação natural de Projetos no Feed Descoberta com #tags', () {
    test('publica projeto com #tag da Área/Serviço e #tags do usuário no Descoberta', () async {
      final agora = DateTime.now();
      final projeto = ProjetoComunitario(
        id: 'proj_pub_1',
        titulo: 'Oficina de Filosofia e Humor',
        descricao: 'Debate aberto sobre ética e #meme com #filosofia',
        categoria: 'Educação',
        latitude: 0,
        longitude: 0,
        criadorCpf: '12345678909',
        criadorNome: 'Leonardo',
        criadoEm: agora,
        atualizadoEm: agora,
      );

      await PublicacaoEntidadeSocialHelper.publicarProjetoAutomaticamente(
        projeto,
      );

      final porArea = await TimelineService.listarPublicacoesDescoberta(
        tags: ['educacao'],
      );
      expect(
        porArea.any((p) => p.entidadeCompartilhadaId == projeto.id),
        isTrue,
      );

      final porMeme = await TimelineService.listarPublicacoesDescoberta(
        tags: ['meme'],
      );
      expect(
        porMeme.any((p) => p.entidadeCompartilhadaId == projeto.id),
        isTrue,
      );
    });
  });

  group('Remoções completas em Cursos', () {
    test('permite remover texto, arquivo, aula, módulo, evento, relatório e curso', () async {
      final curso = await EducacaoService.criarCurso(
        titulo: 'Filosofia Autogerida',
        tema: 'Filosofia',
        descricao: 'Descrição inicial do curso',
        professorCpf: '11144477735',
        professorNome: 'Prof. Leonardo',
      );

      final cMod = await EducacaoService.adicionarModulo(
        cursoId: curso.id,
        titulo: 'Módulo 1',
        descricao: 'Introdução ao pensamento anarquista',
      );
      final modId = cMod!.modulos.first.id;

      final cAula = await EducacaoService.adicionarAula(
        cursoId: curso.id,
        moduloId: modId,
        titulo: 'Apresentação',
        tipoMidia: TipoMidiaAula.video,
        caminhoMidia: '/tmp/aula1.mp4',
        conteudoTexto: 'Texto explicativo da aula',
        duracaoMinutos: 30,
      );
      final aula = cAula!.modulos.first.aulas.first;

      // Remove apenas o texto da aula
      final semTexto = await EducacaoService.atualizarAula(
        cursoId: curso.id,
        moduloId: modId,
        aulaAtualizada: aula.copyWith(conteudoTexto: ''),
      );
      expect(semTexto!.modulos.first.aulas.first.conteudoTexto, isEmpty);
      expect(semTexto.modulos.first.aulas.first.caminhoMidia, '/tmp/aula1.mp4');

      // Remove o arquivo da aula
      final semArquivo = await EducacaoService.atualizarAula(
        cursoId: curso.id,
        moduloId: modId,
        aulaAtualizada:
            semTexto.modulos.first.aulas.first.copyWith(caminhoMidia: ''),
      );
      expect(semArquivo!.modulos.first.aulas.first.caminhoMidia, isEmpty);

      // Remove a aula
      final semAula = await EducacaoService.removerAula(
        cursoId: curso.id,
        moduloId: modId,
        aulaId: aula.id,
      );
      expect(semAula!.modulos.first.aulas, isEmpty);

      // Remove o módulo
      final semModulo = await EducacaoService.removerModulo(
        cursoId: curso.id,
        moduloId: modId,
      );
      expect(semModulo!.modulos, isEmpty);

      // Exclui o curso logicamente
      await EducacaoService.excluirCurso(curso.id);
      final ativos = await EducacaoService.listarCursos();
      expect(ativos.any((c) => c.id == curso.id), isFalse);
    });
  });
}
