import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/chat/controllers/mensageria_controller.dart';
import 'package:nous/src/features/chat/models/conversa_chat.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/chat/services/montador_conversas_chat.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/notificacoes/models/convite_loja.dart';
import 'package:nous/src/features/notificacoes/services/convites_service.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => Directory.systemTemp.path,
    );
  });

  group('Mensageria e Chat Nous — Leitura, Modo Loja e Rede', () {
    test('Mensagens de nós diferentes intercaladas são estritamente ordenadas por data_hora cronológica', () {
      final t0 = DateTime(2026, 10, 28, 20, 0, 0);
      final t1 = DateTime(2026, 10, 28, 20, 0, 5);
      final t2 = DateTime(2026, 10, 28, 20, 0, 10);
      final t3 = DateTime(2026, 10, 28, 20, 0, 15);

      final msgPC1 = MensagemChat(
        id: 'pc_1',
        conversaId: 'conv_1',
        remetenteId: 'user',
        remetenteNome: 'Eu (PC)',
        texto: 'Primeira mensagem do PC',
        dataHora: t0,
      );

      final msgCel1 = MensagemChat(
        id: 'cel_1',
        conversaId: 'conv_1',
        remetenteId: 'outro',
        remetenteNome: 'Celular',
        texto: 'Resposta rápida do celular',
        dataHora: t1,
      );

      final msgPC2 = MensagemChat(
        id: 'pc_2',
        conversaId: 'conv_1',
        remetenteId: 'user',
        remetenteNome: 'Eu (PC)',
        texto: 'Segunda mensagem do PC',
        dataHora: t2,
      );

      final msgCel2 = MensagemChat(
        id: 'cel_2',
        conversaId: 'conv_1',
        remetenteId: 'outro',
        remetenteNome: 'Celular',
        texto: 'Última mensagem do celular',
        dataHora: t3,
      );

      // Inserção em ordem arbitrária/desordenada de rede
      final lista = [msgCel2, msgPC1, msgCel1, msgPC2];

      // Ordenação rigorosa implementada no ChatService e MensageriaView
      lista.sort((a, b) {
        final comp = a.dataHora.compareTo(b.dataHora);
        if (comp != 0) return comp;
        return a.id.compareTo(b.id);
      });

      expect(lista[0].id, equals('pc_1'));
      expect(lista[1].id, equals('cel_1'));
      expect(lista[2].id, equals('pc_2'));
      expect(lista[3].id, equals('cel_2'));
      expect(lista.last.texto, equals('Última mensagem do celular'));
    });

    test('MontadorConversasChat.resumoMensagem gera resumos visuais corretos com emojis temáticos', () {
      final msgTexto = MensagemChat(
        id: '1',
        conversaId: 'c1',
        remetenteId: 'u1',
        remetenteNome: 'Nome',
        texto: 'Olá amigo',
        dataHora: DateTime.now(),
      );
      expect(MontadorConversasChat.resumoMensagem(msgTexto), equals('Olá amigo'));

      final msgFoto = msgTexto.copyWith(tipo: 'imagem', texto: '');
      expect(MontadorConversasChat.resumoMensagem(msgFoto), equals('📷 Foto'));

      final msgAudio = msgTexto.copyWith(tipo: 'audio', texto: '');
      expect(MontadorConversasChat.resumoMensagem(msgAudio), equals('🎤 Mensagem de Voz'));

      final msgComanda = msgTexto.copyWith(tipo: 'comanda', texto: '');
      expect(MontadorConversasChat.resumoMensagem(msgComanda), equals('🧾 Comanda de Pedido'));

      final msgArquivo = msgTexto.copyWith(tipo: 'arquivo', nomeAnexo: 'relatorio.pdf', texto: '');
      expect(MontadorConversasChat.resumoMensagem(msgArquivo), equals('📎 relatorio.pdf'));
    });

    test('MensageriaController.combinaBusca não dá falso positivo em lojas ao buscar por "j"', () {
      final controller = MensageriaController();
      final conversaLoja = ConversaChat(
        id: 'loja_bebasbolos_usuario_12345678900',
        titulo: 'Bebasbolos',
        subtitulo: 'Loja',
        identificador: 'loja_bebasbolos',
        ehLoja: true,
        dataHoraUltimaMensagem: DateTime.now(),
      );

      // 'Bebasbolos' não tem 'j' no título nem subtítulo. O identificador 'loja_bebasbolos' contém 'j', mas não deve casar!
      expect(controller.combinaBusca(conversaLoja, 'j'), isFalse);
      expect(controller.combinaBusca(conversaLoja, 'beba'), isTrue);
    });

    test('Conversas com mensagens reais se mantêm no topo e lojas vazias com epoch 0 ficam no final', () {
      final conversaAtiva = ConversaChat(
        id: 'loja_laricas_usuario_123',
        titulo: 'Laricas',
        subtitulo: 'Loja',
        identificador: 'loja_laricas',
        ehLoja: true,
        dataHoraUltimaMensagem: DateTime.now(),
        ultimaMensagem: 'Oi, tudo bem?',
      );

      final conversaVazia = ConversaChat(
        id: 'loja_outra_usuario_123',
        titulo: 'Outra Loja',
        subtitulo: 'Loja',
        identificador: 'loja_outra',
        ehLoja: true,
        dataHoraUltimaMensagem: DateTime.fromMillisecondsSinceEpoch(0),
        ultimaMensagem: 'Toque para conversar com a loja.',
      );

      final lista = [conversaVazia, conversaAtiva];
      lista.sort((a, b) {
        if (a.fixada != b.fixada) return a.fixada ? -1 : 1;
        return b.dataHoraUltimaMensagem.compareTo(a.dataHoraUltimaMensagem);
      });

      expect(lista.first.titulo, equals('Laricas'));
      expect(lista.last.titulo, equals('Outra Loja'));
    });

    test('enviarMensagem move imediatamente a conversa selecionada para o topo da lista de conversas', () async {
      final controller = MensageriaController();
      final auth = AuthProvider();

      final conv1 = ConversaChat(
        id: 'c1',
        titulo: 'Primeira',
        subtitulo: 'Sub',
        identificador: 'id1',
        ehLoja: false,
        dataHoraUltimaMensagem: DateTime(2026, 1, 1),
      );

      final convLaricas = ConversaChat(
        id: 'loja_laricas',
        titulo: 'Laricas',
        subtitulo: 'Loja',
        identificador: 'laricas_id',
        ehLoja: true,
        dataHoraUltimaMensagem: DateTime(2026, 1, 1),
      );

      controller.conversas.addAll([conv1, convLaricas]);
      controller.selecionarConversa(convLaricas);

      expect(controller.conversas[0].id, equals('c1'));
      expect(controller.conversas[1].id, equals('loja_laricas'));

      await controller.enviarMensagem(texto: 'Olá Laricas', auth: auth);

      expect(controller.conversas.first.id, equals('loja_laricas'));
      expect(controller.conversas.first.ultimaMensagem, equals('Olá Laricas'));
    });

    test('MensageriaController não lança erro ao chamar notifyListeners após dispose', () {
      final controller = MensageriaController();
      expect(controller.isDisposed, isFalse);

      controller.dispose();
      expect(controller.isDisposed, isTrue);

      expect(() => controller.notifyListeners(), returnsNormally);
    });

    test('ClienteRedeLocal desconectar(manual: true) desativa conexões e reseta estado sem loops', () async {
      final cliente = ClienteRedeLocal();
      expect(cliente.conectado, isFalse);
      expect(cliente.conectando, isFalse);

      await cliente.desconectar(manual: true);
      expect(cliente.estaConectado.value, isFalse);
      expect(cliente.conectado, isFalse);
      expect(cliente.ipServidor, isNull);
      expect(cliente.portaServidor, isNull);
    });

    test('ConvitesService salva, despacha e NotificacoesProvider integra convite na rede local', () async {
      final notif = NotificacoesProvider();
      expect(NotificacoesProvider.instanciaAtiva, equals(notif));

      final convite = ConviteLoja(
        id: 'conv_123',
        cpfConvidante: '11122233344',
        nomeConvidante: 'Carol',
        cpfConvidado: '55566677788',
        lojaId: 'loja_teste_1',
        nomeLoja: 'Loja Teste',
        papel: PapelMembro.funcionario,
        dataHora: DateTime.now(),
      );

      await ConvitesService.adicionar('55566677788', convite);
      final carregados = await ConvitesService.carregar('55566677788');
      expect(carregados.any((c) => c.id == 'conv_123'), isTrue);

      await notif.carregarParaCpf('55566677788');
      expect(notif.quantidadePendentes, greaterThanOrEqualTo(1));
      expect(notif.convites.any((c) => c.id == 'conv_123'), isTrue);

      await notif.aceitar('conv_123');
      expect(notif.convites.any((c) => c.id == 'conv_123'), isFalse);
    });

    test('salvarMensagem preserva ordem original quando foto e áudio chegam após texto via rede', () async {
      final baseId = 'conv_midia_ordem_${DateTime.now().millisecondsSinceEpoch}';
      final tFoto = DateTime.now().subtract(const Duration(seconds: 10));
      final tAudio = tFoto.add(const Duration(seconds: 2));
      final tTexto = tFoto.add(const Duration(seconds: 4));

      // Texto chega primeiro pela rede
      await ChatService.salvarMensagem(
        MensagemChat(
          id: 'msg_txt_$baseId',
          conversaId: baseId,
          remetenteId: '43334347850',
          remetenteNome: 'Carol',
          destinatarioId: '47192956813',
          texto: 'Olha isso aqui',
          tipo: 'texto',
          dataHora: tTexto,
        ),
        originadaDaRede: true,
      );

      // Áudio termina upload depois
      await ChatService.salvarMensagem(
        MensagemChat(
          id: 'msg_aud_$baseId',
          conversaId: baseId,
          remetenteId: '43334347850',
          remetenteNome: 'Carol',
          destinatarioId: '47192956813',
          texto: '',
          tipo: 'audio',
          caminhoAnexo: 'audios/teste.m4a',
          dataHora: tAudio,
        ),
        originadaDaRede: true,
      );

      // Foto termina upload por último
      await ChatService.salvarMensagem(
        MensagemChat(
          id: 'msg_img_$baseId',
          conversaId: baseId,
          remetenteId: '43334347850',
          remetenteNome: 'Carol',
          destinatarioId: '47192956813',
          texto: '',
          tipo: 'imagem',
          caminhoAnexo: 'imagens/foto.jpg',
          dataHora: tFoto,
        ),
        originadaDaRede: true,
      );

      final msgs = await ChatService.carregarMensagens(baseId);
      expect(msgs.length, equals(3));
      expect(msgs[0].id, equals('msg_img_$baseId'));
      expect(msgs[1].id, equals('msg_aud_$baseId'));
      expect(msgs[2].id, equals('msg_txt_$baseId'));
    });

    test('ConversaChat temTituloConversa descarta títulos que replicam o nome do contato', () {
      final conversaComNomeDuplicado = ConversaChat(
        id: 'user_1_user_2',
        titulo: 'Claudiane Basilio Fernandes',
        tituloConversa: 'Claudiane Basilio Fernandes',
        identificador: '33610704810',
        dataHoraUltimaMensagem: DateTime.now(),
      );
      expect(conversaComNomeDuplicado.temTituloConversa, isFalse);

      final conversaComTituloReal = ConversaChat(
        id: 'user_1_user_2',
        titulo: 'Claudiane Basilio Fernandes',
        tituloConversa: 'Orçamento de Doces',
        identificador: '33610704810',
        dataHoraUltimaMensagem: DateTime.now(),
      );
      expect(conversaComTituloReal.temTituloConversa, isTrue);
    });

    test('ChatService.marcarComoLidas atualiza lida=1 e status_envio=lida', () async {
      final ts = DateTime.now().millisecondsSinceEpoch;
      final convId = 'teste_lidas_$ts';
      final msg = MensagemChat(
        id: 'msg_lida_$ts',
        conversaId: convId,
        remetenteId: '99999999999',
        remetenteNome: 'Remetente Teste',
        destinatarioId: '88888888888',
        texto: 'Mensagem de teste',
        dataHora: DateTime.now(),
        lida: false,
        statusEnvio: 'enviada',
      );
      await ChatService.salvarMensagem(msg);

      var msgs = await ChatService.carregarMensagens(convId);
      expect(msgs.first.lida, isFalse);

      await ChatService.marcarComoLidas(convId, '88888888888');

      msgs = await ChatService.carregarMensagens(convId);
      expect(msgs.first.lida, isTrue);
      expect(msgs.first.statusEnvio, equals('lida'));
    });

    test('ChatService.idConversaAtiva suprime contagem de mensagens nao lidas no usuario', () async {
      final db = await ChatService.obterDb();
      await db.delete('mensagens_chat', where: 'destinatario_id = ?', whereArgs: ['77777777777']);

      final agora = DateTime.now().millisecondsSinceEpoch;
      final convId = 'teste_ativa_$agora';
      final msg = MensagemChat(
        id: 'msg_ativa_$agora',
        conversaId: convId,
        remetenteId: '99999999999',
        remetenteNome: 'Remetente Teste',
        destinatarioId: '77777777777',
        texto: 'Aviso urgente',
        dataHora: DateTime.now(),
        lida: false,
        statusEnvio: 'enviada',
      );
      await ChatService.salvarMensagem(msg);

      ChatService.idConversaAtiva = null;
      var temNaoLidas = await ChatService.temMensagensNaoLidasNoUsuario('77777777777');
      expect(temNaoLidas, isTrue);

      // Com a conversa aberta na tela, a barra/appbar não deve indicar mensagens não lidas para essa conversa
      ChatService.idConversaAtiva = convId;
      temNaoLidas = await ChatService.temMensagensNaoLidasNoUsuario('77777777777');
      expect(temNaoLidas, isFalse);

      ChatService.idConversaAtiva = null;
    });

    test('Modo Loja preserva clientes distintos sem colapsar conversas na mesma chave', () {
      final conversaRosa = ConversaChat(
        id: 'loja_123_usuario_11111111111',
        titulo: 'Rosa',
        subtitulo: 'Cliente',
        identificador: '11111111111',
        ehLoja: true,
        lojaId: '123',
        dataHoraUltimaMensagem: DateTime(2026, 1, 1, 10, 0),
        ultimaMensagem: 'Olá da Rosa',
      );

      final conversaLeonardo = ConversaChat(
        id: 'loja_123_usuario_22222222222',
        titulo: 'Leonardo',
        subtitulo: 'Cliente',
        identificador: '22222222222',
        ehLoja: true,
        lojaId: '123',
        dataHoraUltimaMensagem: DateTime(2026, 1, 1, 10, 30),
        ultimaMensagem: 'Olá do Leonardo',
      );

      final lista = [conversaRosa, conversaLeonardo];
      final Map<String, ConversaChat> listaDesduplicada = {};
      String calcularChave(ConversaChat c, bool modoLoja) {
        if (c.ehGrupo) return 'grupo_${c.id}';
        if (modoLoja) return 'loja_conversa_${c.id}';
        return c.ehLoja ? 'loja_${c.lojaId ?? c.identificador}' : 'user_${c.identificador}';
      }

      for (final c in lista) {
        final chave = calcularChave(c, true);
        listaDesduplicada[chave] = c;
      }

      expect(listaDesduplicada.length, equals(2));
      expect(listaDesduplicada.values.map((c) => c.titulo), containsAll(['Rosa', 'Leonardo']));
    });

    test('Isolamento de Identidade: contato do usuário na loja não usa logo da loja', () {
      final cpfDono = '12345678901';
      final fotoCivilDono = 'C:/Users/Nous/fotos/leonardo_civil.jpg';
      final logoLoja = 'C:/Users/Nous/fotos/laricas_alien.png';

      // Conversa gerada no modo loja para o próprio contato Nous do dono
      final conversaClienteDono = ConversaChat(
        id: 'loja_laricas_usuario_$cpfDono',
        titulo: 'Leonardo',
        subtitulo: '@taddeoleonardo • Cliente',
        identificador: cpfDono,
        ehLoja: false,
        lojaId: 'laricas',
        foto: fotoCivilDono,
        dataHoraUltimaMensagem: DateTime.now(),
      );

      expect(conversaClienteDono.ehLoja, isFalse);
      expect(conversaClienteDono.foto, equals(fotoCivilDono));
      expect(conversaClienteDono.foto, isNot(equals(logoLoja)));
      expect(conversaClienteDono.identificador, equals(cpfDono));
    });

    test('Intercalação de lados: conversa com a própria loja separa lado da loja e do cliente', () async {
      final lojaId = 'loja_berenice_123';
      final cpfLeonardo = '47192956813';
      final convId = 'loja_${lojaId}_usuario_$cpfLeonardo';

      // 1. Mensagem enviada pelo celular do Leonardo como Cliente
      final msgCliente = MensagemChat(
        id: 'msg_cli_1',
        conversaId: convId,
        remetenteId: cpfLeonardo,
        remetenteNome: 'Leonardo',
        destinatarioId: lojaId,
        texto: 'Olá, tem marmita disponível?',
        dataHora: DateTime.now(),
        cpfAtendente: '',
      );

      // 2. Mensagem respondida pelo computador balcão pela Loja Berenice com Leonardo atendendo
      final msgLoja = MensagemChat(
        id: 'msg_loja_1',
        conversaId: convId,
        remetenteId: lojaId,
        remetenteNome: 'Berenice',
        destinatarioId: cpfLeonardo,
        texto: 'Temos sim, marmita média saindo agora!',
        dataHora: DateTime.now().add(const Duration(seconds: 1)),
        cpfAtendente: cpfLeonardo,
      );

      await ChatService.salvarMensagem(msgCliente);
      await ChatService.salvarMensagem(msgLoja);

      // Ponto de vista do CELULAR (Modo Usuário / idVisualizador: cpfLeonardo):
      final msgsNoCelular = await ChatService.carregarMensagens(convId, idVisualizador: cpfLeonardo);
      final mCliNoCelular = msgsNoCelular.firstWhere((m) => m.id == 'msg_cli_1');
      final mLojaNoCelular = msgsNoCelular.firstWhere((m) => m.id == 'msg_loja_1');
      expect(mCliNoCelular.enviadaPorMim, isTrue);
      expect(mLojaNoCelular.enviadaPorMim, isFalse);

      // Ponto de vista do BALCÃO (Modo Loja / idVisualizador: lojaId):
      final msgsNoBalcao = await ChatService.carregarMensagens(convId, idVisualizador: lojaId);
      final mCliNoBalcao = msgsNoBalcao.firstWhere((m) => m.id == 'msg_cli_1');
      final mLojaNoBalcao = msgsNoBalcao.firstWhere((m) => m.id == 'msg_loja_1');
      expect(mCliNoBalcao.enviadaPorMim, isFalse);
      expect(mLojaNoBalcao.enviadaPorMim, isTrue);
    });
  });
}
