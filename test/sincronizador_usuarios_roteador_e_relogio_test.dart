import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/services/contas_excluidas_service.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/models/referencia_loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/roteador_usuarios.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/sincronizador_usuarios_rede.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<({int status, Map<String, dynamic> body})> _requisicaoJson({
  required String metodo,
  required int porta,
  required String caminho,
  Map<String, String>? query,
  Map<String, dynamic>? corpo,
}) async {
  final client = HttpClient();
  try {
    final uri = Uri(
      scheme: 'http',
      host: '127.0.0.1',
      port: porta,
      path: caminho,
      queryParameters: query,
    );
    final req = metodo == 'POST'
        ? await client.postUrl(uri)
        : await client.getUrl(uri);
    if (corpo != null) {
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(corpo));
    }
    final resp = await req.close();
    final raw = await utf8.decodeStream(resp);
    return (
      status: resp.statusCode,
      body: jsonDecode(raw) as Map<String, dynamic>,
    );
  } finally {
    client.close(force: true);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late HttpServer server;
  late ServidorRedeLocal servidorRedeLocal;
  int offsetRelogioServidorMs = 0;

  setUpAll(() async {
    HttpOverrides.global = null;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('nous_sync_users_relogio_');

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
    BancoDadosService.resetDbInstanciaParaTestes();

    servidorRedeLocal = ServidorRedeLocal();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      if (request.uri.path == '/api/relogio' && request.method == 'GET') {
        final ts = DateTime.now().millisecondsSinceEpoch + offsetRelogioServidorMs;
        ServidorRedeLocal.responderJson(request, {'timestampMs': ts});
        return;
      }
      final atendido = await RoteadorUsuarios.atender(
        request,
        servidor: servidorRedeLocal,
      );
      if (!atendido) {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      }
    });
  });

  tearDownAll(() async {
    await server.close(force: true);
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

  setUp(() async {
    final db = await BancoDadosService.db;
    await db.delete('contas_usuarios');
    await db.delete('lojas');
    await db.delete('referencias_loja');
    SharedPreferences.setMockInitialValues({});
    offsetRelogioServidorMs = 0;
    RelogioRedeService.instancia.desmarcarSincronizado();
    await RelogioRedeService.instancia.alternarHabilitado(true);
  });

  group('RoteadorUsuarios (HTTP loopback + SQLite)', () {
    test('GET /api/usuario valida CPF vazio (400) e inexistente (404)', () async {
      final resp400 = await _requisicaoJson(
        metodo: 'GET',
        porta: server.port,
        caminho: '/api/usuario',
      );
      expect(resp400.status, HttpStatus.badRequest);
      expect(resp400.body['sucesso'], isFalse);

      final resp404 = await _requisicaoJson(
        metodo: 'GET',
        porta: server.port,
        caminho: '/api/usuario',
        query: {'cpf': '11122233344'},
      );
      expect(resp404.status, HttpStatus.notFound);
      expect(resp404.body['sucesso'], isFalse);
    });

    test('POST /api/usuario persiste e GET /api/usuario recupera sem perder foto local válida', () async {
      final fotoLocal = File('${tempDir.path}/foto_maria.jpg')
        ..writeAsBytesSync([10, 20, 30, 40]);

      final inicial = UsuarioNous(
        cpf: '11122233344',
        nome: 'Maria Silva',
        apelido: 'Mari',
        foto: fotoLocal.path,
        dataNascimento: '01/01/1990',
      );

      final post1 = await _requisicaoJson(
        metodo: 'POST',
        porta: server.port,
        caminho: '/api/usuario',
        corpo: inicial.toJson(),
      );
      expect(post1.status, HttpStatus.ok);
      expect(post1.body['sucesso'], isTrue);

      // Envia atualização sem foto — foto local válida deve ser preservada
      final atualizacaoSemFoto = UsuarioNous(
        cpf: '11122233344',
        nome: 'Maria Silva',
        apelido: 'Maria S.',
        biografia: 'Padaria artesanal',
        foto: '',
        dataNascimento: '01/01/1990',
      );
      final post2 = await _requisicaoJson(
        metodo: 'POST',
        porta: server.port,
        caminho: '/api/usuario',
        corpo: atualizacaoSemFoto.toJson(),
      );
      expect(post2.status, HttpStatus.ok);

      final getResp = await _requisicaoJson(
        metodo: 'GET',
        porta: server.port,
        caminho: '/api/usuario',
        query: {'cpf': '11122233344'},
      );
      expect(getResp.status, HttpStatus.ok);
      final recuperado = UsuarioNous.fromJson(
        getResp.body['usuario'] as Map<String, dynamic>,
      );
      expect(recuperado.apelido, 'Maria S.');
      expect(recuperado.biografia, 'Padaria artesanal');
      expect(recuperado.foto, fotoLocal.path);
    });

    test('GET /api/usuarios filtra CPFs inválidos e blackview e retorna excluídos', () async {
      await ContasNousService.salvar(
        const UsuarioNous(
          cpf: '12345678901',
          nome: 'Ana Clara',
          dataNascimento: '',
        ),
      );
      await ContasNousService.salvar(
        const UsuarioNous(
          cpf: '99988877766',
          nome: 'Blackview',
          dataNascimento: '',
        ),
      );
      await ContasNousService.salvar(
        const UsuarioNous(
          cpf: '12345',
          nome: 'Curto',
          dataNascimento: '',
        ),
      );
      await ContasExcluidasService.salvarRegistro(
        ContaExcluidaNous(
          cpf: '55544433322',
          nome: 'Excluído',
          excluidoEm: DateTime(2026, 1, 1).toIso8601String(),
        ),
      );

      final resp = await _requisicaoJson(
        metodo: 'GET',
        porta: server.port,
        caminho: '/api/usuarios',
      );
      expect(resp.status, HttpStatus.ok);
      expect(resp.body['sucesso'], isTrue);

      final usuarios = (resp.body['usuarios'] as List<dynamic>)
          .map((e) => UsuarioNous.fromJson(e as Map<String, dynamic>))
          .toList();
      expect(usuarios.map((u) => u.cpf), ['12345678901']);

      final excluidos = resp.body['excluidos'] as List<dynamic>;
      expect(excluidos.length, 1);
    });

    test('POST /api/sincronizar_perfis_usuario rejeita CPF vazio e sincroniza lojas do CPF', () async {
      final resp400 = await _requisicaoJson(
        metodo: 'POST',
        porta: server.port,
        caminho: '/api/sincronizar_perfis_usuario',
        corpo: {'cpf': ''},
      );
      expect(resp400.status, HttpStatus.badRequest);

      final loja = Loja(
        id: 'loja_sync_1',
        nome: 'Padaria Central',
        cnpj: '00000000000100',
        telefone: '11999999999',
        endereco: 'Rua A',
        numero: '10',
        email: 'padaria@nous.app',
        categorias: 'Alimentação',
        tags: 'pão',
        cpfDonoOriginal: '11122233344',
        membros: [
          MembroLoja(
            cpf: '11122233344',
            nome: 'Maria',
            papel: PapelMembro.dono,
            desde: DateTime(2026, 1, 1),
          ),
        ],
      );
      const ref = ReferenciaLoja(
        lojaId: 'loja_sync_1',
        cpfDonoOriginal: '11122233344',
      );

      final resp200 = await _requisicaoJson(
        metodo: 'POST',
        porta: server.port,
        caminho: '/api/sincronizar_perfis_usuario',
        corpo: {
          'cpf': '111.222.333-44',
          'referencias': [ref.toJson()],
          'lojas': [loja.toJson()],
        },
      );

      expect(resp200.status, HttpStatus.ok);
      expect(resp200.body['sucesso'], isTrue);
      final lojasResp = (resp200.body['lojas'] as List<dynamic>)
          .map((e) => Loja.fromJson(e as Map<String, dynamic>))
          .toList();
      expect(lojasResp.map((l) => l.id), contains('loja_sync_1'));

      final lojaSalva = await LojasService.carregarLojaPorId('loja_sync_1');
      expect(lojaSalva?.nome, 'Padaria Central');
    });
  });

  group('SincronizadorUsuariosRede', () {
    test('mesclarUsuarios não sobrescreve foto local válida por vazio', () {
      final sinc = SincronizadorUsuariosRede();
      final fotoLocal = File('${tempDir.path}/avatar_valido.jpg')
        ..writeAsBytesSync([1, 2, 3, 4]);

      final local = UsuarioNous(
        cpf: '22233344455',
        nome: 'João Pedro',
        foto: fotoLocal.path,
        dataNascimento: '10/05/1992',
        emails: const ['joao@local.com'],
      );
      const remoto = UsuarioNous(
        cpf: '22233344455',
        nome: 'João Pedro',
        foto: '',
        apelidoPublico: 'JP',
        biografia: 'Café especial',
        dataNascimento: '10/05/1992',
        emails: ['joao@remoto.com'],
      );

      final mesclado = sinc.mesclarUsuarios(local, remoto);
      expect(mesclado.foto, fotoLocal.path);
      expect(mesclado.apelidoPublico, 'JP');
      expect(mesclado.biografia, 'Café especial');
      expect(
        mesclado.emails,
        containsAll(['joao@local.com', 'joao@remoto.com']),
      );
    });

    test('enviarUsuario e buscarUsuarioRemoto sincronizam via HTTP loopback', () async {
      final sinc = SincronizadorUsuariosRede();
      final fotoLocal = File('${tempDir.path}/avatar_carlos.jpg')
        ..writeAsBytesSync([5, 6, 7, 8]);

      final usuarioEnvio = UsuarioNous(
        cpf: '33344455566',
        nome: 'Carlos Souza',
        apelido: 'Carlinhos',
        biografia: 'Marceneiro',
        foto: fotoLocal.path,
        dataNascimento: '02/02/1985',
      );

      final enviado = await sinc.enviarUsuario(
        ipServidor: '127.0.0.1',
        portaServidor: server.port,
        usuario: usuarioEnvio,
      );
      expect(enviado, isTrue);

      final buscado = await sinc.buscarUsuarioRemoto(
        ipServidor: '127.0.0.1',
        portaServidor: server.port,
        cpf: '333.444.555-66',
      );
      expect(buscado, isNotNull);
      expect(buscado!.apelido, 'Carlinhos');
      expect(buscado.biografia, 'Marceneiro');
      expect(buscado.foto, fotoLocal.path);

      final persistido = await ContasNousService.buscarPorCpf('33344455566');
      expect(persistido?.biografia, 'Marceneiro');
      expect(persistido?.foto, fotoLocal.path);
    });
  });

  group('RelogioRedeService (Algoritmo de Cristian)', () {
    test('calibra offset contra /api/relogio e ajusta RelogioRedeService.agora()', () async {
      offsetRelogioServidorMs = 60000;
      final relogio = RelogioRedeService.instancia;

      final ok = await relogio.sincronizarComServidor(
        ip: '127.0.0.1',
        porta: server.port,
      );
      expect(ok, isTrue);
      expect(relogio.estaSincronizado, isTrue);
      expect(relogio.servidorReferencia, '127.0.0.1:${server.port}');
      expect(
        relogio.diferencaRelogio.inMilliseconds,
        inInclusiveRange(58000, 62000),
      );

      final diffAgora =
          RelogioRedeService.agora().difference(DateTime.now()).inMilliseconds;
      expect(diffAgora, inInclusiveRange(58000, 62000));

      relogio.desmarcarSincronizado();
      expect(relogio.estaSincronizado, isFalse);
      final diffSemSync =
          RelogioRedeService.agora().difference(DateTime.now()).inMilliseconds.abs();
      expect(diffSemSync, lessThan(2000));
    });

    test('não sincroniza quando desabilitado via alternarHabilitado(false)', () async {
      offsetRelogioServidorMs = 45000;
      final relogio = RelogioRedeService.instancia;
      await relogio.alternarHabilitado(false);

      final ok = await relogio.sincronizarComServidor(
        ip: '127.0.0.1',
        porta: server.port,
      );
      expect(ok, isFalse);
      expect(relogio.estaSincronizado, isFalse);

      await relogio.alternarHabilitado(true);
    });
  });
}
