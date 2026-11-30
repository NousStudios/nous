import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const cpfAlice = '11122233344';
  const cpfBob = '55566677788';

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async {
        return Directory.systemTemp.path;
      },
    );

    await BancoDadosService.db;
  });

  group('CriptografiaService — Assinatura Digital Ed25519', () {
    test('gera par de chaves Ed25519 idempotente por CPF e distinto entre usuários',
        () async {
      final pubAlice1 =
          await CriptografiaService.obterOuGerarChavePublica(cpfAlice);
      final pubAlice2 =
          await CriptografiaService.obterOuGerarChavePublica(cpfAlice);
      final pubBob = await CriptografiaService.obterOuGerarChavePublica(cpfBob);

      expect(pubAlice1, isNotEmpty);
      expect(pubAlice1, equals(pubAlice2));
      expect(pubBob, isNotEmpty);
      expect(pubBob, isNot(equals(pubAlice1)));
      expect(await CriptografiaService.obterOuGerarChavePublica(''), isEmpty);
    });

    test('assinarDados e verificarAssinatura validam payload íntegro', () async {
      final pubAlice =
          await CriptografiaService.obterOuGerarChavePublica(cpfAlice);
      const mensagem = '{"tipo":"timeline_publicacao","id":"pub_001"}';

      final assinatura = await CriptografiaService.assinarDados(
        cpf: cpfAlice,
        mensagem: mensagem,
      );

      expect(assinatura, isNotNull);
      expect(assinatura, isNotEmpty);

      final valida = await CriptografiaService.verificarAssinatura(
        mensagem: mensagem,
        assinaturaHex: assinatura!,
        chavePublicaHex: pubAlice,
      );
      expect(valida, isTrue);
    });

    test('verificarAssinatura rejeita payload adulterado', () async {
      final pubAlice =
          await CriptografiaService.obterOuGerarChavePublica(cpfAlice);
      const mensagemOriginal = '{"tipo":"pedido","valor":45.90}';
      const mensagemAdulterada = '{"tipo":"pedido","valor":0.01}';

      final assinatura = await CriptografiaService.assinarDados(
        cpf: cpfAlice,
        mensagem: mensagemOriginal,
      );
      expect(assinatura, isNotNull);

      final valida = await CriptografiaService.verificarAssinatura(
        mensagem: mensagemAdulterada,
        assinaturaHex: assinatura!,
        chavePublicaHex: pubAlice,
      );
      expect(valida, isFalse);
    });

    test('verificarAssinatura rejeita assinatura inválida ou de outra chave',
        () async {
      final pubAlice =
          await CriptografiaService.obterOuGerarChavePublica(cpfAlice);
      final pubBob = await CriptografiaService.obterOuGerarChavePublica(cpfBob);
      const mensagem = 'mensagem autenticada de Alice';

      final assinaturaAlice = await CriptografiaService.assinarDados(
        cpf: cpfAlice,
        mensagem: mensagem,
      );
      expect(assinaturaAlice, isNotNull);

      // Assinatura de Alice verificada com a chave pública de Bob deve falhar.
      final validaComChaveErrada = await CriptografiaService.verificarAssinatura(
        mensagem: mensagem,
        assinaturaHex: assinaturaAlice!,
        chavePublicaHex: pubBob,
      );
      expect(validaComChaveErrada, isFalse);

      // Assinatura malformada / corrompida deve falhar com segurança.
      final validaMalformada = await CriptografiaService.verificarAssinatura(
        mensagem: mensagem,
        assinaturaHex: 'deadbeef',
        chavePublicaHex: pubAlice,
      );
      expect(validaMalformada, isFalse);

      // Campos vazios devem retornar false.
      final validaVazia = await CriptografiaService.verificarAssinatura(
        mensagem: mensagem,
        assinaturaHex: '',
        chavePublicaHex: pubAlice,
      );
      expect(validaVazia, isFalse);
    });
  });

  group('AssinaturaRedeService — Proteção de Payloads na Rede', () {
    late String pubAlice;

    setUp(() async {
      pubAlice = await CriptografiaService.obterOuGerarChavePublica(cpfAlice);
      await ContasNousService.salvar(
        UsuarioNous(
          cpf: cpfAlice,
          nome: 'Alice Teste',
          dataNascimento: '1990-01-01',
          chavePublica: pubAlice,
        ),
        permitirReativacao: true,
      );
    });

    test('assinarPayload anexa metadados e verificarPayload aprova payload íntegro',
        () async {
      final payloadOriginal = <String, dynamic>{
        'tipo': 'timeline_publicacao',
        'publicacao': {
          'id': 'pub_123',
          'autorCpf': cpfAlice,
          'texto': 'Post autenticado via Ed25519',
        },
      };

      final assinado = await AssinaturaRedeService.assinarPayload(
        payloadOriginal,
        cpfAlice,
      );

      expect(assinado['assinanteCpf'], equals(cpfAlice));
      expect(assinado['assinadoEm'], isA<String>());
      expect((assinado['assinadoEm'] as String), isNotEmpty);
      expect(assinado['assinaturaEd25519'], isA<String>());
      expect((assinado['assinaturaEd25519'] as String), isNotEmpty);

      final verificado = await AssinaturaRedeService.verificarPayload(assinado);
      expect(verificado, isTrue);
    });

    test('verificarPayload rejeita payload adulterado após assinatura',
        () async {
      final payloadOriginal = <String, dynamic>{
        'tipo': 'timeline_publicacao',
        'publicacao': {
          'id': 'pub_456',
          'autorCpf': cpfAlice,
          'texto': 'Texto original',
        },
      };

      final assinado = await AssinaturaRedeService.assinarPayload(
        payloadOriginal,
        cpfAlice,
      );

      // Adultera o conteúdo da publicação mantendo assinatura e assinante.
      final adulterado = Map<String, dynamic>.from(assinado);
      adulterado['publicacao'] = {
        'id': 'pub_456',
        'autorCpf': cpfAlice,
        'texto': 'Texto adulterado por atacante',
      };

      final verificado =
          await AssinaturaRedeService.verificarPayload(adulterado);
      expect(verificado, isFalse);
    });

    test(
        'verificarPayload bloqueia spoofing quando autorCpf diverge de assinanteCpf',
        () async {
      // Atacante (Alice) assina com sua própria chave privada um evento
      // tentando se passar por Bob no campo publicacao.autorCpf.
      final payloadForjado = <String, dynamic>{
        'tipo': 'timeline_publicacao',
        'publicacao': {
          'id': 'pub_spoof',
          'autorCpf': cpfBob,
          'texto': 'Tentativa de falsificação de autor',
        },
      };

      final assinadoPorAlice = await AssinaturaRedeService.assinarPayload(
        payloadForjado,
        cpfAlice,
      );

      expect(assinadoPorAlice['assinanteCpf'], equals(cpfAlice));

      final verificado =
          await AssinaturaRedeService.verificarPayload(assinadoPorAlice);
      expect(verificado, isFalse);
    });
  });
}
