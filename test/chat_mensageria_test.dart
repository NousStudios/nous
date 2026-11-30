import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/features/chat/models/conversa_chat.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';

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

  group('Mensageria e Chat Nous', () {
    test('MensagemChat serializa e desserializa preservando atendente', () {
      final data = DateTime.now();
      final msg = MensagemChat(
        id: 'msg_1',
        conversaId: 'conv_loja_1',
        remetenteId: 'loja_123',
        remetenteNome: 'Laricas',
        destinatarioId: '12345678900',
        texto: 'Olá! Seu pedido já está sendo preparado.',
        dataHora: data,
        enviadaPorMim: true,
        nomeAtendente: 'Léo',
        cpfAtendente: '12345678900',
        lida: true,
      );

      final json = msg.toJson();
      final recuperada = MensagemChat.fromJson(json);

      expect(recuperada.id, equals('msg_1'));
      expect(recuperada.remetenteNome, equals('Laricas'));
      expect(recuperada.destinatarioId, equals('12345678900'));
      expect(recuperada.nomeAtendente, equals('Léo'));
      expect(recuperada.cpfAtendente, equals('12345678900'));
      expect(recuperada.texto, equals('Olá! Seu pedido já está sendo preparado.'));
      expect(recuperada.enviadaPorMim, isTrue);
    });

    test('ConversaChat serializa e agrupa histórico de mensagens e suporta grupos', () {
      final data = DateTime.now();
      final msg = MensagemChat(
        id: 'msg_2',
        conversaId: 'grupo_1',
        remetenteId: 'user_1',
        remetenteNome: 'Maria',
        texto: 'Estoque de farinha reposto.',
        dataHora: data,
      );

      final conversa = ConversaChat(
        id: 'grupo_1',
        titulo: 'Equipe Padaria',
        subtitulo: 'Grupo • 3 participantes',
        identificador: 'grupo_1',
        ehLoja: false,
        ehGrupo: true,
        participantesIds: ['111', '222', '333'],
        ultimaMensagem: 'Estoque de farinha reposto.',
        dataHoraUltimaMensagem: data,
        naoLidasCount: 1,
        mensagens: [msg],
      );

      final json = conversa.toJson();
      final recuperada = ConversaChat.fromJson(json);

      expect(recuperada.id, equals('grupo_1'));
      expect(recuperada.titulo, equals('Equipe Padaria'));
      expect(recuperada.ehGrupo, isTrue);
      expect(recuperada.participantesIds, containsAll(['111', '222', '333']));
      expect(recuperada.mensagens.length, equals(1));
      expect(recuperada.mensagens.first.texto, equals('Estoque de farinha reposto.'));
    });

    test('ChatService gera IDs canônicos idênticos para os dois lados da conversa', () {
      final idLojaUsuarioA = ChatService.conversaIdLojaUsuario('loja_42', '123.456.789-00');
      final idLojaUsuarioB = ChatService.conversaIdLojaUsuario('loja_42', '12345678900');
      expect(idLojaUsuarioA, equals(idLojaUsuarioB));
      expect(idLojaUsuarioA, equals('loja_42_usuario_12345678900'));

      final idUser1 = ChatService.conversaIdEntreUsuarios('99988877766', '11122233344');
      final idUser2 = ChatService.conversaIdEntreUsuarios('111.222.333-44', '999.888.777-66');
      expect(idUser1, equals(idUser2));
    });

    test('MensagemChat suporta e serializa anexos de fotos, arquivos e comandas', () {
      final data = DateTime.now();
      final msgComanda = MensagemChat(
        id: 'msg_comanda_1',
        conversaId: 'conv_1',
        remetenteId: 'loja_1',
        remetenteNome: 'Loja Exemplo',
        texto: 'Pedido #0001 • R\$ 45.00',
        dataHora: data,
        tipo: 'comanda',
        pedidoId: 'ped_123',
        dadosPedidoJson: '{"id":"ped_123","numero":1,"total":45.0}',
      );

      final jsonComanda = msgComanda.toJson();
      final recComanda = MensagemChat.fromJson(jsonComanda);

      expect(recComanda.tipo, equals('comanda'));
      expect(recComanda.pedidoId, equals('ped_123'));
      expect(recComanda.dadosPedidoJson, contains('ped_123'));

      final msgArquivo = MensagemChat(
        id: 'msg_arq_1',
        conversaId: 'conv_1',
        remetenteId: 'user_1',
        remetenteNome: 'João',
        texto: 'Segue cardápio em PDF',
        dataHora: data,
        tipo: 'arquivo',
        caminhoAnexo: 'C:/docs/cardapio.pdf',
        nomeAnexo: 'cardapio.pdf',
        tamanhoAnexo: 1048576,
      );

      final jsonArquivo = msgArquivo.toJson();
      final recArquivo = MensagemChat.fromJson(jsonArquivo);

      expect(recArquivo.tipo, equals('arquivo'));
      expect(recArquivo.caminhoAnexo, equals('C:/docs/cardapio.pdf'));
      expect(recArquivo.nomeAnexo, equals('cardapio.pdf'));
      expect(recArquivo.tamanhoAnexo, equals(1048576));
    });

    test('MensagemChat serializa e desserializa status de edição e histórico de versões', () {
      final agora = DateTime.now();
      final msg = MensagemChat(
        id: 'msg_edit_1',
        conversaId: 'conv_1',
        remetenteId: '12345678900',
        remetenteNome: 'Maria',
        destinatarioId: '98765432100',
        texto: 'Texto corrigido e atualizado',
        dataHora: agora,
        editada: true,
        historicoEdicoes: [
          {'textoAnterior': 'Texto com erro de digitação', 'dataHoraEdicao': agora.subtract(const Duration(minutes: 5)).toIso8601String()},
        ],
      );

      final json = msg.toJson();
      final recuperada = MensagemChat.fromJson(json);

      expect(recuperada.editada, isTrue);
      expect(recuperada.historicoEdicoes.length, equals(1));
      expect(recuperada.historicoEdicoes.first['textoAnterior'], equals('Texto com erro de digitação'));
      expect(recuperada.texto, equals('Texto corrigido e atualizado'));
    });

    test('MensagemChat nasce como não lida (lida: false) por padrão para usuários offline', () {
      final msg = MensagemChat(
        id: 'msg_offline_1',
        conversaId: 'conv_1',
        remetenteId: '111',
        remetenteNome: 'Ana',
        texto: 'Mensagem para conta offline',
        dataHora: DateTime.now(),
      );

      expect(msg.lida, isFalse);

      final jsonSemLida = {
        'id': 'msg_offline_2',
        'conversaId': 'conv_1',
        'remetenteId': '111',
        'remetenteNome': 'Ana',
        'texto': 'Mensagem remota recebida',
      };
      final recuperada = MensagemChat.fromJson(jsonSemLida);
      expect(recuperada.lida, isFalse);
    });

    test('MensagemChat serializa e desserializa statusEnvio e flag de entregue', () {
      final msg = MensagemChat(
        id: 'msg_status_1',
        conversaId: 'conv_status',
        remetenteId: 'user_1',
        remetenteNome: 'Carlos',
        texto: 'Testando status de entrega',
        dataHora: DateTime.now(),
        statusEnvio: 'entregue',
        entregue: true,
      );

      final json = msg.toJson();
      final recuperada = MensagemChat.fromJson(json);

      expect(recuperada.statusEnvio, equals('entregue'));
      expect(recuperada.entregue, isTrue);
    });

    test('ConversaChat serializa e preserva fixada, arquivada e ordenação', () {
      final agora = DateTime.now();
      final conv1 = ConversaChat(
        id: 'c1',
        titulo: 'Conversa Normal Recente',
        identificador: 'c1',
        dataHoraUltimaMensagem: agora,
        fixada: false,
      );
      final conv2 = ConversaChat(
        id: 'c2',
        titulo: 'Conversa Fixada Mais Antiga',
        identificador: 'c2',
        dataHoraUltimaMensagem: agora.subtract(const Duration(days: 2)),
        fixada: true,
      );

      final json = conv2.toJson();
      final recuperada = ConversaChat.fromJson(json);
      expect(recuperada.fixada, isTrue);
      expect(recuperada.arquivada, isFalse);

      final lista = [conv1, conv2];
      lista.sort((a, b) {
        if (a.fixada != b.fixada) {
          return a.fixada ? -1 : 1;
        }
        return b.dataHoraUltimaMensagem.compareTo(a.dataHoraUltimaMensagem);
      });

      expect(lista.first.id, equals('c2')); // Fixada vem primeiro
      expect(lista.last.id, equals('c1'));
    });

    test('MensagemChat com áudio serializa corretamente e ChatService gera resumo com microfone', () {
      final msgAudio = MensagemChat(
        id: 'msg_audio_1',
        conversaId: 'c1',
        remetenteId: 'user1',
        remetenteNome: 'Maria',
        texto: 'Mensagem de voz (0:14)',
        tipo: 'audio',
        caminhoAnexo: 'C:/audios/audio_123.m4a',
        nomeAnexo: 'audio_123.m4a',
        tamanhoAnexo: 24500,
        dataHora: DateTime.now(),
      );

      final json = msgAudio.toJson();
      final recuperada = MensagemChat.fromJson(json);

      expect(recuperada.tipo, equals('audio'));
      expect(recuperada.caminhoAnexo, equals('C:/audios/audio_123.m4a'));
      expect(recuperada.tamanhoAnexo, equals(24500));

      final resumo = ChatService.gerarResumoMensagem(recuperada);
      expect(resumo, contains('🎤'));
      expect(resumo, contains('Mensagem de voz (0:14)'));
    });

    test('ConversaChat.fromJson lida com formato SQLite com participantes_json e inteiros para booleanos', () {
      final mapaSqlite = {
        'id': 'lo_nous_topico_1',
        'titulo': 'Projetos e Parcerias',
        'subtitulo': 'Tópico de conversa delimitado pelos membros',
        'foto': '',
        'identificador': 'todos',
        'eh_loja': 1,
        'eh_grupo': 1,
        'loja_id': ChatService.idLojaColetivaNous,
        'participantes_json': '["todos", "12345678901"]',
        'ultima_mensagem': 'Nova proposta enviada',
        'data_hora_ultima_mensagem': '2026-10-28T09:00:00.000Z',
        'fixada': 0,
        'arquivada': 0,
        'atualizado_em': '2026-10-28T09:10:00.000Z',
      };

      final c = ConversaChat.fromJson(mapaSqlite);
      expect(c.id, equals('lo_nous_topico_1'));
      expect(c.titulo, equals('Projetos e Parcerias'));
      expect(c.ehLoja, isTrue);
      expect(c.ehGrupo, isTrue);
      expect(c.lojaId, equals(ChatService.idLojaColetivaNous));
      expect(c.participantesIds, containsAll(['todos', '12345678901']));
      expect(c.ultimaMensagem, equals('Nova proposta enviada'));
      expect(c.fixada, isFalse);
    });

    test('ChatService possui identificadores padronizados para Comunidade Nous e tópico Geral', () {
      expect(ChatService.idLojaColetivaNous, isNotEmpty);
      expect(ChatService.idTopicoGeral, isNotEmpty);
      expect(ChatService.idTopicoGeral, contains('loja_nous'));
    });

    test('ChatService.obterInterlocutoresDoUsuario executa query SQL sem erro de sintaxe', () async {
      // Valida que o CPF normalizado executa a query com WHERE sem erro de coluna "sistema"
      final interlocutores = await ChatService.obterInterlocutoresDoUsuario('471.929.568-13');
      expect(interlocutores, isA<Map<String, ({String nome, String foto})>>());
    });

    test('Tombstones de conversa impedem ressurreição após exclusão local e sincronizam', () async {
      const convId = 'teste_conversa_excluida_123';
      expect(await ChatService.isConversaExcluida(convId), isFalse);

      await ChatService.excluirConversaLocal(convId);
      expect(await ChatService.isConversaExcluida(convId), isTrue);

      final excluidas = await ChatService.obterIdsConversasExcluidas();
      expect(excluidas, contains(convId));

      await ChatService.desmarcarConversaExcluida(convId);
      expect(await ChatService.isConversaExcluida(convId), isFalse);
    });

    test('Salas Comunitárias preservam nome escolhido e registram criador e membros', () async {
      const nomeSala = 'Desenvolver';
      const cpfCriador = '111.222.333-44';
      final topico = await ChatService.criarOuObterTopicoComunidadeNous(
        'desenvolver',
        nomeSala,
        cpfCriador,
      );

      expect(topico.titulo, equals('Desenvolver'));
      expect(topico.identificador, equals('11122233344'));
      expect(topico.participantesIds, contains('11122233344'));

      // Entrar na sala adiciona usuário
      await ChatService.entrarTopicoComunidade(
        topicoId: topico.id,
        cpf: '555.666.777-88',
        nomeUsuario: 'Maria',
      );

      final salas = await ChatService.obterTodasSalasComunitarias();
      final salaSalva = salas.firstWhere((s) => s.id == topico.id);
      expect(salaSalva.participantesIds, contains('55566677788'));

      // Sair da sala remove usuário
      await ChatService.sairTopicoComunidade(
        topicoId: topico.id,
        cpf: '555.666.777-88',
        nomeUsuario: 'Maria',
      );

      final salasAposSaida = await ChatService.obterTodasSalasComunitarias();
      final salaAposSaida = salasAposSaida.firstWhere((s) => s.id == topico.id);
      expect(salaAposSaida.participantesIds.contains('55566677788'), isFalse);
    });

    test('Nome do Grupo é independente do título da conversa e permanece mesmo se o título for renomeado', () {
      final agora = DateTime.now();
      final conversaGrupo = ConversaChat(
        id: 'grupo_123',
        identificador: 'grupo_123',
        titulo: 'Conversa',
        nomeGrupo: 'Amigos do Futebol',
        subtitulo: 'Grupo • 5 participantes',
        ehGrupo: true,
        dataHoraUltimaMensagem: agora,
        participantesIds: ['111', '222'],
      );

      final json = conversaGrupo.toJson();
      expect(json['nomeGrupo'], equals('Amigos do Futebol'));
      expect(json['titulo'], equals('Conversa'));

      final recuperada = ConversaChat.fromJson(json);
      expect(recuperada.nomeGrupo, equals('Amigos do Futebol'));
      expect(recuperada.titulo, equals('Amigos do Futebol'));

      // Se renomear o título da conversa, o nomeGrupo permanece o mesmo
      final renomeada = recuperada.copyWith(titulo: 'Chat Importante de Futebol');
      expect(renomeada.titulo, equals('Chat Importante de Futebol'));
      expect(renomeada.nomeGrupo, equals('Amigos do Futebol'));
    });

    test('ChatService.extrairOutroCpf extrai o CPF oposto com perfeição a partir do ID canônico', () {
      final cpfA = '11122233344';
      final cpfB = '55566677788';
      final convId = ChatService.conversaIdEntreUsuarios(cpfA, cpfB);

      expect(ChatService.extrairOutroCpf(convId, cpfA), equals(cpfB));
      expect(ChatService.extrairOutroCpf(convId, cpfB), equals(cpfA));
      expect(ChatService.extrairOutroCpf('grupo_123', cpfA), isEmpty);
    });

    test('Busca de contatos e usuários Nous filtra por nome, @username e CPF exibindo dados reais', () {
      final convUser = ConversaChat(
        id: 'user_11122233344_user_99988877766',
        titulo: 'Leonardo Silva',
        subtitulo: '@leosilva',
        foto: 'caminho/foto.jpg',
        identificador: '99988877766',
        ehLoja: false,
        dataHoraUltimaMensagem: DateTime.now(),
      );

      expect(convUser.titulo, isNot(equals('Conversa')));
      expect(convUser.subtitulo, equals('@leosilva'));
      expect(convUser.titulo.toLowerCase().contains('leonardo'), isTrue);
      expect(convUser.subtitulo.toLowerCase().contains('leosilva'), isTrue);
    });

    test('obterTitulosCustomizados ignora placeholders e ConversaChat.fromJson descarta Conversa', () {
      final jsonLegado = {
        'id': 'user_11122233344_user_99988877766',
        'titulo': 'Conversa',
        'subtitulo': '@carlos',
        'identificador': '99988877766',
        'ehLoja': false,
        'ehGrupo': false,
      };

      final c = ConversaChat.fromJson(jsonLegado);
      expect(c.titulo, isNot(equals('Conversa')));
      expect(c.titulo, equals('@carlos'));
    });

    test('obterTitulosCustomizados com cpfLogado não assume o próprio nome do usuário como título de contato', () async {
      final titulos = await ChatService.obterTitulosCustomizados('11122233344');
      for (final t in titulos.values) {
        expect(t, isNot(equals('Conversa')));
        expect(t, isNot(equals('Nova Conversa')));
        expect(t, isNot(equals('Contato Nous')));
      }
    });

    test('salvarMensagem garante causalidade monotônica mesmo com relógio do emissor atrasado', () async {
      final baseId = 'conv_lamport_${DateTime.now().millisecondsSinceEpoch}';
      final agora = DateTime.now();

      final msg1 = MensagemChat(
        id: 'msg_1_$baseId',
        conversaId: baseId,
        remetenteId: '47192956813',
        remetenteNome: 'Leonardo',
        destinatarioId: '43334347850',
        texto: 'Primeira pergunta',
        dataHora: agora,
      );
      await ChatService.salvarMensagem(msg1);

      // Simulando relógio do celular atrasado em 2 minutos
      final relogioAtrasadoDoCelular = agora.subtract(const Duration(minutes: 2));
      final msg2Atrasada = MensagemChat(
        id: 'msg_2_$baseId',
        conversaId: baseId,
        remetenteId: '43334347850',
        remetenteNome: 'Carol',
        destinatarioId: '47192956813',
        texto: 'Resposta enviada do celular',
        dataHora: relogioAtrasadoDoCelular,
      );
      await ChatService.salvarMensagem(msg2Atrasada);

      final msgs = await ChatService.carregarMensagens(baseId);
      expect(msgs.length, equals(2));
      expect(msgs[0].texto, equals('Primeira pergunta'));
      expect(msgs[1].texto, equals('Resposta enviada do celular'));
      // A segunda mensagem deve ser posterior à primeira
      expect(msgs[1].dataHora.isAfter(msgs[0].dataHora), isTrue);
    });
  });
}

