import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/chat/models/conversa_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/notificacoes/models/convite_loja.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/notificacoes/services/convites_service.dart';
import 'package:nous/src/features/notificacoes/services/gerenciador_acoes_notificacao.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/models/referencia_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const cpfDono = '52998224725';
  const cpfConvidado = '11144477735';
  late Directory tempDir;

  ConviteLoja criarConvite({
    String id = 'conv_1',
    String lojaId = 'loja_1',
    String nomeLoja = 'Loja Teste',
    PapelMembro papel = PapelMembro.funcionario,
    TipoNotificacao tipo = TipoNotificacao.conviteEntrada,
    String dadoSolicitado = '',
    DateTime? atualizadaEm,
    bool excluido = false,
  }) =>
      ConviteLoja(
        id: id,
        cpfConvidante: cpfDono,
        nomeConvidante: 'Dono Teste',
        cpfDonoOriginal: cpfDono,
        cpfConvidado: cpfConvidado,
        lojaId: lojaId,
        nomeLoja: nomeLoja,
        papel: papel,
        dataHora: DateTime(2026, 11, 1, 10, 0),
        tipo: tipo,
        dadoSolicitado: dadoSolicitado,
        atualizadaEm: atualizadaEm,
        excluido: excluido,
      );

  Loja criarLoja({List<MembroLoja>? membros}) => Loja(
        id: 'loja_1',
        nome: 'Loja Teste',
        cnpj: '11.111.111/0001-11',
        telefone: '11999999999',
        endereco: 'Rua Central',
        numero: '100',
        email: 'loja@teste.com',
        categorias: 'Geral',
        tags: 'teste',
        cpfDonoOriginal: cpfDono,
        membros: membros ??
            [
              MembroLoja(
                cpf: cpfDono,
                nome: 'Dono Teste',
                papel: PapelMembro.dono,
                desde: DateTime(2026, 1, 1),
              ),
            ],
      );

  Future<BuildContext> montarContextoAcoes(
    WidgetTester tester, {
    required AuthProvider auth,
    required PdvProvider pdv,
    required NotificacoesProvider notificacoes,
  }) async {
    late BuildContext captured;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<PdvProvider>.value(value: pdv),
          ChangeNotifierProvider<NotificacoesProvider>.value(value: notificacoes),
        ],
        child: MaterialApp(
          home: Scaffold(body: Builder(builder: (ctx) { captured = ctx; return const SizedBox.shrink(); })),
        ),
      ),
    );
    return captured;
  }

  Future<AuthProvider> criarAuthLogado(String cpf, String nome) async {
    await ContasNousService.salvar(
      UsuarioNous(cpf: cpf, nome: nome, dataNascimento: '1990-01-01'),
      permitirReativacao: true,
    );
    final auth = AuthProvider();
    auth.updateCpf(cpf);
    await auth.buscarConta();
    return auth;
  }

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = Directory.systemTemp.createTempSync('nous_notif_sync_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall _) async => tempDir.path,
    );
    BancoDadosService.resetDbInstanciaParaTestes();
    await BancoDadosService.inicializar();
  });

  tearDownAll(() async {
    try {
      final db = await BancoDadosService.db;
      await db.close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final db = await BancoDadosService.db;
    for (final t in ['convites', 'lojas', 'referencias_loja', 'contas', 'conversas', 'mensagens_chat', 'preferencias_usuario']) {
      try { await db.delete(t); } catch (_) {}
    }
  });

  group('NotificacoesProvider — dispensas por loja, drenagem offline e recusa', () {
    test('dispensarNotificacoesLoja persiste localmente e carregarDispensadasLoja restaura', () async {
      final provider1 = NotificacoesProvider();
      await provider1.dispensarNotificacoesLoja('loja_a', ['n1', 'n2']);

      expect(provider1.estaDispensadaNaLoja('loja_a', 'n1'), isTrue);
      expect(provider1.estaDispensadaNaLoja('loja_a', 'n2'), isTrue);
      expect(provider1.obterDispensadasPorLoja('loja_a'), {'n1', 'n2'});
      expect(
        await PreferenciasSoberanasService.obterLista('nous_dispensas_pendentes_envio'),
        contains('loja_a'),
      );

      final provider2 = NotificacoesProvider();
      expect(provider2.estaDispensadaNaLoja('loja_a', 'n1'), isFalse);
      await provider2.carregarDispensadasLoja('loja_a');
      expect(provider2.estaDispensadaNaLoja('loja_a', 'n1'), isTrue);
      expect(provider2.estaDispensadaNaLoja('loja_a', 'n2'), isTrue);
    });

    test('dispensarNotificacoesLoja com originadoDaRede=true não enfileira pendência offline', () async {
      final provider = NotificacoesProvider();
      await provider.dispensarNotificacoesLoja('loja_b', ['n3'], originadoDaRede: true);

      expect(provider.estaDispensadaNaLoja('loja_b', 'n3'), isTrue);
      expect(
        await PreferenciasSoberanasService.obterLista('nous_dispensas_pendentes_envio'),
        isEmpty,
      );
    });

    test('drenarDispensasOffline preserva fila quando desconectado do balcão', () async {
      final provider = NotificacoesProvider();
      await provider.dispensarNotificacoesLoja('loja_offline', ['n_off']);
      await provider.drenarDispensasOffline();

      expect(
        await PreferenciasSoberanasService.obterLista('nous_dispensas_pendentes_envio'),
        contains('loja_offline'),
      );
    });

    test('recusar remove convite do estado e do SQLite e enfileira remoção offline', () async {
      await ConvitesService.adicionar(
        cpfConvidado,
        criarConvite(id: 'conv_recusar'),
        originadoDaRede: true,
      );

      final provider = NotificacoesProvider();
      await provider.carregarParaCpf(cpfConvidado);
      expect(provider.quantidadePendentes, 1);

      await provider.recusar('conv_recusar');

      expect(provider.quantidadePendentes, 0);
      expect(await ConvitesService.carregar(cpfConvidado), isEmpty);
      expect(
        await PreferenciasSoberanasService.obterLista('convites_pendentes_remocao'),
        contains('$cpfConvidado|conv_recusar'),
      );
    });
  });

  group('ConvitesService — tombstones', () {
    test('convite removido não ressuscita sem atualizadaEm posterior, mas aceita re-convite mais recente', () async {
      final tAntigo = DateTime.now().subtract(const Duration(minutes: 5));
      final convite = criarConvite(id: 'conv_tomb', atualizadaEm: tAntigo);

      await ConvitesService.adicionar(cpfConvidado, convite, originadoDaRede: true);
      expect((await ConvitesService.carregar(cpfConvidado)).length, 1);

      await ConvitesService.remover(cpfConvidado, 'conv_tomb', originadoDaRede: true);
      expect(await ConvitesService.carregar(cpfConvidado), isEmpty);

      await ConvitesService.adicionar(cpfConvidado, criarConvite(id: 'conv_tomb'), originadoDaRede: true);
      expect(await ConvitesService.carregar(cpfConvidado), isEmpty);

      await ConvitesService.salvar(cpfConvidado, [convite]);
      expect(await ConvitesService.carregar(cpfConvidado), isEmpty);

      final tNovo = DateTime.now().add(const Duration(seconds: 10));
      await ConvitesService.adicionar(
        cpfConvidado,
        criarConvite(id: 'conv_tomb', atualizadaEm: tNovo),
        originadoDaRede: true,
      );
      expect((await ConvitesService.carregar(cpfConvidado)).map((c) => c.id), ['conv_tomb']);
    });

    test('salvar aceita re-convite com atualizadaEm posterior após remoção lógica', () async {
      final tExclusao = DateTime.now();
      await ConvitesService.salvar(cpfConvidado, [
        criarConvite(id: 'conv_salva', atualizadaEm: tExclusao, excluido: true),
      ]);
      expect(await ConvitesService.carregar(cpfConvidado), isEmpty);

      await ConvitesService.salvar(cpfConvidado, [
        criarConvite(id: 'conv_salva', atualizadaEm: tExclusao),
      ]);
      expect(await ConvitesService.carregar(cpfConvidado), isEmpty);

      await ConvitesService.salvar(cpfConvidado, [
        criarConvite(id: 'conv_salva', atualizadaEm: tExclusao.add(const Duration(seconds: 5))),
      ]);
      expect((await ConvitesService.carregar(cpfConvidado)).map((c) => c.id), ['conv_salva']);
    });
  });

  group('GerenciadorAcoesNotificacao — consentimento e convites', () {
    testWidgets('aceitar e recusar conviteEntrada atualizam membros e referências', (tester) async {
      final convAceitar = criarConvite(id: 'conv_entrar', papel: PapelMembro.admin);
      final convRecusar = criarConvite(id: 'conv_recusar_entrar');
      late AuthProvider auth;
      late PdvProvider pdv;
      late NotificacoesProvider notificacoes;

      await tester.runAsync(() async {
        await LojasService.salvar(cpfDono, [criarLoja()]);
        await ConvitesService.salvar(cpfConvidado, [convAceitar, convRecusar]);
        auth = await criarAuthLogado(cpfConvidado, 'Convidado');
        pdv = PdvProvider();
        notificacoes = NotificacoesProvider();
        await notificacoes.carregarParaCpf(cpfConvidado);
      });

      final ctx = await montarContextoAcoes(tester, auth: auth, pdv: pdv, notificacoes: notificacoes);

      await tester.runAsync(() async {
        await GerenciadorAcoesNotificacao.recusarConvite(ctx, convRecusar);
      });
      await tester.pump();
      expect(notificacoes.convites.map((c) => c.id), ['conv_entrar']);

      await tester.runAsync(() async {
        await GerenciadorAcoesNotificacao.aceitarConvite(ctx, convAceitar);
      });
      await tester.pump();

      expect(notificacoes.convites, isEmpty);
      final lojaAtualizada = await tester.runAsync(() async => (await LojasService.carregar(cpfDono)).first);
      expect(
        lojaAtualizada!.membros.any((m) => m.cpf == cpfConvidado && m.papel == PapelMembro.admin),
        isTrue,
      );
      expect(pdv.lojas.any((l) => l.id == 'loja_1'), isTrue);
    });

    testWidgets('alteracaoPapel atualiza o papel do membro mediante consentimento', (tester) async {
      final convPapel = criarConvite(
        id: 'conv_papel',
        papel: PapelMembro.socio,
        tipo: TipoNotificacao.alteracaoPapel,
      );
      late AuthProvider auth;
      late PdvProvider pdv;
      late NotificacoesProvider notificacoes;

      await tester.runAsync(() async {
        final loja = criarLoja(
          membros: [
            MembroLoja(cpf: cpfDono, nome: 'Dono', papel: PapelMembro.dono, desde: DateTime(2026, 1, 1)),
            MembroLoja(cpf: cpfConvidado, nome: 'Sócio', papel: PapelMembro.funcionario, desde: DateTime(2026, 1, 2)),
          ],
        );
        await LojasService.salvar(cpfDono, [loja]);
        await LojasService.adicionarReferencia(
          cpfConvidado,
          const ReferenciaLoja(lojaId: 'loja_1', cpfDonoOriginal: cpfDono),
        );
        await ConvitesService.salvar(cpfConvidado, [convPapel]);
        auth = await criarAuthLogado(cpfConvidado, 'Sócio');
        pdv = PdvProvider();
        notificacoes = NotificacoesProvider();
        await notificacoes.carregarParaCpf(cpfConvidado);
      });

      final ctx = await montarContextoAcoes(tester, auth: auth, pdv: pdv, notificacoes: notificacoes);
      await tester.runAsync(() => GerenciadorAcoesNotificacao.aceitarConvite(ctx, convPapel));
      await tester.pump();

      final lojaAtualizada = await tester.runAsync(() async => (await LojasService.carregar(cpfDono)).first);
      expect(lojaAtualizada!.membros.firstWhere((m) => m.cpf == cpfConvidado).papel, PapelMembro.socio);
      expect(notificacoes.convites, isEmpty);
    });

    testWidgets('solicitacaoExclusaoDono remove o dono da loja após aceite explícito', (tester) async {
      final convExclusao = criarConvite(
        id: 'conv_excl_dono',
        papel: PapelMembro.dono,
        tipo: TipoNotificacao.solicitacaoExclusaoDono,
      );
      late AuthProvider auth;
      late PdvProvider pdv;
      late NotificacoesProvider notificacoes;

      await tester.runAsync(() async {
        final loja = criarLoja(
          membros: [
            MembroLoja(cpf: cpfDono, nome: 'Dono 1', papel: PapelMembro.dono, desde: DateTime(2026, 1, 1)),
            MembroLoja(cpf: cpfConvidado, nome: 'Dono 2', papel: PapelMembro.dono, desde: DateTime(2026, 1, 2)),
          ],
        );
        await LojasService.salvar(cpfDono, [loja]);
        await LojasService.adicionarReferencia(
          cpfConvidado,
          const ReferenciaLoja(lojaId: 'loja_1', cpfDonoOriginal: cpfDono),
        );
        await ConvitesService.salvar(cpfConvidado, [convExclusao]);
        auth = await criarAuthLogado(cpfConvidado, 'Dono 2');
        pdv = PdvProvider();
        await pdv.entrarComCpf(cpfConvidado);
        notificacoes = NotificacoesProvider();
        await notificacoes.carregarParaCpf(cpfConvidado);
      });

      final ctx = await montarContextoAcoes(tester, auth: auth, pdv: pdv, notificacoes: notificacoes);
      await tester.runAsync(() => GerenciadorAcoesNotificacao.aceitarConvite(ctx, convExclusao));
      await tester.pump();

      expect(pdv.lojas.any((l) => l.id == 'loja_1'), isFalse);
      expect(notificacoes.convites, isEmpty);
      final refs = await tester.runAsync(() => LojasService.carregarReferencias(cpfConvidado));
      expect(refs!.any((r) => r.lojaId == 'loja_1'), isFalse);
    });

    testWidgets('solicitacaoDadoUsuario autoriza o dado solicitado para o CPF solicitante', (tester) async {
      final convDado = criarConvite(
        id: 'conv_dado',
        tipo: TipoNotificacao.solicitacaoDadoUsuario,
        dadoSolicitado: 'telefone',
      );
      late AuthProvider auth;
      late PdvProvider pdv;
      late NotificacoesProvider notificacoes;

      await tester.runAsync(() async {
        await ConvitesService.salvar(cpfConvidado, [convDado]);
        auth = await criarAuthLogado(cpfConvidado, 'Convidado');
        pdv = PdvProvider();
        notificacoes = NotificacoesProvider();
        await notificacoes.carregarParaCpf(cpfConvidado);
      });

      final ctx = await montarContextoAcoes(tester, auth: auth, pdv: pdv, notificacoes: notificacoes);
      await tester.runAsync(() => GerenciadorAcoesNotificacao.aceitarConvite(ctx, convDado));
      await tester.pump();

      expect(auth.contaAtual?.dadosAutorizadosPorCpf, contains('$cpfDono:telefone'));
      expect(notificacoes.convites, isEmpty);
    });

    testWidgets('solicitacaoExclusaoConversa exclui a conversa local e limpa o convite', (tester) async {
      final convExclChat = criarConvite(
        id: 'conv_excl_chat',
        lojaId: 'conv_chat_1',
        nomeLoja: 'Chat Secreto',
        tipo: TipoNotificacao.solicitacaoExclusaoConversa,
      );
      late AuthProvider auth;
      late PdvProvider pdv;
      late NotificacoesProvider notificacoes;

      await tester.runAsync(() async {
        await ChatService.salvarConversa(
          ConversaChat(
            id: 'conv_chat_1',
            titulo: 'Chat Secreto',
            identificador: cpfDono,
            dataHoraUltimaMensagem: DateTime(2026, 11, 1, 12, 0),
            participantesIds: const [cpfDono, cpfConvidado],
          ),
        );
        await ConvitesService.salvar(cpfConvidado, [convExclChat]);
        auth = await criarAuthLogado(cpfConvidado, 'Convidado');
        pdv = PdvProvider();
        notificacoes = NotificacoesProvider();
        await notificacoes.carregarParaCpf(cpfConvidado);
      });

      final ctx = await montarContextoAcoes(tester, auth: auth, pdv: pdv, notificacoes: notificacoes);
      await tester.runAsync(() => GerenciadorAcoesNotificacao.aceitarConvite(ctx, convExclChat));
      await tester.pump();

      final conversas = await tester.runAsync(() => ChatService.obterTodasConversas());
      expect(conversas!.any((c) => c.id == 'conv_chat_1'), isFalse);
      expect(notificacoes.convites, isEmpty);
    });
  });
}
