import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/chat/services/chat_outbox_e_recibos_service.dart';
import 'package:nous/src/features/chat/services/chat_processador_rede_service.dart';
import 'package:nous/src/features/chat/services/chat_repositorio_sqlite.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/chat/services/sincronizador_chat_balcao.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/roteador_chat.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _limparTabelasChat(Database db) async {
  for (final tabela in const [
    'outbox_eventos_chat',
    'recibos_leitura_chat',
    'mensagens_chat',
    'conversas_chat',
  ]) {
    try {
      await db.delete(tabela);
    } catch (_) {}
  }
}

Future<void> _inserirMsg(
  Database db, {
  required String id,
  required String conversaId,
  required String remetenteId,
  String remetenteNome = 'Usuario',
  String destinatarioId = 'dest_padrao',
  required String texto,
  required String dataHora,
  String? atualizadaEm,
}) {
  return db.insert('mensagens_chat', {
    'id': id,
    'conversa_id': conversaId,
    'remetente_id': remetenteId,
    'remetente_nome': remetenteNome,
    'destinatario_id': destinatarioId,
    'texto': texto,
    'data_hora': dataHora,
    'atualizada_em': ?atualizadaEm,
  });
}

Future<void> _processarEventoRede(
  Map<String, dynamic> payload, {
  VoidCallback? aoNotificar,
}) {
  return ChatProcessadorRedeService.processarMensagemRecebidaRede(
    payload,
    emitirAlertaSonoro: false,
    idConversaAtiva: null,
    obterCpfLogadoLocal: () async => '11122233344',
    deveNotificarConversa: (_) async => false,
    aoNotificar: aoNotificar ?? () {},
    salvarMensagemCallback: (
      msg, {
      bool originadaDaRede = false,
      required Future<String> Function() obterCpfLogadoLocal,
      required VoidCallback aoNotificar,
    }) {
      return ChatService.salvarMensagem(msg, originadaDaRede: originadaDaRede, notificar: false);
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('nous_chat_outbox_test_');

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
    BancoDadosService.resetDbInstanciaParaTestes();
    await ChatRepositorioSqlite.obterDb();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final db = await ChatRepositorioSqlite.obterDb();
    await _limparTabelasChat(db);
  });

  tearDownAll(() async {
    await ServidorRedeLocal().parar();
    try {
      final db = await BancoDadosService.db;
      await db.close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('ChatOutboxERecibosService', () {
    test('enfileirarEvento offline persiste e drenarEventosPendentes drena ao conectar', () async {
      await ServidorRedeLocal().parar();
      await ChatOutboxERecibosService.enfileirarEvento({
        'tipo': 'mensagem_editada',
        'id': 'msg_outbox_1',
        'novoTexto': 'Texto atualizado',
      });

      final db = await BancoDadosService.db;
      final antes = await db.query('outbox_eventos_chat');
      expect(antes.length, 1);
      expect(antes.first['tipo'], 'mensagem_editada');

      expect(await ChatOutboxERecibosService.drenarEventosPendentes(), 0);
      expect((await db.query('outbox_eventos_chat')).length, 1);

      expect(
        await ServidorRedeLocal().iniciar(loja: null, pdv: PdvProvider(), portaInicial: 49210),
        isTrue,
      );
      try {
        expect(await ChatOutboxERecibosService.drenarEventosPendentes(), 1);
        expect(await db.query('outbox_eventos_chat'), isEmpty);
      } finally {
        await ServidorRedeLocal().parar();
      }
    });

    test('drenarEventosPendentes descarta poison pill corrompido e drena validos', () async {
      final db = await BancoDadosService.db;
      await ChatOutboxERecibosService.enfileirarEvento({'tipo': 'mensagem_reacao', 'id': 'msg_ok'});
      await db.insert('outbox_eventos_chat', {
        'id': 'evt_invalido',
        'tipo': 'mensagem_reacao',
        'payload_json': '{json_corrompido',
        'criado_em': DateTime.now().toIso8601String(),
      });

      expect(
        await ServidorRedeLocal().iniciar(loja: null, pdv: PdvProvider(), portaInicial: 49215),
        isTrue,
      );
      try {
        expect(await ChatOutboxERecibosService.drenarEventosPendentes(), 1);
        final restantes = await db.query('outbox_eventos_chat');
        expect(restantes, isEmpty);
      } finally {
        await ServidorRedeLocal().parar();
      }
    });

    test('recibos_leitura_chat registra entrega e leitura por participante', () async {
      final db = await ChatRepositorioSqlite.obterDb();
      final agora = DateTime.now().toIso8601String();
      await _inserirMsg(
        db,
        id: 'm_recebida',
        conversaId: 'conv_recibos',
        remetenteId: '22233344455',
        destinatarioId: '11122233344',
        texto: 'Oi',
        dataHora: agora,
      );
      await _inserirMsg(
        db,
        id: 'm_propria',
        conversaId: 'conv_recibos',
        remetenteId: '11122233344',
        destinatarioId: '22233344455',
        texto: 'Tudo bem',
        dataHora: agora,
      );

      await ChatOutboxERecibosService.registrarEntrega('m_recebida', '11122233344');
      var recibos = await db.query(
        'recibos_leitura_chat',
        where: 'mensagem_id = ? AND leitor_id = ?',
        whereArgs: ['m_recebida', '11122233344'],
      );
      expect(recibos.length, 1);
      final entregueOriginal = recibos.first['entregue_em'] as String?;
      expect(entregueOriginal, isNotNull);
      expect(recibos.first['lida_em'], isNull);

      await ChatOutboxERecibosService.registrarLeituraConversa('conv_recibos', '11122233344');
      recibos = await db.query('recibos_leitura_chat', where: 'leitor_id = ?', whereArgs: ['11122233344']);
      expect(recibos.length, 1);
      expect(recibos.first['mensagem_id'], 'm_recebida');
      expect(recibos.first['entregue_em'], entregueOriginal);
      expect(recibos.first['lida_em'], isNotNull);
    });

    test('curarTimestampsAnomalosDoPassado corrige datas no futuro e preserva normais', () async {
      final db = await ChatRepositorioSqlite.obterDb();
      final agora = DateTime.now();
      final dtUtc3 = agora.add(const Duration(hours: 3, minutes: 15));
      final dtExtrema = agora.add(const Duration(hours: 12));
      final dtNormal = agora.subtract(const Duration(minutes: 10));

      await _inserirMsg(db, id: 'm_utc3', conversaId: 'conv_t', remetenteId: '111', texto: 'U', dataHora: dtUtc3.toIso8601String());
      await _inserirMsg(db, id: 'm_extrema', conversaId: 'conv_t', remetenteId: '111', texto: 'E', dataHora: dtExtrema.toIso8601String());
      await _inserirMsg(db, id: 'm_normal', conversaId: 'conv_t', remetenteId: '111', texto: 'N', dataHora: dtNormal.toIso8601String());

      await ChatOutboxERecibosService.curarTimestampsAnomalosDoPassado();

      final rows = await db.query('mensagens_chat', orderBy: 'id ASC');
      final mapa = {for (final r in rows) r['id'] as String: r['data_hora'] as String};
      expect(
        DateTime.parse(mapa['m_utc3']!).difference(dtUtc3.subtract(const Duration(hours: 3))).inSeconds.abs(),
        lessThanOrEqualTo(2),
      );
      expect(DateTime.parse(mapa['m_extrema']!).isBefore(agora.add(const Duration(minutes: 1))), isTrue);
      expect(mapa['m_normal'], dtNormal.toIso8601String());
    });
  });

  group('ChatProcessadorRedeService', () {
    test('grupo_criado e grupo_atualizado criam e atualizam grupo em conversas_chat', () async {
      var notificacoes = 0;
      await _processarEventoRede({
        'tipo': 'grupo_criado',
        'grupo': {
          'id': 'grupo_cozinha',
          'titulo': 'Cozinha',
          'participantes': ['11122233344', '55566677788'],
          'lojaId': 'loja_1',
        },
      }, aoNotificar: () => notificacoes++);

      final db = await ChatRepositorioSqlite.obterDb();
      var grupos = await db.query('conversas_chat', where: 'id = ?', whereArgs: ['grupo_cozinha']);
      expect(grupos.length, 1);
      expect(grupos.first['eh_grupo'], 1);
      expect(grupos.first['titulo'], 'Cozinha');
      expect(grupos.first['nome_grupo'], 'Cozinha');
      expect(grupos.first['loja_id'], 'loja_1');
      expect(notificacoes, 1);

      await _processarEventoRede({
        'tipo': 'grupo_atualizado',
        'grupoId': 'grupo_cozinha',
        'nome': 'Cozinha Central',
        'foto': 'imagens/grupo_cozinha.png',
      }, aoNotificar: () => notificacoes++);

      grupos = await db.query('conversas_chat', where: 'id = ?', whereArgs: ['grupo_cozinha']);
      expect(grupos.first['titulo'], 'Cozinha Central');
      expect(grupos.first['nome_grupo'], 'Cozinha Central');
      expect(grupos.first['foto'], 'imagens/grupo_cozinha.png');
      expect(notificacoes, 2);
    });

    test('mensagem_editada atualiza texto, marca editada=1 e recalcula ultima mensagem', () async {
      final db = await ChatRepositorioSqlite.obterDb();
      final t1 = DateTime(2026, 11, 30, 10, 0).toIso8601String();
      await db.insert('conversas_chat', {
        'id': 'conv_edit',
        'titulo': 'Maria',
        'identificador': '55566677788',
        'ultima_mensagem': 'Original',
        'data_hora_ultima_mensagem': t1,
        'criado_em': t1,
      });
      await _inserirMsg(db, id: 'msg_edit_1', conversaId: 'conv_edit', remetenteId: '55566677788', texto: 'Original', dataHora: t1);

      var notificacoes = 0;
      await _processarEventoRede({
        'tipo': 'mensagem_editada',
        'id': 'msg_edit_1',
        'conversaId': 'conv_edit',
        'novoTexto': 'Editada com sucesso',
        'historicoEdicoes': [{'texto': 'Original', 'dataHora': t1}],
        'atualizadaEm': '2026-11-30T10:05:00.000Z',
      }, aoNotificar: () => notificacoes++);

      final msgs = await db.query('mensagens_chat', where: 'id = ?', whereArgs: ['msg_edit_1']);
      expect(msgs.first['texto'], 'Editada com sucesso');
      expect(msgs.first['editada'], 1);
      expect(msgs.first['atualizada_em'], '2026-11-30T10:05:00.000Z');
      expect(msgs.first['historico_edicoes'], contains('Original'));

      final conv = await db.query('conversas_chat', where: 'id = ?', whereArgs: ['conv_edit']);
      expect(conv.first['ultima_mensagem'], 'Editada com sucesso');
      expect(notificacoes, 1);
    });

    test('mensagem_excluida faz soft-delete (excluido = 1) e carregarMensagens omite', () async {
      final db = await ChatRepositorioSqlite.obterDb();
      final t1 = DateTime(2026, 11, 30, 10, 0).toIso8601String();
      final t2 = DateTime(2026, 11, 30, 10, 1).toIso8601String();
      await db.insert('conversas_chat', {
        'id': 'conv_del',
        'titulo': 'João',
        'identificador': '99988877766',
        'ultima_mensagem': 'Apagar',
        'data_hora_ultima_mensagem': t2,
        'criado_em': t1,
      });
      await _inserirMsg(db, id: 'msg_keep', conversaId: 'conv_del', remetenteId: '99988877766', texto: 'Permanece', dataHora: t1);
      await _inserirMsg(db, id: 'msg_del', conversaId: 'conv_del', remetenteId: '99988877766', texto: 'Apagar', dataHora: t2);

      await _processarEventoRede({
        'tipo': 'mensagem_excluida',
        'id': 'msg_del',
        'conversaId': 'conv_del',
        'atualizadaEm': '2026-11-30T10:02:00.000Z',
      });

      final raw = await db.query('mensagens_chat', where: 'id = ?', whereArgs: ['msg_del']);
      expect(raw.length, 1);
      expect(raw.first['excluido'], 1);
      expect(raw.first['atualizada_em'], '2026-11-30T10:02:00.000Z');

      final carregadas = await ChatRepositorioSqlite.carregarMensagens('conv_del');
      expect(carregadas.map((m) => m.id).toList(), ['msg_keep']);
    });
  });

  group('SincronizadorChatBalcao e RoteadorChat', () {
    test('salvarConversaLocal aplica LWW sem sobrescrever conversa local mais recente', () async {
      expect(
        await SincronizadorChatBalcao.salvarConversaLocal({
          'id': 'conv_lww',
          'titulo': 'Cliente LWW',
          'ultima_mensagem': 'Versao 12h',
          'data_hora_ultima_mensagem': '2026-11-30T12:00:00.000Z',
          'atualizado_em': '2026-11-30T12:00:00.000Z',
        }, notificar: false),
        isTrue,
      );
      expect(
        await SincronizadorChatBalcao.salvarConversaLocal({
          'id': 'conv_lww',
          'titulo': 'Cliente LWW',
          'ultima_mensagem': 'Versao 10h antiga',
          'data_hora_ultima_mensagem': '2026-11-30T10:00:00.000Z',
          'atualizado_em': '2026-11-30T10:00:00.000Z',
        }, notificar: false),
        isFalse,
      );

      final db = await ChatRepositorioSqlite.obterDb();
      var rows = await db.query('conversas_chat', where: 'id = ?', whereArgs: ['conv_lww']);
      expect(rows.first['ultima_mensagem'], 'Versao 12h');

      expect(
        await SincronizadorChatBalcao.salvarConversaLocal({
          'id': 'conv_lww',
          'titulo': 'Cliente LWW',
          'ultima_mensagem': 'Versao 14h nova',
          'data_hora_ultima_mensagem': '2026-11-30T14:00:00.000Z',
          'atualizado_em': '2026-11-30T14:00:00.000Z',
        }, notificar: false),
        isTrue,
      );
      rows = await db.query('conversas_chat', where: 'id = ?', whereArgs: ['conv_lww']);
      expect(rows.first['ultima_mensagem'], 'Versao 14h nova');
    });

    test('GET /api/chat/conversas e /api/chat/mensagens filtram por ?desde= via loopback 127.0.0.1', () async {
      final db = await ChatRepositorioSqlite.obterDb();
      await db.insert('conversas_chat', {
        'id': 'conv_antiga',
        'titulo': 'Antiga',
        'identificador': '111',
        'participantes_json': '["11122233344"]',
        'criado_em': '2026-11-29T10:00:00.000Z',
        'atualizado_em': '2026-11-29T10:00:00.000Z',
        'data_hora_ultima_mensagem': '2026-11-29T10:00:00.000Z',
      });
      await db.insert('conversas_chat', {
        'id': 'conv_nova',
        'titulo': 'Nova',
        'identificador': '222',
        'participantes_json': '["11122233344"]',
        'criado_em': '2026-11-30T15:00:00.000Z',
        'atualizado_em': '2026-11-30T15:00:00.000Z',
        'data_hora_ultima_mensagem': '2026-11-30T15:00:00.000Z',
      });
      await _inserirMsg(db, id: 'msg_antiga', conversaId: 'conv_antiga', remetenteId: '11122233344', texto: 'Ontem', dataHora: '2026-11-29T10:00:00.000Z', atualizadaEm: '2026-11-29T10:00:00.000Z');
      await _inserirMsg(db, id: 'msg_nova', conversaId: 'conv_nova', remetenteId: '11122233344', texto: 'Hoje', dataHora: '2026-11-30T15:00:00.000Z', atualizadaEm: '2026-11-30T15:00:00.000Z');

      final anteriorOverrides = HttpOverrides.current;
      HttpOverrides.global = null;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final servidorMock = ServidorRedeLocal();
      server.listen((req) async {
        if (!await RoteadorChat.atender(req, servidor: servidorMock)) {
          req.response.statusCode = HttpStatus.notFound;
          await req.response.close();
        }
      });

      final client = HttpClient();
      try {
        const desde = '2026-11-30T00:00:00.000Z';
        // Sem cpf/lojaId o servidor deve responder vazio (fail-closed)
        final reqSemEscopo = await client.getUrl(Uri.parse('http://127.0.0.1:${server.port}/api/chat/conversas?desde=$desde'));
        final respSemEscopo = await reqSemEscopo.close();
        expect(respSemEscopo.statusCode, HttpStatus.ok);
        expect((jsonDecode(await utf8.decodeStream(respSemEscopo)) as Map)['conversas'], isEmpty);

        final reqConv = await client.getUrl(Uri.parse('http://127.0.0.1:${server.port}/api/chat/conversas?cpf=11122233344&desde=$desde'));
        final respConv = await reqConv.close();
        expect(respConv.statusCode, HttpStatus.ok);
        final convs = (jsonDecode(await utf8.decodeStream(respConv)) as Map)['conversas'] as List;
        expect(convs.map((e) => (e as Map)['id']).toList(), ['conv_nova']);

        final reqMsg = await client.getUrl(Uri.parse('http://127.0.0.1:${server.port}/api/chat/mensagens?cpf=11122233344&desde=$desde'));
        final respMsg = await reqMsg.close();
        expect(respMsg.statusCode, HttpStatus.ok);
        final msgs = (jsonDecode(await utf8.decodeStream(respMsg)) as Map)['mensagens'] as List;
        expect(msgs.map((e) => (e as Map)['id']).toList(), ['msg_nova']);

        await SincronizadorChatBalcao.sincronizarMensagensComBalcao(
          ipServidor: '127.0.0.1',
          portaServidor: server.port,
          cpfUsuario: '11122233344',
          desde: DateTime.utc(2026, 11, 30),
        );
      } finally {
        client.close(force: true);
        await server.close(force: true);
        HttpOverrides.global = anteriorOverrides;
      }
    });
  });
}
