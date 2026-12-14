import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<int> _escolherPortaEfemera() async {
  final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final porta = socket.port;
  await socket.close();
  return porta;
}

Future<({int status, Map<String, dynamic> body})> _httpGet(
  String host,
  int porta,
  String path,
) async {
  final client = HttpClient();
  try {
    final req = await client.getUrl(Uri.parse('http://$host:$porta$path'));
    final resp = await req.close();
    final raw = await utf8.decodeStream(resp);
    return (status: resp.statusCode, body: jsonDecode(raw) as Map<String, dynamic>);
  } finally {
    client.close(force: true);
  }
}

Future<({int status, Map<String, dynamic> body})> _httpPostJson(
  String host,
  int porta,
  String path,
  Map<String, dynamic> payload,
) async {
  final client = HttpClient();
  try {
    final req = await client.postUrl(Uri.parse('http://$host:$porta$path'));
    req.headers.contentType = ContentType.json;
    req.write(jsonEncode(payload));
    final resp = await req.close();
    final raw = await utf8.decodeStream(resp);
    return (status: resp.statusCode, body: jsonDecode(raw) as Map<String, dynamic>);
  } finally {
    client.close(force: true);
  }
}

Loja _criarLojaBase({
  required String lojaId,
  required String cpfDono,
  required String cpfMembro,
}) {
  return Loja(
    id: lojaId,
    cpfDonoOriginal: cpfDono,
    nome: 'Loja Teste Soberana',
    cnpj: '12345678000199',
    telefone: '11999999999',
    endereco: 'Rua Central',
    numero: '100',
    email: 'loja@nous.local',
    categorias: 'Lanches',
    tags: 'lanches',
    clientesLoja: const [
      Cliente(id: 'cli_sigiloso', nome: 'Cliente Fiado Sigiloso', telefone: '11988887777'),
    ],
    membros: [
      MembroLoja(cpf: cpfDono, nome: 'Dono Teste', papel: PapelMembro.dono, desde: DateTime(2026, 1, 1)),
      MembroLoja(cpf: cpfMembro, nome: 'Membro Teste', papel: PapelMembro.funcionario, desde: DateTime(2026, 1, 2)),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  const cpfDono = '11122233344';
  const cpfMembro = '22233344455';
  const cpfVisitante = '99988877766';
  const lojaId = 'loja_teste_rede_1';

  setUpAll(() async {
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('nous_rede_test_');
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
    await BancoDadosService.db;
  });

  tearDownAll(() async {
    try {
      await (await BancoDadosService.db).close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    if (tempDir.existsSync()) {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
  });

  late ServidorRedeLocal servidor;
  late PdvProvider pdv;
  late AuthProvider auth;
  late int porta;

  setUp(() async {
    servidor = ServidorRedeLocal();
    pdv = PdvProvider();
    auth = AuthProvider();
    await pdv.entrarComCpf(cpfDono);

    final lojaBase = _criarLojaBase(lojaId: lojaId, cpfDono: cpfDono, cpfMembro: cpfMembro);
    await pdv.adicionarOuAtualizarLoja(lojaBase);

    porta = await _escolherPortaEfemera();
    final iniciou = await servidor.iniciar(loja: lojaBase, pdv: pdv, auth: auth, portaInicial: porta);
    expect(iniciou, isTrue);
    porta = servidor.porta;
  });

  tearDown(() async {
    await servidor.parar();
    pdv.dispose();
    auth.dispose();
  });

  group('RoteadorLojaPedidos (REST)', () {
    test('GET /api/loja retorna visão completa para membro e toVisaoPublica() para visitante', () async {
      final respMembro = await _httpGet('127.0.0.1', porta, '/api/loja?cpf=$cpfMembro&dispositivo=TermMembro');
      expect(respMembro.status, HttpStatus.ok);
      expect(respMembro.body['sucesso'], isTrue);
      expect(respMembro.body['papelConexao'], equals('membro'));
      final lojaMembro = respMembro.body['loja'] as Map<String, dynamic>;
      expect((lojaMembro['clientesLoja'] as List), isNotEmpty);
      expect((lojaMembro['membros'] as List).length, equals(2));

      final ipLan = await ServidorRedeLocal.obterIpLocal();
      if (ipLan != null && ipLan.isNotEmpty && !(InternetAddress.tryParse(ipLan)?.isLoopback ?? true)) {
        final respCliente = await _httpGet(ipLan, porta, '/api/loja?cpf=$cpfVisitante&dispositivo=CelularVisitante');
        expect(respCliente.status, HttpStatus.ok);
        expect(respCliente.body['sucesso'], isTrue);
        expect(respCliente.body['papelConexao'], equals('cliente'));
        final lojaCliente = respCliente.body['loja'] as Map<String, dynamic>;
        expect(lojaCliente['clientesLoja'], isEmpty);
        expect(lojaCliente['fornecedoresLoja'], isEmpty);
        expect(lojaCliente['pedidosLoja'], isEmpty);
        expect(lojaCliente['movimentosEstoque'], isEmpty);
        expect(lojaCliente['membros'], isEmpty);
      } else {
        final publica = pdv.buscarPorId(lojaId)!.toVisaoPublica();
        expect(publica.clientesLoja, isEmpty);
        expect(publica.membros, isEmpty);
      }
    });

    test('POST /api/pedido, /api/movimento_estoque, /api/mesa, /api/pedidos/reconciliar e /api/loja/sair', () async {
      final pedido = PedidoLoja(
        id: 'ped_rest_1',
        numero: 101,
        clienteId: cpfVisitante,
        clienteNome: 'João Visitante',
        produtoNome: 'X-Burger',
        dataHora: DateTime.now(),
        valor: 32.5,
        lojaId: lojaId,
        itens: const [ItemVendido(itemId: 'item_x', nomeItem: 'X-Burger', precoItem: 32.5, quantidade: 1)],
      );
      final respPed = await _httpPostJson('127.0.0.1', porta, '/api/pedido', pedido.toJson());
      expect(respPed.status, HttpStatus.ok);
      expect(respPed.body['sucesso'], isTrue);
      expect(pdv.buscarPorId(lojaId)!.pedidosLoja.any((p) => p.id == 'ped_rest_1'), isTrue);

      final mov = MovimentoEstoque(
        id: 'mov_rest_1',
        itemId: 'item_x',
        tipo: TipoMovimentoEstoque.saida,
        quantidade: 2,
        dataHora: DateTime.now(),
        cpfAutor: cpfMembro,
        nomeAutor: 'Membro Teste',
      );
      final respMov = await _httpPostJson('127.0.0.1', porta, '/api/movimento_estoque', {...mov.toJson(), 'lojaId': lojaId});
      expect(respMov.status, HttpStatus.ok);
      expect(respMov.body['sucesso'], isTrue);
      expect(pdv.buscarPorId(lojaId)!.movimentosEstoque.any((m) => m.id == 'mov_rest_1'), isTrue);

      final mesa = MesaLoja(
        id: 'mesa_rest_1',
        numero: '05',
        status: StatusMesa.ocupada,
        itens: [
          ItemComandaMesa(
            id: 'ic_1',
            item: const ItemVendido(itemId: 'item_x', nomeItem: 'X-Burger', precoItem: 32.5, quantidade: 1),
            autorCpf: cpfMembro,
            dataHora: DateTime.now(),
          ),
        ],
      );
      final respMesa = await _httpPostJson('127.0.0.1', porta, '/api/mesa', {...mesa.toJson(), 'lojaId': lojaId});
      expect(respMesa.status, HttpStatus.ok);
      expect(respMesa.body['sucesso'], isTrue);
      final mesaSalva = pdv.buscarPorId(lojaId)!.mesas.firstWhere((m) => m.id == 'mesa_rest_1');
      expect(mesaSalva.status, StatusMesa.ocupada);
      expect(mesaSalva.itens.length, equals(1));

      final respRec = await _httpPostJson('127.0.0.1', porta, '/api/pedidos/reconciliar', {
        'lojaId': lojaId,
        'ids': ['ped_rest_1', 'ped_inexistente'],
      });
      expect(respRec.status, HttpStatus.ok);
      expect(respRec.body['sucesso'], isTrue);
      final listaRec = respRec.body['pedidos'] as List;
      expect(listaRec.length, equals(1));
      expect(listaRec.first['id'], equals('ped_rest_1'));

      await Future.delayed(const Duration(milliseconds: 100));
      final respSair = await _httpPostJson('127.0.0.1', porta, '/api/loja/sair', {'cpf': cpfMembro, 'lojaId': lojaId});
      expect(respSair.status, HttpStatus.ok);
      expect(respSair.body['sucesso'], isTrue);

      final lojaBanco = await LojasService.carregarLojaPorId(lojaId);
      expect(lojaBanco, isNotNull);
      expect(lojaBanco!.membros.any((m) => m.cpf == cpfMembro), isFalse);
    });
  });

  group('Isolamento de privacidade no WebSocket', () {
    test('Cliente nunca recebe movimento_estoque, mesa_atualizada, caixa_atualizado ou pedido de outro CPF', () async {
      final wsMembro = await WebSocket.connect('ws://127.0.0.1:$porta/api/ws', headers: {'x-forwarded-for': '10.20.0.1'});
      final wsCliente = await WebSocket.connect('ws://127.0.0.1:$porta/api/ws', headers: {'x-forwarded-for': '10.20.0.2'});

      final eventosMembro = <Map<String, dynamic>>[];
      final eventosCliente = <Map<String, dynamic>>[];
      final subMembro = wsMembro.listen((raw) {
        if (raw is String) eventosMembro.add(jsonDecode(raw) as Map<String, dynamic>);
      });
      final subCliente = wsCliente.listen((raw) {
        if (raw is String) eventosCliente.add(jsonDecode(raw) as Map<String, dynamic>);
      });

      try {
        final pubMembro =
            await CriptografiaService.obterOuGerarChavePublica(cpfMembro);
        final pubVisitante =
            await CriptografiaService.obterOuGerarChavePublica(cpfVisitante);
        wsMembro.add(jsonEncode(await AssinaturaRedeService.assinarPayload({
          'tipo': 'identificacao',
          'cpf': cpfMembro,
          'chavePublica': pubMembro,
          'nomeUsuario': 'Membro WS',
          'nomeDispositivo': 'TermMembroWS',
        }, cpfMembro)));
        wsCliente.add(jsonEncode(await AssinaturaRedeService.assinarPayload({
          'tipo': 'identificacao',
          'cpf': cpfVisitante,
          'chavePublica': pubVisitante,
          'nomeUsuario': 'Cliente WS',
          'nomeDispositivo': 'TermClienteWS',
        }, cpfVisitante)));
        await Future.delayed(const Duration(milliseconds: 150));
        eventosMembro.clear();
        eventosCliente.clear();

        servidor.notificarTodos({'tipo': 'movimento_estoque', 'lojaId': lojaId, 'movimento': {'id': 'm_priv_1'}});
        servidor.notificarTodos({'tipo': 'mesa_atualizada', 'lojaId': lojaId, 'mesa': {'id': 'mesa_priv_1'}});
        servidor.notificarTodos({'tipo': 'caixa_atualizado', 'lojaId': lojaId, 'turno': {'id': 'turno_priv_1'}});
        servidor.notificarTodos({
          'tipo': 'pedido_adicionado',
          'pedido': {
            'id': 'ped_outro_cpf',
            'numero': 201,
            'clienteId': '77766655544',
            'cpfCliente': '77766655544',
            'clienteNome': 'Terceiro',
            'produtoNome': 'Suco',
            'dataHora': DateTime.now().toIso8601String(),
            'valor': 10.0,
            'lojaId': lojaId,
          },
        });
        servidor.notificarTodos({
          'tipo': 'pedido_adicionado',
          'pedido': {
            'id': 'ped_meu_cpf',
            'numero': 202,
            'clienteId': cpfVisitante,
            'cpfCliente': cpfVisitante,
            'clienteNome': 'Cliente WS',
            'produtoNome': 'Café',
            'dataHora': DateTime.now().toIso8601String(),
            'valor': 8.0,
            'lojaId': lojaId,
          },
        });

        await Future.delayed(const Duration(milliseconds: 150));

        expect(
          eventosMembro.map((e) => e['tipo']).toList(),
          containsAll(['movimento_estoque', 'mesa_atualizada', 'caixa_atualizado', 'pedido_adicionado']),
        );

        final tiposCliente = eventosCliente.map((e) => e['tipo']).toList();
        expect(tiposCliente, isNot(contains('movimento_estoque')));
        expect(tiposCliente, isNot(contains('mesa_atualizada')));
        expect(tiposCliente, isNot(contains('caixa_atualizado')));

        final pedidosCliente = eventosCliente
            .where((e) => e['tipo'] == 'pedido_adicionado')
            .map((e) => (e['pedido'] as Map<String, dynamic>)['id'])
            .toList();
        expect(pedidosCliente, equals(['ped_meu_cpf']));
        expect(pedidosCliente, isNot(contains('ped_outro_cpf')));
      } finally {
        await subMembro.cancel();
        await subCliente.cancel();
        await wsMembro.close();
        await wsCliente.close();
      }
    });
  });

  group('Estresse concorrente (Future.wait)', () {
    test('30 requisições simultâneas (pedidos, estoque e mesma mesa) persistem sem database is locked', () async {
      const totalPedidos = 12;
      const totalMovimentos = 10;
      const totalItensMesa = 8;

      final futuros = <Future<({int status, Map<String, dynamic> body})>>[];
      for (var i = 0; i < totalPedidos; i++) {
        final pedido = PedidoLoja(
          id: 'ped_stress_$i',
          numero: 300 + i,
          clienteId: cpfVisitante,
          clienteNome: 'Cliente $i',
          produtoNome: 'Item $i',
          dataHora: DateTime.now(),
          valor: 15.0 + i,
          lojaId: lojaId,
        );
        futuros.add(_httpPostJson('127.0.0.1', porta, '/api/pedido', pedido.toJson()));
      }
      for (var i = 0; i < totalMovimentos; i++) {
        final mov = MovimentoEstoque(
          id: 'mov_stress_$i',
          itemId: 'item_stress',
          tipo: TipoMovimentoEstoque.saida,
          quantidade: 1,
          dataHora: DateTime.now(),
          cpfAutor: cpfMembro,
        );
        futuros.add(_httpPostJson('127.0.0.1', porta, '/api/movimento_estoque', {...mov.toJson(), 'lojaId': lojaId}));
      }
      for (var i = 0; i < totalItensMesa; i++) {
        final mesa = MesaLoja(
          id: 'mesa_stress_1',
          numero: '99',
          status: StatusMesa.ocupada,
          itens: [
            ItemComandaMesa(
              id: 'item_mesa_stress_$i',
              item: ItemVendido(itemId: 'prod_$i', nomeItem: 'Produto $i', precoItem: 10.0, quantidade: 1),
              autorCpf: cpfMembro,
              dataHora: DateTime.now().add(Duration(milliseconds: i)),
            ),
          ],
        );
        futuros.add(_httpPostJson('127.0.0.1', porta, '/api/mesa', {...mesa.toJson(), 'lojaId': lojaId}));
      }

      final resultados = await Future.wait(futuros);
      expect(resultados.length, equals(totalPedidos + totalMovimentos + totalItensMesa));
      for (final r in resultados) {
        expect(r.status, HttpStatus.ok);
        expect(r.body['sucesso'], isTrue);
      }

      await Future.delayed(const Duration(milliseconds: 350));

      final lojaPersistida = await LojasService.carregarLojaPorId(lojaId);
      expect(lojaPersistida, isNotNull);
      for (var i = 0; i < totalPedidos; i++) {
        expect(lojaPersistida!.pedidosLoja.any((p) => p.id == 'ped_stress_$i'), isTrue);
      }
      for (var i = 0; i < totalMovimentos; i++) {
        expect(lojaPersistida!.movimentosEstoque.any((m) => m.id == 'mov_stress_$i'), isTrue);
      }
      expect(lojaPersistida!.mesas.firstWhere((m) => m.id == 'mesa_stress_1').itens.length, equals(totalItensMesa));
    });
  });
}
