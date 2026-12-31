import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/auth/services/cpf_validator.dart';
import 'package:nous/src/features/auth/services/google_oauth_service.dart';
import 'package:nous/src/features/auth/views/dialogs/dialog_onboarding_identidade_nous.dart';
import 'package:nous/src/features/auth/views/widgets/adicionar_email_dialog.dart';
import 'package:nous/src/features/auth/views/widgets/cadastrar_nome_usuario_dialog.dart';
import 'package:nous/src/features/auth/views/widgets/contas/secao_emails_usuario.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const cpfNovoUsuario = '52998224725';
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('nous_sim_novo_usuario_');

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

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final auth = AuthProvider();
    await auth.excluirConta(cpfNovoUsuario);
  });

  group('Simulação completa: novo usuário criando conta', () {
    test('1. Validação de CPF e detecção de conta inexistente no banco local',
        () async {
      final auth = AuthProvider();

      // CPF vazio / inválido / incompleto
      auth.updateCpf('');
      expect(auth.isValid, isFalse);
      auth.updateCpf('11111111111');
      expect(auth.isValid, isFalse);
      auth.updateCpf('52998224720');
      expect(auth.isValid, isFalse);

      // CPF válido mas ainda sem cadastro -> dispara fluxo de nova conta
      auth.updateCpf(CpfValidator.format(cpfNovoUsuario));
      expect(auth.isValid, isTrue);
      expect(auth.cpf, cpfNovoUsuario);
      expect(await auth.buscarConta(), isFalse);
      expect(auth.contaAtual, isNull);
    });

    testWidgets(
        '2. CadastrarNomeUsuarioDialog: campo vazio, curto, inválido, normalização e sucesso',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      String? resultado;
      final theme = ThemeController.currentTheme.value;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  resultado = await CadastrarNomeUsuarioDialog.mostrar(
                    context,
                    cpf: cpfNovoUsuario,
                    theme: theme,
                  );
                },
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      // Tentativa com campo vazio
      await tester.tap(find.text('Salvar Nome de Usuário'));
      await tester.pump();
      expect(find.text('Informe um nome de usuário.'), findsOneWidget);

      // Tentativa com menos de 3 caracteres
      await tester.enterText(find.byType(TextField), 'ab');
      await tester.tap(find.text('Salvar Nome de Usuário'));
      await tester.pump();
      expect(
        find.text('O nome de usuário deve ter no mínimo 3 caracteres.'),
        findsOneWidget,
      );

      // Tentativa com caracteres inválidos
      await tester.enterText(find.byType(TextField), 'dan@!');
      await tester.tap(find.text('Salvar Nome de Usuário'));
      await tester.pump();
      expect(
        find.text(
          'Use apenas letras minúsculas, números, ponto (.) ou sublinhado (_).',
        ),
        findsOneWidget,
      );

      // Entrada com maiúsculas/espaços -> formatador normaliza automaticamente
      await tester.enterText(find.byType(TextField), 'Dan Silva_01 ');
      await tester.tap(find.text('Salvar Nome de Usuário'));
      await tester.pumpAndSettle();

      expect(resultado, 'dansilva_01');

      // Novo usuário pode voltar/cancelar se errou o CPF
      resultado = 'nao_alterado';
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Voltar / Cancelar'));
      await tester.pumpAndSettle();
      expect(resultado, isNull);
    });

    testWidgets(
        '3. DialogOnboardingIdentidadeNous: validação de nome, termos, privacidade e conclusão',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      ResultadoOnboardingIdentidade? resultado;
      final theme = ThemeController.currentTheme.value;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  resultado = await DialogOnboardingIdentidadeNous.mostrar(
                    context,
                    cpf: cpfNovoUsuario,
                    username: 'dansilva_01',
                    theme: theme,
                  );
                },
                child: const Text('Abrir Onboarding'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir Onboarding'));
      await tester.pumpAndSettle();

      final botaoConcluir = find.text('Concluir Criação da Conta');

      // Tentativa sem nome obrigatório
      await tester.ensureVisible(botaoConcluir);
      await tester.tap(botaoConcluir);
      await tester.pump();
      expect(
        find.text('Informe seu nome completo para a sua identidade.'),
        findsOneWidget,
      );

      // Preenche nome completo, mas tenta concluir sem aceitar os termos
      final camposTexto = find.byType(TextField);
      await tester.enterText(camposTexto.first, 'Danilo Silva');
      await tester.ensureVisible(botaoConcluir);
      await tester.tap(botaoConcluir);
      await tester.pump();
      expect(
        find.text(
          'Aceite os Termos de Uso e Política de Privacidade (LGPD) para continuar.',
        ),
        findsOneWidget,
      );

      // Alterna privacidade (marca nome como público) e aceita os termos
      await tester.ensureVisible(find.text('Nome Completo público'));
      await tester.tap(find.text('Nome Completo público'));
      await tester.pump();

      final checkboxTermos = find.byType(Checkbox);
      await tester.ensureVisible(checkboxTermos);
      await tester.tap(checkboxTermos);
      await tester.pump();

      await tester.ensureVisible(botaoConcluir);
      await tester.tap(botaoConcluir);
      await tester.pumpAndSettle();

      expect(resultado, isNotNull);
      expect(resultado!.nome, 'Danilo Silva');
      expect(resultado!.apelido, 'dansilva_01');
      expect(resultado!.dadosPrivados.contains('nome'), isFalse);
      expect(resultado!.termosAceitosVersao, isNotEmpty);
      expect(resultado!.termosAceitosEm, isNotEmpty);
    });

    test('4. Persistência da nova conta, vínculo de e-mail e exclusão',
        () async {
      final auth = AuthProvider();
      auth.updateCpf(cpfNovoUsuario);

      await auth.registrarNovaContaCompleta(
        nome: 'Danilo Silva',
        apelido: 'dansilva_01',
        nomeDeUsuario: 'dansilva_01',
        foto: '',
        biografia: 'Comerciante local',
        dadosPrivados: UsuarioNous.dadosPrivadosPadrao,
        termosAceitosVersao: '1.0',
        termosAceitosEm: '2026-12-07T15:00:00',
      );

      expect(auth.contaAtual, isNotNull);
      expect(auth.contaAtual!.nome, 'Danilo Silva');
      expect(auth.contaAtual!.nomeDeUsuario, 'dansilva_01');
      expect(auth.contaAtual!.emails, isEmpty);

      // E-mail não verificado ainda exige OAuth
      await auth.adicionarEmail('legado@exemplo.com', verificadoGoogle: false);
      expect(auth.contaAtual!.emailEstaVerificado('legado@exemplo.com'), isFalse);

      // E-mail autenticado via Google é marcado como verificado
      await auth.adicionarEmail('dan@gmail.com', verificadoGoogle: true);
      expect(auth.contaAtual!.emailEstaVerificado('dan@gmail.com'), isTrue);
      auth.definirEmailAtivo('dan@gmail.com');
      expect(auth.emailAtivo, 'dan@gmail.com');

      // Reabrindo a conta pelo CPF encontra os dados persistidos
      final authNovo = AuthProvider();
      authNovo.updateCpf(cpfNovoUsuario);
      expect(await authNovo.buscarConta(), isTrue);
      expect(authNovo.contaAtual!.emailEstaVerificado('dan@gmail.com'), isTrue);

      // Exclusão limpa a conta
      await authNovo.excluirConta(cpfNovoUsuario);
      expect(authNovo.contaAtual, isNull);
    });

    testWidgets(
        '5. AdicionarEmailDialog exibe botão de conexão Google e permite fechar',
        (tester) async {
      final auth = AuthProvider();
      final theme = ThemeController.currentTheme.value;

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => AdicionarEmailDialog.mostrar(
                    context,
                    theme: theme,
                  ),
                  child: const Text('Vincular E-mail'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Vincular E-mail'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Vincular E-mail'),
        ),
        findsOneWidget,
      );
      expect(find.text('Adicionar manualmente (offline)'), findsOneWidget);
      expect(find.text('Continuar com Google'), findsOneWidget);
    });

    test('6. Todos os cenários de retorno/falha do Google OAuth2 após cadastro',
        () {
      // Falha de DNS sem internet geral
      const erroDns = SocketException(
        "Failed host lookup: 'oauth2.googleapis.com'",
        osError: OSError('No address associated with hostname', 7),
      );
      expect(
        GoogleOAuthService.formatarErroAutenticacao(
          erroDns,
          etapa: 'troca_token',
          diagnosticoRede: 'sem_internet_geral',
        ),
        contains('sem acesso à internet'),
      );

      // Falha de DNS apenas no host OAuth
      expect(
        GoogleOAuthService.formatarErroAutenticacao(
          erroDns,
          etapa: 'troca_token',
          diagnosticoRede: 'apenas_oauth_bloqueado',
        ),
        contains('oauth2.googleapis.com'),
      );

      // Timeout
      expect(
        GoogleOAuthService.extrairCodigoDiagnostico(
          TimeoutException('timeout'),
          etapa: 'aguardando_retorno',
        ),
        'OAUTH_TIMEOUT_AGUARDANDO_RETORNO',
      );

      // Falha TLS (data/hora ou proxy)
      expect(
        GoogleOAuthService.extrairCodigoDiagnostico(
          const HandshakeException('tls'),
          etapa: 'troca_token',
        ),
        'OAUTH_TLS_TROCA_TOKEN',
      );
    });

    testWidgets(
        '7. SecaoEmailsUsuario: permite entrar offline sem e-mail verificado e oculta após verificar',
        (tester) async {
      final theme = ThemeController.currentTheme.value;
      var entrouOffline = false;

      const contaSemEmail = UsuarioNous(
        cpf: cpfNovoUsuario,
        nome: 'Danilo Silva',
        nomeDeUsuario: 'dansilva_01',
        dataNascimento: '',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SecaoEmailsUsuario(
                theme: theme,
                conta: contaSemEmail,
                autenticandoGoogle: false,
                aoConectarGoogle: () {},
                aoAdicionarEmail: () {},
                aoEntrarComEmail: (_) {},
                aoExcluirEmail: (_) {},
                aoEntrarOffline: () => entrouOffline = true,
              ),
            ),
          ),
        ),
      );

      final botaoOffline =
          find.text('Entrar sem internet (autenticar e-mail depois)');
      expect(botaoOffline, findsOneWidget);
      await tester.tap(botaoOffline);
      await tester.pump();
      expect(entrouOffline, isTrue);

      // Com e-mail já verificado pelo Google, não precisa mais do botão offline
      const contaVerificada = UsuarioNous(
        cpf: cpfNovoUsuario,
        nome: 'Danilo Silva',
        nomeDeUsuario: 'dansilva_01',
        dataNascimento: '',
        emails: ['dan@gmail.com'],
        emailsVerificados: ['dan@gmail.com'],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SecaoEmailsUsuario(
                theme: theme,
                conta: contaVerificada,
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
      );

      expect(
        find.text('Entrar sem internet (autenticar e-mail depois)'),
        findsNothing,
      );
    });

    test(
        '8. Cenário César: e-mail autenticado via Google não é perdido após atualização/sobrescrita',
        () async {
      final auth = AuthProvider();
      auth.updateCpf(cpfNovoUsuario);
      await auth.registrarNovaContaCompleta(
        nome: 'César Augusto',
        apelido: 'César',
        nomeDeUsuario: 'cesar.augusto',
        foto: '',
        biografia: '',
        dadosPrivados: UsuarioNous.dadosPrivadosPadrao,
        termosAceitosVersao: '1.0',
        termosAceitosEm: '2026-12-07T17:00:00',
      );

      // César autentica o e-mail pelo Google OAuth2
      await auth.adicionarEmail('cesar@gmail.com', verificadoGoogle: true);
      expect(auth.contaAtual!.emailEstaVerificado('cesar@gmail.com'), isTrue);

      // 1) Simula salvamento vindo de snapshot antigo/parcial sem emailsVerificados
      final snapshotSemVerificados = auth.contaAtual!.copyWith(
        emailsVerificados: const [],
      );
      await ContasNousService.salvar(snapshotSemVerificados);
      final aposSalvar = await ContasNousService.buscarPorCpf(cpfNovoUsuario);
      expect(aposSalvar!.emailEstaVerificado('cesar@gmail.com'), isTrue);

      // 2) Mesmo se a linha de contas_usuarios perder emailsVerificados por completo,
      // PreferenciasSoberanasService reconcilia automaticamente ao buscar a conta
      await ContasNousService.salvar(
        snapshotSemVerificados,
        permitirRemoverEmailsVerificados: true,
      );
      final authReaberto = AuthProvider();
      authReaberto.updateCpf(cpfNovoUsuario);
      expect(await authReaberto.buscarConta(), isTrue);
      expect(
        authReaberto.contaAtual!.emailEstaVerificado('cesar@gmail.com'),
        isTrue,
      );

      // 3) Remoção explícita apaga de ambos os locais
      await authReaberto.removerEmail('cesar@gmail.com');
      expect(
        authReaberto.contaAtual!.emailEstaVerificado('cesar@gmail.com'),
        isFalse,
      );
    });

    testWidgets(
        '9. CustomAppBar exibe ícone de e-mail pendente no modo offline e oculta ao autenticar',
        (tester) async {
      final auth = AuthProvider();
      final notif = NotificacoesProvider();
      final pdv = PdvProvider();
      auth.updateCpf(cpfNovoUsuario);
      const contaOffline = UsuarioNous(
        cpf: cpfNovoUsuario,
        nome: 'Danilo Silva',
        apelido: 'Dan',
        nomeDeUsuario: 'dan.offline',
        dataNascimento: '',
      );
      auth.atualizarContaNoCache(contaOffline);
      // Define contaAtual via fluxo síncrono em memória sem bloquear FakeAsync no SQLite
      await tester.runAsync(() async {
        await auth.registrarNovaContaCompleta(
          nome: 'Danilo Silva',
          apelido: 'Dan',
          nomeDeUsuario: 'dan.offline',
          foto: '',
          biografia: '',
          dadosPrivados: UsuarioNous.dadosPrivadosPadrao,
          termosAceitosVersao: '1.0',
          termosAceitosEm: '2026-12-07T18:00:00',
        );
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<NotificacoesProvider>.value(value: notif),
            ChangeNotifierProvider<PdvProvider>.value(value: pdv),
          ],
          child: const MaterialApp(
            home: Scaffold(
              appBar: CustomAppBar(title: 'Teste', showBackButton: false),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byIcon(Icons.mark_email_unread_outlined), findsOneWidget);

      await tester.runAsync(() async {
        await auth.adicionarEmail('dan@gmail.com', verificadoGoogle: true);
      });
      await tester.pump();
      expect(find.byIcon(Icons.mark_email_unread_outlined), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      pdv.dispose();
      notif.dispose();
      auth.dispose();
      await tester.pump(const Duration(seconds: 2));
    });
  });
}
