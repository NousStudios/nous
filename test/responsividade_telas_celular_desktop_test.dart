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
import 'package:nous/src/features/auth/views/perfil_social_view.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/educacao/views/dialogs/dialog_criar_curso.dart';
import 'package:nous/src/features/autogestao/educacao/views/educacao_aluno_view.dart';
import 'package:nous/src/features/autogestao/educacao/views/educacao_professor_view.dart';
import 'package:nous/src/features/autogestao/educacao/views/sala_curso_view.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/servico_publico_item.dart';
import 'package:nous/src/features/autogestao/saude/models/consulta_saude.dart';
import 'package:nous/src/features/autogestao/saude/services/saude_service.dart';
import 'package:nous/src/features/autogestao/saude/views/dialogs/dialog_agendar_consulta_saude.dart';
import 'package:nous/src/features/autogestao/saude/views/dialogs/dialog_atendimento_medico.dart';
import 'package:nous/src/features/autogestao/saude/views/saude_medico_view.dart';
import 'package:nous/src/features/autogestao/saude/views/saude_paciente_view.dart';
import 'package:nous/src/features/autogestao/services/atuacao_cargos_service.dart';
import 'package:nous/src/features/autogestao/services/servicos_publicos_service.dart';
import 'package:nous/src/features/autogestao/views/autogestao_social_view.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_avaliar_entidade_servico.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_habilitar_prestador.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_relatar_problema_servico.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_votar_projeto.dart';
import 'package:nous/src/features/autogestao/views/gerencia_servico_publico_view.dart';
import 'package:nous/src/features/autogestao/views/governanca_gestao_view.dart';
import 'package:nous/src/features/autogestao/views/servico_publico_detalhe_view.dart';
import 'package:nous/src/features/autogestao/views/servicos_publicos_view.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/views/widgets/usuarios/dialog_convite_membro_loja.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late String cursoLayoutId;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('nous_resp_ui_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => tempDir.path,
    );
    BancoDadosService.resetDbInstanciaParaTestes();
    AtuacaoCargosService.resetarEstadoParaTestes();
    ServicosPublicosService.resetarEstadoParaTestes();
    EducacaoService.resetarEstadoParaTestes();
    SaudeService.resetarEstadoParaTestes();
    await BancoDadosService.inicializar();
    await ThemeController.init();

    final curso = await EducacaoService.criarCurso(
      titulo: 'Curso Teste Layout',
      tema: 'Design',
      descricao: 'Testando todas as abas em celular e desktop.',
      professorCpf: '11122233344',
      professorNome: 'Prof. Layout',
    );
    cursoLayoutId = curso.id;
  });

  tearDownAll(() async {
    try {
      final db = await BancoDadosService.db;
      await db.close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    try {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    } catch (_) {}
  });

  final tamanhos = <({String nome, Size size})>[
    (nome: 'Celular pequeno (360x640)', size: const Size(360, 640)),
    (nome: 'Celular padrão (390x844)', size: const Size(390, 844)),
    (nome: 'Tablet (768x1024)', size: const Size(768, 1024)),
    (nome: 'Desktop (1366x768)', size: const Size(1366, 768)),
  ];

  Widget envelopar(Widget child) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => PdvProvider()),
        ChangeNotifierProvider(create: (_) => NotificacoesProvider()),
      ],
      child: MaterialApp(home: child),
    );
  }

  Future<void> verificarSemOverflow(
    WidgetTester tester,
    Widget tela, {
    Future<void> Function(WidgetTester)? aposRender,
  }) async {
    final erros = <FlutterErrorDetails>[];
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      erros.add(details);
    };

    try {
      for (final t in tamanhos) {
        tester.view.physicalSize = t.size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(envelopar(tela));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        if (aposRender != null) {
          await aposRender(tester);
        }

        final overflows = erros.where(
          (e) =>
              e.exceptionAsString().contains('RenderFlex overflowed') ||
              e.exceptionAsString().contains('overflowed by'),
        );
        expect(
          overflows,
          isEmpty,
          reason:
              'Overflow detectado em ${t.nome}: ${overflows.map((e) => e.exceptionAsString()).join('; ')}',
        );
      }
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 2));
      FlutterError.onError = original;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
  }

  group('Auditoria Responsiva (Celular & Desktop) — Zero Overflow', () {
    testWidgets('Ágora e Autogestão exibem títulos corretos sem overflow', (tester) async {
      await verificarSemOverflow(
        tester,
        const AutogestaoSocialView(),
        aposRender: (t) async {
          expect(find.text('Ágora'), findsWidgets);
        },
      );

      await verificarSemOverflow(
        tester,
        const GovernancaGestaoView(),
        aposRender: (t) async {
          expect(find.text('Autogestão'), findsWidgets);
          expect(find.text('Pastas Sociais'), findsOneWidget);
        },
      );
    });

    testWidgets('Catálogo de Serviços Públicos e Trindade em Educação e Saúde sem overflow', (tester) async {
      await verificarSemOverflow(tester, const ServicosPublicosView());

      final edu = ServicoPublicoItem.porId('educacao')!;
      await verificarSemOverflow(
        tester,
        ServicoPublicoDetalheView(servico: edu),
        aposRender: (t) async {
          expect(find.text('Aluno'), findsOneWidget);
          expect(find.text('Professor'), findsOneWidget);
          expect(find.text('Gerência'), findsOneWidget);
          await t.drag(find.byType(ListView).first, const Offset(0, -350));
          await t.pump();
          expect(find.text('Propor Projeto'), findsOneWidget);
        },
      );

      final saude = ServicoPublicoItem.porId('saude')!;
      await verificarSemOverflow(
        tester,
        ServicoPublicoDetalheView(servico: saude),
        aposRender: (t) async {
          expect(find.text('Paciente'), findsOneWidget);
          expect(find.text('Médico'), findsOneWidget);
          expect(find.text('Gerência'), findsOneWidget);
        },
      );
    });

    testWidgets('Telas de Gerência, Educação (Aluno, Professor, Sala) e Saúde (Paciente, Médico) sem overflow', (tester) async {
      final edu = ServicoPublicoItem.porId('educacao')!;
      await verificarSemOverflow(
        tester,
        GerenciaServicoPublicoView(servico: edu),
      );
      await verificarSemOverflow(tester, const EducacaoAlunoView());
      await verificarSemOverflow(tester, const EducacaoProfessorView());
      await verificarSemOverflow(
        tester,
        SalaCursoView(cursoId: cursoLayoutId),
      );
      await verificarSemOverflow(tester, const SaudePacienteView());
      await verificarSemOverflow(tester, const SaudeMedicoView());
    });

    testWidgets('Todos os diálogos de Autogestão, Educação, Saúde e Convite (Nome/CNPJ) sem overflow em 360x640', (tester) async {
      final theme = ThemeController.currentTheme.value;
      final edu = ServicoPublicoItem.porId('educacao')!;
      final agora = DateTime.now();

      await verificarSemOverflow(
        tester,
        Scaffold(
          body: DialogRelatarProblemaServico(
            theme: theme,
            servico: edu,
            autorCpf: '11122233344',
            autorNome: 'João',
          ),
        ),
      );

      await verificarSemOverflow(
        tester,
        Scaffold(
          body: DialogAvaliarEntidadeServico(
            theme: theme,
            titulo: 'Avaliar Curso',
            subtitulo: 'Deixe seu parecer público',
          ),
        ),
      );

      await verificarSemOverflow(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: DialogVotarProjeto(
              theme: theme,
              tituloProjeto: 'Projeto Escola Livre',
              favoravelInicial: true,
            ),
          ),
        ),
      );

      await verificarSemOverflow(
        tester,
        Scaffold(
          body: DialogHabilitarPrestador(
            theme: theme,
            servico: edu,
            cpfUsuario: '11122233344',
            nomeUsuario: 'Clara',
            pastasDisponiveis: const [],
          ),
        ),
      );

      await verificarSemOverflow(
        tester,
        Scaffold(
          body: DialogCriarCurso(
            theme: theme,
            professor: PrestadorServicoPublico(
              id: 'p1',
              servicoPublicoId: 'educacao',
              cpf: '11122233344',
              nome: 'Clara',
              cargo: 'Professor',
              criadoEm: agora,
              atualizadaEm: agora,
            ),
            pastasDisponiveis: const [],
          ),
        ),
      );

      await verificarSemOverflow(
        tester,
        Scaffold(
          body: DialogAgendarConsultaSaude(
            theme: theme,
            agenda: AgendaDisponibilidadeSaude(
              id: 'a1',
              medicoCpf: '44455566677',
              medicoNome: 'Dra. Ana',
              especialidade: 'Clínica Geral',
              diasHorariosResumo: 'Seg a Sex 08h-12h',
              criadaEm: agora,
              atualizadaEm: agora,
            ),
            pacienteCpf: '55566677788',
            pacienteNome: 'Marcos',
          ),
        ),
      );

      await verificarSemOverflow(
        tester,
        Scaffold(
          body: DialogAtendimentoMedico(
            theme: theme,
            consulta: ConsultaSaude(
              id: 'c1',
              pacienteCpf: '55566677788',
              pacienteNome: 'Marcos',
              medicoCpf: '44455566677',
              medicoNome: 'Dra. Ana',
              especialidade: 'Clínica Geral',
              dataHoraAgendada: agora,
              criadaEm: agora,
              atualizadaEm: agora,
            ),
          ),
        ),
      );

      final clinica = Loja(
        id: 'loja_busca_1',
        cpfDonoOriginal: '44455566677',
        nome: 'Clínica Popular Horizonte',
        cnpj: '11222333000144',
        telefone: '11988887777',
        endereco: 'Av. Comunidade',
        numero: '50',
        email: 'horizonte@nous.org',
        categorias: 'Saúde / Clínica',
        tags: 'saude',
      );

      await verificarSemOverflow(
        tester,
        Scaffold(
          body: DialogConviteMembroLoja(
            theme: theme,
            membrosAtuais: const [],
            buscarConta: (_) async => null,
            onEnviar: (_, _) {},
            perfisDisponiveis: [clinica],
            onEnviarPerfilProfissional: (_, _) {},
          ),
        ),
        aposRender: (t) async {
          await t.enterText(find.byType(TextField), '11222333');
          await t.tap(find.text('Buscar'));
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 40)),
          );
          await t.pump();
          expect(find.text('Clínica Popular Horizonte'), findsOneWidget);
        },
      );
    });

    testWidgets('PerfilSocialView com Cargos Fixados renderiza sem overflow', (tester) async {
      final usuario = UsuarioNous(
        cpf: '11122233344',
        nome: 'Dra. Ana Silva',
        apelido: 'Dra. Ana',
        biografia: 'Médica comunitária no Nous.',
        dataNascimento: '01/01/1988',
      );
      await verificarSemOverflow(
        tester,
        PerfilSocialView(usuarioAlvo: usuario),
      );
    });
  });
}
