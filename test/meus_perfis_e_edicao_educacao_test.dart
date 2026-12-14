import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/educacao/views/painel_professor_curso_view.dart';
import 'package:nous/src/features/autogestao/services/atuacao_cargos_service.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_gestao_loja_helper.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_lojas_cofre_helper.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/timeline/views/dialogs/dialog_enviar_publicacao_chat.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('nous_perfis_edu_');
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

  group('Correção de Meus Perfis (Professor / Lojas recém-criadas)', () {
    test('criarNovaLoja já inclui o dono em membros e carregarLojasCompletas autocura lojas antigas sem membros', () async {
      const cpfDono = '12345678909';
      await ContasNousService.salvar(
        UsuarioNous(
          cpf: cpfDono,
          nome: 'Prof. Leonardo',
          dataNascimento: '01/01/1990',
        ),
      );

      // 1. Nova loja criada já vem com dono em membros
      final nova = PdvGestaoLojaHelper.criarNovaLoja(
        cpf: cpfDono,
        nomeDono: 'Prof. Leonardo',
        nome: 'Filosofia Livre',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: 'Educação / Professor',
        tags: '#filosofia',
      );
      expect(
        nova.membros.any(
          (m) => m.cpf == cpfDono && m.papel == PapelMembro.dono,
        ),
        isTrue,
      );

      // 2. Loja antiga salva no banco com membros vazio continua visível e é autocurada
      final lojaLegadaSemMembros = Loja(
        id: 'loja_prof_ontem',
        cpfDonoOriginal: cpfDono,
        nome: 'Curso de Ontem',
        cnpj: '',
        telefone: '',
        email: '',
        endereco: '',
        numero: '',
        categorias: 'Educação / Professor',
        tags: '',
        membros: const [],
      );
      await LojasService.salvar(cpfDono, [lojaLegadaSemMembros]);

      // Mesmo antes da autocura, lojasQueAdministro encontra pelo cpfDonoOriginal
      expect(
        PdvGestaoLojaHelper.lojasQueAdministro(
          [lojaLegadaSemMembros],
          cpfDono,
          PdvProvider.idLojaColetivaNous,
        ).any((l) => l.id == 'loja_prof_ontem'),
        isTrue,
      );

      // Ao carregarLojasCompletas, autocura os membros e persiste
      final carregadas = await PdvLojasCofreHelper.carregarLojasCompletas(
        cpfDono,
      );
      final curada = carregadas.firstWhere((l) => l.id == 'loja_prof_ontem');
      expect(
        curada.membros.any(
          (m) => m.cpf == cpfDono && m.papel == PapelMembro.dono,
        ),
        isTrue,
      );
    });
  });

  group('Rótulos em Português e Edição Completa em Cursos', () {
    test('enums exibem rótulos em português com acentos e edição atualiza todos os níveis', () async {
      expect(
        ModeloFinanciamentoCurso.gratuitoVoluntario.rotulo,
        'Gratuito / Voluntário',
      );
      expect(TipoMidiaAula.aoVivo.rotulo, 'Ao Vivo');
      expect(TipoMidiaAula.video.rotulo, 'Vídeo');

      final curso = await EducacaoService.criarCurso(
        titulo: 'Filosofia Antiga',
        tema: 'Filosofia',
        descricao: 'Descrição original',
        professorCpf: '11144477735',
        professorNome: 'Leonardo',
      );
      await EducacaoService.atualizarCurso(
        cursoId: curso.id,
        titulo: 'Filosofia Contemporânea',
        tema: 'Ética',
        descricao: 'Descrição atualizada do curso',
        modeloFinanciamento: ModeloFinanciamentoCurso.pagoDireto,
        valorCurso: 45.0,
      );

      final comMod = await EducacaoService.adicionarModulo(
        cursoId: curso.id,
        titulo: 'Módulo Inicial',
        descricao: 'Desc 1',
      );
      final mod = comMod!.modulos.first;
      await EducacaoService.atualizarModulo(
        cursoId: curso.id,
        moduloId: mod.id,
        titulo: 'Módulo Editado',
        descricao: 'Nova descrição do módulo',
      );

      final comEv = await EducacaoService.adicionarEventoCalendario(
        cursoId: curso.id,
        titulo: 'Encontro 1',
        descricao: 'Debate inicial',
        dataHoraInicio: DateTime(2026, 12, 20, 19, 0),
      );
      final ev = comEv!.eventosCalendario.first;
      await EducacaoService.atualizarEventoCalendario(
        cursoId: curso.id,
        eventoAtualizado: EventoCalendarioCurso(
          id: ev.id,
          titulo: 'Encontro Editado',
          descricao: 'Nova descrição do encontro',
          dataHoraInicio: ev.dataHoraInicio,
        ),
      );

      final comRel = await EducacaoService.publicarRelatorioTurma(
        cursoId: curso.id,
        titulo: 'Relatório 1',
        resumo: 'Resumo 1',
      );
      final rel = comRel!.relatoriosTurma.first;
      await EducacaoService.atualizarRelatorioTurma(
        cursoId: curso.id,
        relatorioAtualizado: RelatorioTurmaCurso(
          id: rel.id,
          titulo: 'Relatório Editado',
          resumo: 'Resumo editado',
          autorNome: rel.autorNome,
          data: rel.data,
        ),
      );

      final finalCurso = await EducacaoService.obterPorId(curso.id);
      expect(finalCurso!.titulo, 'Filosofia Contemporânea');
      expect(finalCurso.modulos.first.titulo, 'Módulo Editado');
      expect(
        finalCurso.eventosCalendario.first.titulo,
        'Encontro Editado',
      );
      expect(finalCurso.relatoriosTurma.first.titulo, 'Relatório Editado');
    });
  });

  group('Responsividade Celular (360x640) e Desktop (1366x768)', () {
    testWidgets('PainelProfessorCursoView e DialogEnviarPublicacaoChat renderizam sem overflow', (tester) async {
      late CursoAutogerido curso;
      await tester.runAsync(() async {
        curso = await EducacaoService.criarCurso(
          titulo: 'Ética e Autogestão',
          tema: 'Filosofia',
          descricao: 'Curso completo com descrição visível e menu minimalista.',
          professorCpf: '12345678909',
          professorNome: 'Leonardo',
        );
        final cMod = await EducacaoService.adicionarModulo(
          cursoId: curso.id,
          titulo: 'Módulo 1',
          descricao: 'Descrição do módulo',
        );
        await EducacaoService.adicionarAula(
          cursoId: curso.id,
          moduloId: cMod!.modulos.first.id,
          titulo: 'Aula Inaugural',
          tipoMidia: TipoMidiaAula.aoVivo,
          conteudoTexto: 'Texto completo da aula inaugural.',
        );
      });

      final usuario = UsuarioNous(
        cpf: '12345678909',
        nome: 'Leonardo',
        dataNascimento: '01/01/1990',
      );

      for (final size in const [Size(360, 640), Size(1366, 768)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => AuthProvider()),
              ChangeNotifierProvider(create: (_) => PdvProvider()),
              ChangeNotifierProvider(create: (_) => NotificacoesProvider()),
            ],
            child: MaterialApp(
              home: PainelProfessorCursoView(cursoId: curso.id),
            ),
          ),
        );
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 120)));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('Novo Módulo'), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DialogEnviarPublicacaoChat(
                theme: ThemeController.currentTheme.value,
                remetente: usuario,
                tituloDialogo: 'Compartilhar Projeto',
                textoInicialStory: 'Projeto Teste',
                textoParaCopiar: 'Resumo Teste',
                onRepublicarFeed: () {},
                aoEnviarParaDestino: (_) async {},
              ),
            ),
          ),
        );
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 120)));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('Seu Story'), findsOneWidget);
        expect(find.text('Feed'), findsOneWidget);
        expect(find.text('Copiar'), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 12));
      addTearDown(tester.view.resetPhysicalSize);
    });
  });
}
