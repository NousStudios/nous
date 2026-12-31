import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/features/timeline/models/publicacao_social.dart';
import 'package:nous/src/features/timeline/services/outbox_midia_service.dart';
import 'package:nous/src/features/timeline/services/timeline_repositorio_sqlite.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    HttpOverrides.global = null;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = Directory.systemTemp.createTempSync('nous_pref_outbox_test_');

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );

    SharedPreferences.setMockInitialValues({});
    BancoDadosService.resetDbInstanciaParaTestes();
    final db = await BancoDadosService.db;
    await TimelineRepositorioSqlite.garantirTabelas(db);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final db = await BancoDadosService.db;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS preferencias_usuario (
        chave TEXT PRIMARY KEY,
        valor TEXT NOT NULL,
        atualizado_em TEXT NOT NULL
      );
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS outbox_midias (
        id TEXT PRIMARY KEY,
        entidade_tipo TEXT NOT NULL,
        entidade_id TEXT NOT NULL,
        caminho_local TEXT NOT NULL,
        eh_imagem INTEGER NOT NULL DEFAULT 1,
        tentativas INTEGER NOT NULL DEFAULT 0,
        criado_em TEXT NOT NULL,
        ultimo_erro TEXT NOT NULL DEFAULT ''
      );
    ''');
    await db.delete('preferencias_usuario');
    await db.delete('outbox_midias');
    await db.delete('publicacoes_sociais');
    await OutboxMidiaService.atualizarContagemPendencias();
  });

  tearDownAll(() async {
    try {
      final db = await BancoDadosService.db;
      await db.close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  group('PreferenciasSoberanasService', () {
    test('obterLista e salvarLista persistem valores unicos no SQLite e prefs',
        () async {
      await PreferenciasSoberanasService.salvarLista(
        'favoritos_test',
        ['a', 'b', 'a', 'c'],
      );

      final lista = await PreferenciasSoberanasService.obterLista(
        'favoritos_test',
      );
      expect(lista, ['a', 'b', 'c']);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('favoritos_test'), ['a', 'b', 'c']);
    });

    test('migra chave legada do SharedPreferences ao chamar obterLista',
        () async {
      SharedPreferences.setMockInitialValues({
        'legado_lista': ['item1', 'item2'],
      });

      final migrada = await PreferenciasSoberanasService.obterLista(
        'legado_lista',
      );
      expect(migrada, ['item1', 'item2']);

      final db = await BancoDadosService.db;
      final rows = await db.query(
        'preferencias_usuario',
        where: 'chave = ?',
        whereArgs: ['legado_lista'],
      );
      expect(rows, hasLength(1));
      expect(jsonDecode(rows.first['valor'] as String), ['item1', 'item2']);
    });

    test('exportarTodas e importarTodas fazem merge de arrays sem perder locais',
        () async {
      await PreferenciasSoberanasService.salvarLista(
        'lista_merge',
        ['local_1', 'comum'],
      );

      await PreferenciasSoberanasService.importarTodas([
        {
          'chave': 'lista_merge',
          'valor': jsonEncode(['comum', 'remoto_2']),
          'atualizado_em': DateTime(2026, 11, 30, 10).toIso8601String(),
        },
        {
          'chave': 'lista_nova',
          'valor': jsonEncode(['novo_1']),
          'atualizado_em': DateTime(2026, 11, 30, 10).toIso8601String(),
        },
      ]);

      final mesclada = await PreferenciasSoberanasService.obterLista(
        'lista_merge',
      );
      expect(mesclada, unorderedEquals(['local_1', 'comum', 'remoto_2']));

      final exportadas = await PreferenciasSoberanasService.exportarTodas();
      final chaves = exportadas.map((e) => e['chave']).toSet();
      expect(chaves, containsAll(['lista_merge', 'lista_nova']));
    });

    test('exportarDoCpf filtra estritamente chaves do CPF e bloqueia chaves sem dono',
        () async {
      await PreferenciasSoberanasService.salvarLista(
        'perfil_12345678900_tags',
        ['tag1'],
      );
      await PreferenciasSoberanasService.salvarTexto(
        'vitrine_carrinho_pendente_12345678900_loja1',
        '{"itens":1}',
      );
      await PreferenciasSoberanasService.salvarTexto(
        'vitrine_carrinho_pendente_loja_legada',
        '{"itens":9}',
      );
      await PreferenciasSoberanasService.salvarTexto(
        'mapa_ultima_regiao',
        'SP',
      );
      await PreferenciasSoberanasService.salvarTexto(
        'nota_pessoal_prof_99988877766_curso1_12345678900',
        'anotacao privada do professor',
      );
      await PreferenciasSoberanasService.salvarLista(
        'perfil_99988877766_tags',
        ['outra'],
      );

      final doCpf = await PreferenciasSoberanasService.exportarDoCpf(
        '123.456.789-00',
      );
      final chaves = doCpf.map((e) => e['chave'] as String).toSet();

      expect(
        chaves,
        unorderedEquals([
          'perfil_12345678900_tags',
          'vitrine_carrinho_pendente_12345678900_loja1',
        ]),
      );
    });

    test('mesclarRemotas aplica LWW por atualizado_em', () async {
      final db = await BancoDadosService.db;
      await db.insert('preferencias_usuario', {
        'chave': 'pref_lww',
        'valor': 'valor_t10',
        'atualizado_em': '2026-11-30T10:00:00.000',
      });

      // Mais antigo: nao deve sobrescrever
      await PreferenciasSoberanasService.mesclarRemotas([
        {
          'chave': 'pref_lww',
          'valor': 'valor_t09',
          'atualizado_em': '2026-11-30T09:00:00.000',
        },
        {
          'chave': 'pref_nova_remota',
          'valor': 'valor_novo',
          'atualizado_em': '2026-11-30T09:30:00.000',
        },
      ]);

      expect(
        await PreferenciasSoberanasService.obterTexto('pref_lww'),
        'valor_t10',
      );
      expect(
        await PreferenciasSoberanasService.obterTexto('pref_nova_remota'),
        'valor_novo',
      );

      // Mais recente: deve sobrescrever
      await PreferenciasSoberanasService.mesclarRemotas([
        {
          'chave': 'pref_lww',
          'valor': 'valor_t11',
          'atualizado_em': '2026-11-30T11:00:00.000',
        },
      ]);

      expect(
        await PreferenciasSoberanasService.obterTexto('pref_lww'),
        'valor_t11',
      );
    });
  });

  group('OutboxMidiaService', () {
    test('enfileirar evita duplicatas e ignora caminho vazio ou asset',
        () async {
      await OutboxMidiaService.enfileirar(
        entidadeTipo: 'publicacao',
        entidadeId: 'pub_dup',
        caminhoLocal: '',
      );
      await OutboxMidiaService.enfileirar(
        entidadeTipo: 'publicacao',
        entidadeId: 'pub_dup',
        caminhoLocal: 'assets/logo.png',
      );
      await OutboxMidiaService.enfileirar(
        entidadeTipo: 'publicacao',
        entidadeId: 'pub_dup',
        caminhoLocal: '${tempDir.path}/foto_dup.jpg',
      );
      await OutboxMidiaService.enfileirar(
        entidadeTipo: 'publicacao',
        entidadeId: 'pub_dup',
        caminhoLocal: '${tempDir.path}/foto_dup.jpg',
      );

      final db = await BancoDadosService.db;
      final rows = await db.query('outbox_midias');
      expect(rows, hasLength(1));
      expect(OutboxMidiaService.pendenciasNotifier.value, 1);
    });

    test(
        'drenarFila envia via HTTP loopback e atualiza caminho local por remoto',
        () async {
      final arquivo = File('${tempDir.path}/upload_ok.jpg')
        ..writeAsBytesSync([1, 2, 3, 4, 5]);
      final agora = DateTime(2026, 11, 30, 12);

      await TimelineRepositorioSqlite.salvarPublicacao(
        PublicacaoSocial(
          id: 'pub_upload_ok',
          autorCpf: '11122233344',
          autorNome: 'Tester',
          tipo: TipoFeedSocial.fotos,
          midias: [
            MidiaPublicacao(caminhoRelativo: arquivo.path),
          ],
          criadaEm: agora,
          atualizadaEm: agora,
        ),
      );

      await OutboxMidiaService.enfileirar(
        entidadeTipo: 'publicacao',
        entidadeId: 'pub_upload_ok',
        caminhoLocal: arquivo.path,
      );

      final server = await HttpServer.bind('127.0.0.1', 0);
      addTearDown(() => server.close(force: true));

      server.listen((HttpRequest req) async {
        await req.drain<void>();
        if (req.uri.path == '/api/upload_imagem') {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'caminho': 'midias/remoto_ok.jpg'}));
        } else {
          req.response.statusCode = HttpStatus.notFound;
        }
        await req.response.close();
      });

      final enviadas = await OutboxMidiaService.drenarFila(
        ip: '127.0.0.1',
        porta: server.port,
      );

      expect(enviadas, 1);
      expect(OutboxMidiaService.pendenciasNotifier.value, 0);

      final db = await BancoDadosService.db;
      final pendentes = await db.query('outbox_midias');
      expect(pendentes, isEmpty);

      final pubAtualizada =
          await TimelineRepositorioSqlite.buscarPublicacaoPorId(
        'pub_upload_ok',
      );
      expect(pubAtualizada, isNotNull);
      expect(
        pubAtualizada!.midias.first.caminhoRelativo,
        'midias/remoto_ok.jpg',
      );
    });

    test('drenarFila incrementa tentativas em falha HTTP do servidor',
        () async {
      final arquivo = File('${tempDir.path}/upload_falha.jpg')
        ..writeAsBytesSync([9, 8, 7, 6]);

      await OutboxMidiaService.enfileirar(
        entidadeTipo: 'publicacao',
        entidadeId: 'pub_upload_falha',
        caminhoLocal: arquivo.path,
      );

      final server = await HttpServer.bind('127.0.0.1', 0);
      addTearDown(() => server.close(force: true));

      server.listen((HttpRequest req) async {
        await req.drain<void>();
        req.response.statusCode = HttpStatus.internalServerError;
        await req.response.close();
      });

      final enviadas = await OutboxMidiaService.drenarFila(
        ip: '127.0.0.1',
        porta: server.port,
      );

      expect(enviadas, 0);

      final db = await BancoDadosService.db;
      final rows = await db.query(
        'outbox_midias',
        where: 'entidade_id = ?',
        whereArgs: ['pub_upload_falha'],
      );
      expect(rows, hasLength(1));
      expect(rows.first['tentativas'], 1);
    });
  });
}
