import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/autorizador_loja_balcao.dart';
import 'package:nous/src/features/pdv/services/rede_local/seguranca_servidor_relay.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  const cpfDono = '11122233344';
  const cpfExMembro = '99988877766';
  const lojaId = 'loja_seguranca_balcao_1';

  Loja criarLoja() {
    return Loja(
      id: lojaId,
      cpfDonoOriginal: cpfDono,
      nome: 'Loja Protegida',
      cnpj: '12345678000199',
      telefone: '11999990000',
      endereco: 'Rua Segura',
      numero: '1',
      email: 'segura@nous.local',
      categorias: 'Geral',
      tags: 'geral',
      clientesLoja: const [
        Cliente(id: 'cli_priv', nome: 'Cliente Confidencial', telefone: '11911112222'),
      ],
      membros: [
        MembroLoja(
          cpf: cpfDono,
          nome: 'Dono',
          papel: PapelMembro.dono,
          desde: DateTime(2026, 1, 1),
        ),
      ],
    );
  }

  setUpAll(() async {
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('nous_seguranca_rede_test_');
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
    await ServidorRedeLocal().parar();
    try {
      await (await BancoDadosService.db).close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('AutorizadorLojaBalcao e Permissões HTTP/WS', () {
    test('AutorizadorLojaBalcao bloqueia loja coletiva e loja sem vínculo do operador', () async {
      final loja = criarLoja();
      expect(
        AutorizadorLojaBalcao.obterLojaHospedada(
          lojaIdBruto: PdvProvider.idLojaColetivaNous,
          lojaAtiva: loja,
          pdvProvider: null,
          cpfOperadorBalcao: cpfDono,
        ),
        isNull,
      );
      expect(
        AutorizadorLojaBalcao.obterLojaHospedada(
          lojaIdBruto: '',
          lojaAtiva: loja,
          pdvProvider: null,
          cpfOperadorBalcao: cpfDono,
        ),
        isNull,
      );
      expect(
        AutorizadorLojaBalcao.obterLojaHospedada(
          lojaIdBruto: lojaId,
          lojaAtiva: loja,
          pdvProvider: null,
          cpfOperadorBalcao: cpfDono,
        )?.id,
        lojaId,
      );
    });

    test('RoteadorLojaPedidos rejeita ex-membro (403), loja coletiva (403) e loopback WS sem túnel (400)', () async {
      await LojasService.salvar(cpfDono, [criarLoja()]);
      final pdv = PdvProvider();
      await pdv.entrarComCpf(cpfDono);

      final servidor = ServidorRedeLocal();
      final ok = await servidor.iniciar(
        loja: pdv.buscarPorId(lojaId),
        pdv: pdv,
        portaInicial: 18981,
      );
      expect(ok, isTrue);
      final porta = servidor.porta;

      // 1) Ex-membro tentando atualizar loja via POST /api/loja/atualizar
      final client = HttpClient();
      try {
        final req = await client.post('127.0.0.1', porta, '/api/loja/atualizar');
        req.headers.contentType = ContentType.json;
        req.headers.set('x-cpf-remetente', cpfExMembro);
        req.write(jsonEncode(
          criarLoja().copyWith(nome: 'Loja Invadida').toJson(),
        ));
        final res = await req.close();
        await res.drain<void>();
        expect(res.statusCode, HttpStatus.forbidden);

        // 2) Tentativa de sobrescrever loja coletiva
        final reqColetiva = await client.post('127.0.0.1', porta, '/api/loja/atualizar');
        reqColetiva.headers.contentType = ContentType.json;
        reqColetiva.headers.set('x-cpf-remetente', cpfDono);
        reqColetiva.write(jsonEncode(
          Loja(
            id: PdvProvider.idLojaColetivaNous,
            cpfDonoOriginal: cpfDono,
            nome: 'Loja Coletiva',
            cnpj: '12345678000199',
            telefone: '11999990000',
            endereco: 'Rua Segura',
            numero: '1',
            email: 'segura@nous.local',
            categorias: 'Geral',
            tags: 'geral',
          ).toJson(),
        ));
        final resColetiva = await reqColetiva.close();
        await resColetiva.drain<void>();
        expect(resColetiva.statusCode, HttpStatus.forbidden);

        // 3) Ex-membro tentando movimentar estoque via POST /api/movimento_estoque -> 403
        final reqMov = await client.post('127.0.0.1', porta, '/api/movimento_estoque');
        reqMov.headers.contentType = ContentType.json;
        reqMov.headers.set('x-cpf-remetente', cpfExMembro);
        reqMov.write(jsonEncode({
          'id': 'mov_invasor_1',
          'lojaId': lojaId,
          'itemId': 'item_1',
          'nomeItem': 'Item',
          'tipo': 'saida',
          'quantidade': 10.0,
          'motivo': 'Fraude',
          'dataHora': DateTime(2026, 12, 2).toIso8601String(),
        }));
        final resMov = await reqMov.close();
        await resMov.drain<void>();
        expect(resMov.statusCode, HttpStatus.forbidden);

        // 4) Ex-membro tentando quitar/alterar pedido via POST /api/pedido -> 403
        final reqPed = await client.post('127.0.0.1', porta, '/api/pedido');
        reqPed.headers.contentType = ContentType.json;
        reqPed.headers.set('x-cpf-remetente', cpfExMembro);
        reqPed.write(jsonEncode({
          'id': 'ped_fraude_1',
          'lojaId': lojaId,
          'numero': 99,
          'clienteNome': 'Fraude',
          'produtoNome': 'Produto',
          'dataHora': DateTime(2026, 12, 2).toIso8601String(),
          'valor': 100.0,
          'status': 'concluido',
          'quitado': true,
          'valorPago': 100.0,
        }));
        final resPed = await reqPed.close();
        await resPed.drain<void>();
        expect(resPed.statusCode, HttpStatus.forbidden);

        // 5) Loopback puro no WebSocket sem header de túnel deve retornar 400 Bad Request
        final reqWs = await client.get('127.0.0.1', porta, '/api/ws');
        reqWs.headers.set('Connection', 'Upgrade');
        reqWs.headers.set('Upgrade', 'websocket');
        reqWs.headers.set('Sec-WebSocket-Key', 'dGhlIHNhbXBsZSBub25jZQ==');
        reqWs.headers.set('Sec-WebSocket-Version', '13');
        final resWs = await reqWs.close();
        await resWs.drain<void>();
        expect(resWs.statusCode, HttpStatus.badRequest);
      } finally {
        client.close();
      }

      await servidor.parar();
      pdv.dispose();
    });
  });

  group('SegurancaServidorRelay e AssinaturaRedeService', () {
    test('SegurancaServidorRelay descarta mensagem WebSocket acima do limite de bytes', () {
      final gigante = 'A' * (SegurancaServidorRelay.limiteBytesMensagemWs + 10);
      final permitida = SegurancaServidorRelay.verificarMensagemWsPermitida(
        null,
        '192.168.1.200',
        gigante,
      );
      expect(permitida, isFalse);
    });

    test('AssinaturaRedeService rejeita payload adulterado e tentativa de falsificação de CPF', () async {
      final contaDono = UsuarioNous(
        cpf: cpfDono,
        nome: 'Dono Legítimo',
        dataNascimento: '1990-01-01',
      );
      final contaFalsa = UsuarioNous(
        cpf: cpfExMembro,
        nome: 'Impostor',
        dataNascimento: '1992-02-02',
      );

      final payloadOriginal = <String, dynamic>{
        'tipo': 'timeline_publicacao',
        'publicacao': {
          'id': 'pub_1',
          'autorCpf': cpfDono,
          'conteudo': 'Texto legítimo',
        },
      };

      final assinado = await AssinaturaRedeService.assinarPayload(
        payloadOriginal,
        cpfDono,
      );
      // Salva chave pública gerada na conta do dono para verificação
      final chavePublicaDono =
          await CriptografiaService.obterOuGerarChavePublica(cpfDono);
      await ContasNousService.salvar(
        contaDono.copyWith(chavePublica: chavePublicaDono),
      );
      await ContasNousService.salvar(contaFalsa);

      expect(await AssinaturaRedeService.verificarPayload(assinado), isTrue);

      // Adulteração de conteúdo após assinatura
      final adulterado = Map<String, dynamic>.from(assinado);
      adulterado['publicacao'] = {
        'id': 'pub_1',
        'autorCpf': cpfDono,
        'conteudo': 'Texto adulterado por terceiro',
      };
      expect(await AssinaturaRedeService.verificarPayload(adulterado), isFalse);

      // Falsificação de autorCpf diferente do assinanteCpf
      final falsificado = Map<String, dynamic>.from(assinado);
      falsificado['publicacao'] = {
        'id': 'pub_1',
        'autorCpf': cpfExMembro,
        'conteudo': 'Texto legítimo',
      };
      expect(await AssinaturaRedeService.verificarPayload(falsificado), isFalse);
    });
  });
}
