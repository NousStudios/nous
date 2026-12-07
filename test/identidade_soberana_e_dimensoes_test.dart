import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/floating_bottom_nav_bar.dart';
import 'package:nous/src/features/auth/models/biometria_dispositivo.dart';
import 'package:nous/src/features/auth/models/registro_identidade.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/services/biometrias_dispositivo_service.dart';
import 'package:nous/src/features/auth/services/registros_identidade_service.dart';
import 'package:nous/src/features/auth/views/dialogs/dialog_onboarding_identidade_nous.dart';
import 'package:nous/src/features/auth/views/widgets/adicionar_email_dialog.dart';
import 'package:nous/src/features/auth/views/widgets/cadastrar_nome_usuario_dialog.dart';
import 'package:nous/src/features/auth/views/widgets/contas/secao_emails_usuario.dart';
import 'package:nous/src/features/auth/views/widgets/ficha_usuario/adicionar_registro_identidade_dialog.dart';
import 'package:nous/src/features/auth/views/widgets/ficha_usuario/bloco_biometrias_usuario.dart';
import 'package:nous/src/features/auth/views/widgets/ficha_usuario/bloco_registros_identidade_usuario.dart';
import 'package:nous/src/features/auth/views/widgets/ficha_usuario_dialog.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const cpfCidadao = '52998224725';
  const cpfEmissor = '11144477735';
  const cpfTerceiro = '71428793860';
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('nous_identidade_dim_test_');

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );

    SharedPreferences.setMockInitialValues({});
    BancoDadosService.resetDbInstanciaParaTestes();
    await BancoDadosService.db;
  });

  tearDownAll(() async {
    try {
      final db = await BancoDadosService.db;
      await db.close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Banco de Dados de Biometrias (Dispositivos Confiáveis)', () {
    test('registra múltiplos aparelhos, revoga, mescla e exclui logicamente',
        () async {
      final d1 = await BiometriasDispositivoService.registrarOuAtualizarDispositivo(
        cpf: cpfCidadao,
        idDispositivo: 'android_moto_g',
        modeloAparelho: 'Moto G54',
        tipoBiometria: 'fingerprint',
      );
      final d2 = await BiometriasDispositivoService.registrarOuAtualizarDispositivo(
        cpf: cpfCidadao,
        idDispositivo: 'android_samsung_a54',
        modeloAparelho: 'Galaxy A54',
        tipoBiometria: 'face',
      );

      expect(d1, isNotNull);
      expect(d2, isNotNull);
      expect(d1!.chavePublicaDispositivo, isNotEmpty);

      final todos = await BiometriasDispositivoService.listarPorCpf(cpfCidadao);
      expect(todos.length, 2);

      // Revoga apenas o primeiro dispositivo
      final revogadoOk = await BiometriasDispositivoService.revogarDispositivo(
        cpf: cpfCidadao,
        id: d1.id,
      );
      expect(revogadoOk, isTrue);

      final apenasAtivos = await BiometriasDispositivoService.listarPorCpf(
        cpfCidadao,
        incluirRevogados: false,
      );
      expect(apenasAtivos.length, 1);
      expect(apenasAtivos.first.idDispositivo, 'android_samsung_a54');

      // Mesclagem monotônica preserva revogação mesmo contra cópia mais nova não revogada
      final copiaRevogada = (await BiometriasDispositivoService.buscarPorId(d1.id))!;
      final copiaAntigaSemRevogar = BiometriaDispositivo(
        id: d1.id,
        cpf: cpfCidadao,
        idDispositivo: 'android_moto_g',
        revogado: false,
        atualizadaEm: DateTime.now().add(const Duration(minutes: 5)).toUtc().toIso8601String(),
      );
      expect(copiaRevogada.mesclarCom(copiaAntigaSemRevogar).revogado, isTrue);

      // Exclusão lógica remove da listagem ativa
      expect(
        await BiometriasDispositivoService.excluirLogicamente(
          cpf: cpfCidadao,
          id: d2!.id,
        ),
        isTrue,
      );
      final aposExclusao = await BiometriasDispositivoService.listarPorCpf(cpfCidadao);
      expect(aposExclusao.any((e) => e.id == d2.id), isFalse);
    });
  });

  group('Registros da Identidade (Saúde, Patrimônio, Jurídico, Documentos)', () {
    test(
        'suporta autodeclaração, atestado Ed25519 de terceiros, camadas de visibilidade e detecção de adulteração',
        () async {
      // 1. Registro de emergência autodeclarado (visível a qualquer pessoa)
      final regEmergencia =
          await RegistrosIdentidadeService.salvarRegistroAutodeclarado(
        cpf: cpfCidadao,
        categoria: CategoriaRegistroIdentidade.saude,
        titulo: 'Alergia grave a Dipirona',
        descricao: 'Evitar analgésicos derivados em pronto-socorro.',
        camada: CamadaVisibilidadeIdentidade.emergencia,
      );
      expect(regEmergencia, isNotNull);
      expect(
        await RegistrosIdentidadeService.verificarAssinaturaRegistro(regEmergencia!),
        isTrue,
      );

      // 2. Registro sigiloso atestado por terceiro com Ed25519
      final regAtestado =
          await RegistrosIdentidadeService.emitirAtestadoAssinado(
        cpfTitular: cpfCidadao,
        cpfEmissor: cpfEmissor,
        nomeEmissor: 'Cartório Coletivo',
        categoria: CategoriaRegistroIdentidade.patrimonio,
        titulo: 'Imóvel Residencial Quitada',
        descricao: 'Matrícula 4421-B registrada em assembleia.',
        camada: CamadaVisibilidadeIdentidade.privadoAutorizado,
      );
      expect(regAtestado, isNotNull);
      expect(regAtestado!.autodeclarado, isFalse);
      expect(
        await RegistrosIdentidadeService.verificarAssinaturaRegistro(regAtestado),
        isTrue,
      );

      // Adulteração do título invalida a assinatura Ed25519
      final adulterado = regAtestado.copyWith(titulo: 'Imóvel Falsificado');
      expect(
        await RegistrosIdentidadeService.verificarAssinaturaRegistro(adulterado),
        isFalse,
      );

      // 3. Registro público jurídico
      final regPublico =
          await RegistrosIdentidadeService.salvarRegistroAutodeclarado(
        cpf: cpfCidadao,
        categoria: CategoriaRegistroIdentidade.juridico,
        titulo: 'Certidão Negativa Comunitária',
        camada: CamadaVisibilidadeIdentidade.publico,
      );
      expect(regPublico, isNotNull);

      // Titular vê todos os 3
      final visaoTitular = await RegistrosIdentidadeService.listarPorCpf(
        cpfCidadao,
        cpfVisualizador: cpfCidadao,
      );
      expect(visaoTitular.length, 3);

      // Terceiro não autorizado vê apenas Público + Emergência (não vê Sigiloso)
      final visaoTerceiro = await RegistrosIdentidadeService.listarPorCpf(
        cpfCidadao,
        cpfVisualizador: cpfTerceiro,
      );
      expect(visaoTerceiro.length, 2);
      expect(visaoTerceiro.any((r) => r.id == regAtestado.id), isFalse);

      // Terceiro autorizado passa a ver o registro sigiloso também
      final visaoAutorizada = await RegistrosIdentidadeService.listarPorCpf(
        cpfCidadao,
        cpfVisualizador: cpfTerceiro,
        cpfsAutorizados: [cpfTerceiro],
      );
      expect(visaoAutorizada.length, 3);

      // Exclusão lógica remove da lista
      expect(
        await RegistrosIdentidadeService.excluirLogicamente(
          cpf: cpfCidadao,
          id: regPublico!.id,
        ),
        isTrue,
      );
      final aposExcluir = await RegistrosIdentidadeService.listarPorCpf(
        cpfCidadao,
        cpfVisualizador: cpfCidadao,
      );
      expect(aposExcluir.length, 2);
    });
  });

  group('Simulação multi-resolução (sem overflow em 5 tamanhos de tela)', () {
    final dimensoes = <String, Size>{
      'celular_pequeno_320x568': const Size(320, 568),
      'celular_medio_375x667': const Size(375, 667),
      'celular_grande_412x915': const Size(412, 915),
      'tablet_768x1024': const Size(768, 1024),
      'desktop_1280x800': const Size(1280, 800),
    };

    final cpfsPorDimensao = <String>[
      '52998224725',
      '11144477735',
      '71428793860',
      '16899535009',
      '47192956813',
    ];
    var idxDimensao = 0;

    for (final entry in dimensoes.entries) {
      final cpfTeste = cpfsPorDimensao[idxDimensao++ % cpfsPorDimensao.length];
      testWidgets(
          'Telas de cadastro e Identidade do Usuário sem overflow em ${entry.key}',
          (tester) async {
        tester.view.physicalSize = entry.value;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final theme = ThemeController.currentTheme.value;
        final auth = AuthProvider();
        final pdv = PdvProvider();
        auth.updateCpf(cpfTeste);

        final conta = UsuarioNous(
          cpf: cpfTeste,
          nome: 'Danilo Silva',
          apelido: 'Dan',
          nomeDeUsuario: 'dansilva_01',
          dataNascimento: '01/01/1995',
          tipoSanguineo: 'O+',
          emails: ['dan@gmail.com'],
          emailsVerificados: ['dan@gmail.com'],
        );

        // 1. CadastrarNomeUsuarioDialog
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CadastrarNomeUsuarioDialog(
                cpf: cpfTeste,
                theme: theme,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 2. DialogOnboardingIdentidadeNous
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DialogOnboardingIdentidadeNous(
                cpf: cpfTeste,
                username: 'dansilva_01',
                theme: theme,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 3. SecaoEmailsUsuario + AdicionarEmailDialog
        await tester.pumpWidget(
          ChangeNotifierProvider<AuthProvider>.value(
            value: auth,
            child: MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: SecaoEmailsUsuario(
                    theme: theme,
                    conta: conta.copyWith(emails: [], emailsVerificados: []),
                    autenticandoGoogle: false,
                    aoConectarGoogle: () {},
                    aoAdicionarEmail: () {},
                    aoEntrarComEmail: (_) {},
                    aoExcluirEmail: (_) {},
                    aoEntrarOffline: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 4. AdicionarRegistroIdentidadeDialog
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AdicionarRegistroIdentidadeDialog(theme: theme),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 5. FichaUsuarioDialog (com BlocoRegistrosIdentidadeUsuario e BlocoBiometriasUsuario)
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider<PdvProvider>.value(value: pdv),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => ElevatedButton(
                    onPressed: () => FichaUsuarioDialog.mostrar(
                      ctx,
                      theme: theme,
                      usuario: conta,
                    ),
                    child: const Text('Abrir Ficha'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Abrir Ficha'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(tester.takeException(), isNull);

        // Fecha diálogo para não deixar timers/overlays pendentes
        await tester.ensureVisible(find.text('Fechar'));
        await tester.tap(find.text('Fechar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(BlocoRegistrosIdentidadeUsuario), findsNothing);
        expect(find.byType(BlocoBiometriasUsuario), findsNothing);
        expect(find.byType(AdicionarEmailDialog), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        pdv.dispose();
        auth.dispose();
        await tester.pump(const Duration(seconds: 11));
      });
    }

    testWidgets(
        'FloatingBottomNavBar respeita padding inferior do sistema Android',
        (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(
            size: Size(360, 800),
            padding: EdgeInsets.only(bottom: 48),
          ),
          child: MaterialApp(
            home: Scaffold(
              bottomNavigationBar: FloatingBottomNavBar(maxWidth: 420),
            ),
          ),
        ),
      );
      await tester.pump();

      final paddings = tester.widgetList<Padding>(find.byType(Padding));
      final achou = paddings.any((p) {
        final edge = p.padding;
        return edge is EdgeInsets && edge.bottom == 64.0;
      });
      expect(achou, isTrue);
    });
  });
}
