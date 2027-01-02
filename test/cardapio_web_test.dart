import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dirTemp;
  late PdvProvider pdvProvider;
  late ServidorRedeLocal servidor;
  late int porta;
  const lojaId = 'loja_web_test_1';

  setUpAll(() async {
    HttpOverrides.global = null;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});

    dirTemp = await Directory.systemTemp.createTemp('nous_cardapio_web_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => dirTemp.path,
    );
    await BancoDadosService.db;

    pdvProvider = PdvProvider();
    final loja = Loja(
      id: lojaId,
      cpfDonoOriginal: '11122233344',
      nome: 'Providence Teste',
      cnpj: '12345678000199',
      telefone: '17992744279',
      endereco: 'Rua Domingos de Marchi',
      numero: '172',
      email: 'providence@nous.local',
      categorias: 'Restaurante',
      tags: 'marmitas',
      aberta: true,
      categoriasLoja: const [
        CategoriaLoja(
          id: 'cat_1',
          nome: 'Marmitas',
          itemIds: ['item_marmita'],
        ),
        CategoriaLoja(
          id: 'cat_p',
          nome: 'Marmita P',
          preco: '18,00',
          itemIds: ['item_frango'],
        ),
      ],
      itensLoja: const [
        ItemLoja(
          id: 'item_marmita',
          nome: 'Marmita G',
          preco: '25,00',
          ativo: true,
        ),
        ItemLoja(
          id: 'item_frango',
          nome: 'Frango Grelhado',
          preco: '2,00',
          ativo: true,
        ),
      ],
    );

    await LojasService.salvarLojaIndividual(loja);
    await pdvProvider.adicionarOuAtualizarLoja(loja);

    servidor = ServidorRedeLocal();
    final iniciou = await servidor.iniciar(
      loja: loja,
      pdv: pdvProvider,
      portaInicial: 19095,
    );
    expect(iniciou, isTrue);
    porta = servidor.porta;
  });

  tearDownAll(() async {
    await servidor.parar();
    try {
      if (await dirTemp.exists()) {
        await dirTemp.delete(recursive: true);
      }
    } catch (_) {}
  });

  test('GET /cardapio retorna HTML e GET /api/web/catalogo retorna dados públicos', () async {
    final client = HttpClient();
    try {
      final reqHtml = await client.getUrl(Uri.parse('http://127.0.0.1:$porta/cardapio'));
      final respHtml = await reqHtml.close();
      expect(respHtml.statusCode, HttpStatus.ok);
      final html = await utf8.decodeStream(respHtml);
      expect(html, contains('<span>Comanda</span>'));
      expect(html, contains('Pesquisar itens no catálogo...'));
      expect(html, contains('nousstudios.com.br'));
      expect(html, contains('Destaques'));
      expect(html, contains('Repetir pedido'));
      expect(html, contains('id="cliEmail"'));
      expect(html, contains('id="boxConfirmarAtualizacaoDados"'));
      expect(html, contains('id="boxTelefonesSalvos"'));

      final reqCatHtml = await client.getUrl(Uri.parse('http://127.0.0.1:$porta/catalogo'));
      final respCatHtml = await reqCatHtml.close();
      expect(respCatHtml.statusCode, HttpStatus.ok);
      await respCatHtml.drain();

      final reqCat = await client.getUrl(Uri.parse('http://127.0.0.1:$porta/api/web/catalogo'));
      final respCat = await reqCat.close();
      expect(respCat.statusCode, HttpStatus.ok);
      final json = jsonDecode(await utf8.decodeStream(respCat)) as Map<String, dynamic>;
      expect(json['sucesso'], isTrue);
      expect((json['itens'] as List).length, 2);
      final itemFrango = (json['itens'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((e) => e['id'] == 'item_frango');
      expect(itemFrango['preco'], 2.0);
      expect(itemFrango['precoCategoria'], 18.0);
      expect(json.containsKey('pedidosLoja'), isFalse);
    } finally {
      client.close(force: true);
    }
  });

  test('POST /api/web/pedido cria pedido em Novos, recalcula valor e cadastra cliente', () async {
    final client = HttpClient();
    try {
      final req = await client.postUrl(Uri.parse('http://127.0.0.1:$porta/api/web/pedido'));
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({
        'cliente': {
          'nome': 'João da Silva',
          'cpf': '52998224725',
          'telefone': '(17) 99999-1234',
          'tipoEntrega': 'entrega',
          'endereco': 'Rua das Flores, 100',
          'cep': '15000-000',
        },
        'formaPagamento': 'Pix',
        'comentario': 'Sem cebola',
        'itens': [
          {
            'itemId': 'item_marmita',
            'quantidade': 2,
            'comentario': 'Caprichar no feijão',
            'opcoesIds': <String>[],
          },
        ],
      }));

      final resp = await req.close();
      expect(resp.statusCode, HttpStatus.ok);
      final body = jsonDecode(await utf8.decodeStream(resp)) as Map<String, dynamic>;
      expect(body['sucesso'], isTrue);
      expect(body['valor'], 50.0);

      final lojaAtual = pdvProvider.buscarPorId(lojaId)!;
      expect(lojaAtual.pedidosLoja.length, 1);
      expect(lojaAtual.pedidosLoja.first.status, StatusPedido.novo);
      expect(lojaAtual.pedidosLoja.first.valor, 50.0);
      expect(lojaAtual.clientesLoja.length, 1);
      expect(lojaAtual.clientesLoja.first.nome, 'João da Silva');
      expect(lojaAtual.clientesLoja.first.endereco, 'Rua das Flores, 100');
      expect(lojaAtual.clientesLoja.first.descricao, contains('15000-000'));

      // Segundo pedido do mesmo CPF com confirmação e endereço novo acrescenta sem sobrescrever o principal.
      final req2 = await client.postUrl(Uri.parse('http://127.0.0.1:$porta/api/web/pedido'));
      req2.headers.contentType = ContentType.json;
      req2.write(jsonEncode({
        'cliente': {
          'nome': 'João da Silva',
          'cpf': '52998224725',
          'telefone': '(17) 99999-1234',
          'confirmacaoUltimosDigitos': '1234',
          'tipoEntrega': 'entrega',
          'endereco': 'Avenida Brasil, 250 (Sala 4)',
          'enderecoBase': 'Avenida Brasil',
          'numero': '250',
          'complemento': 'Sala 4',
          'cep': '15010-000',
        },
        'formaPagamento': 'Pix',
        'itens': [
          {
            'itemId': 'item_marmita',
            'quantidade': 1,
            'opcoesIds': <String>[],
          },
        ],
      }));
      final resp2 = await req2.close();
      expect(resp2.statusCode, HttpStatus.ok);
      await resp2.drain();

      final lojaDepois = pdvProvider.buscarPorId(lojaId)!;
      expect(lojaDepois.clientesLoja.length, 1);
      final cli = lojaDepois.clientesLoja.first;
      expect(cli.endereco, 'Rua das Flores, 100');
      expect(cli.enderecosAdicionais.length, 1);
      expect(cli.enderecosAdicionais.first.endereco, 'Avenida Brasil');
      expect(cli.enderecosAdicionais.first.numero, '250');

      // Sem os 4 últimos dígitos, /api/web/cliente-por-cpf NÃO vaza PII nem endereços.
      final reqBusca = await client.postUrl(Uri.parse('http://127.0.0.1:$porta/api/web/cliente-por-cpf'));
      reqBusca.headers.contentType = ContentType.json;
      reqBusca.write(jsonEncode({'cpf': '529.982.247-25'}));
      final respBusca = await reqBusca.close();
      expect(respBusca.statusCode, HttpStatus.ok);
      final buscaBody = jsonDecode(await utf8.decodeStream(respBusca)) as Map<String, dynamic>;
      expect(buscaBody['encontrado'], isTrue);
      expect(buscaBody['requerConfirmacao'], isTrue);
      expect(buscaBody.containsKey('enderecos'), isFalse);
      expect(buscaBody.containsKey('telefone'), isFalse);

      // Com os 4 últimos dígitos corretos do telefone da loja, retorna o autopreenchimento.
      final reqBuscaOk = await client.postUrl(Uri.parse('http://127.0.0.1:$porta/api/web/cliente-por-cpf'));
      reqBuscaOk.headers.contentType = ContentType.json;
      reqBuscaOk.write(jsonEncode({
        'cpf': '529.982.247-25',
        'confirmacaoUltimosDigitos': '1234',
      }));
      final respBuscaOk = await reqBuscaOk.close();
      expect(respBuscaOk.statusCode, HttpStatus.ok);
      final buscaOkBody = jsonDecode(await utf8.decodeStream(respBuscaOk)) as Map<String, dynamic>;
      expect(buscaOkBody['encontrado'], isTrue);
      expect(buscaOkBody['requerConfirmacao'], isFalse);
      expect((buscaOkBody['enderecos'] as List<dynamic>).length, 2);
      expect(lojaDepois.pedidosLoja.first.enderecoEntrega, contains('Avenida Brasil'));

      // Terceiro pedido com nome/telefone diferentes SEM confirmação:
      // preserva dados principais e NÃO injeta telefone/e-mail na ficha existente.
      final req3 = await client.postUrl(Uri.parse('http://127.0.0.1:$porta/api/web/pedido'));
      req3.headers.contentType = ContentType.json;
      req3.write(jsonEncode({
        'cliente': {
          'nome': 'Outro Nome Sem Confirmar',
          'cpf': '52998224725',
          'telefone': '(17) 97777-4321',
          'email': 'extra@joao.com',
          'tipoEntrega': 'retirada',
        },
        'formaPagamento': 'Pix',
        'itens': [
          {
            'itemId': 'item_marmita',
            'quantidade': 1,
            'opcoesIds': <String>[],
          },
        ],
      }));
      final resp3 = await req3.close();
      expect(resp3.statusCode, HttpStatus.ok);
      await resp3.drain();

      final cliProtegido = pdvProvider.buscarPorId(lojaId)!.clientesLoja.first;
      expect(cliProtegido.nome, 'João da Silva');
      expect(cliProtegido.telefone, '(17) 99999-1234');
      expect(cliProtegido.telefonesAdicionais, isNot(contains('(17) 97777-4321')));
      expect(cliProtegido.todosEmails, isNot(contains('extra@joao.com')));

      // Endpoint /api/web/ultimo-pedido exige os 4 últimos dígitos do telefone.
      final reqUltNegado = await client.postUrl(Uri.parse('http://127.0.0.1:$porta/api/web/ultimo-pedido'));
      reqUltNegado.headers.contentType = ContentType.json;
      reqUltNegado.write(jsonEncode({'cpf': '52998224725', 'ultimos4Digitos': '0000'}));
      final respUltNegado = await reqUltNegado.close();
      expect(respUltNegado.statusCode, HttpStatus.forbidden);
      await respUltNegado.drain();

      final reqUltOk = await client.postUrl(Uri.parse('http://127.0.0.1:$porta/api/web/ultimo-pedido'));
      reqUltOk.headers.contentType = ContentType.json;
      reqUltOk.write(jsonEncode({'cpf': '52998224725', 'ultimos4Digitos': '1234'}));
      final respUltOk = await reqUltOk.close();
      expect(respUltOk.statusCode, HttpStatus.ok);
      final ultBody = jsonDecode(await utf8.decodeStream(respUltOk)) as Map<String, dynamic>;
      expect(ultBody['encontrado'], isTrue);
      expect(ultBody['pedido'], isNotNull);

      // Com confirmação dos 4 dígitos, permite atualizar nome e telefone principais.
      final req4 = await client.postUrl(Uri.parse('http://127.0.0.1:$porta/api/web/pedido'));
      req4.headers.contentType = ContentType.json;
      req4.write(jsonEncode({
        'cliente': {
          'nome': 'João Silva Atualizado',
          'cpf': '52998224725',
          'telefone': '(17) 96666-9999',
          'atualizarDadosPrincipais': true,
          'confirmacaoUltimosDigitos': '1234',
          'tipoEntrega': 'retirada',
        },
        'formaPagamento': 'Pix',
        'itens': [
          {
            'itemId': 'item_marmita',
            'quantidade': 1,
            'opcoesIds': <String>[],
          },
        ],
      }));
      final resp4 = await req4.close();
      expect(resp4.statusCode, HttpStatus.ok);
      await resp4.drain();
      final cliAtualizado = pdvProvider.buscarPorId(lojaId)!.clientesLoja.first;
      expect(cliAtualizado.nome, 'João Silva Atualizado');
      expect(cliAtualizado.telefone, '(17) 96666-9999');
    } finally {
      client.close(force: true);
    }
  });

  test('POST /api/web/pedido soma preco da categoria ao preco do item', () async {
    final client = HttpClient();
    try {
      final req = await client.postUrl(Uri.parse('http://127.0.0.1:$porta/api/web/pedido'));
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({
        'cliente': {
          'nome': 'Maria Souza',
          'cpf': '11144477735',
          'telefone': '(17) 98888-1111',
          'tipoEntrega': 'retirada',
        },
        'formaPagamento': 'Pix',
        'itens': [
          {
            'itemId': 'item_frango',
            'categoriaId': 'cat_p',
            'quantidade': 1,
            'opcoesIds': <String>[],
          },
        ],
      }));

      final resp = await req.close();
      expect(resp.statusCode, HttpStatus.ok);
      final body = jsonDecode(await utf8.decodeStream(resp)) as Map<String, dynamic>;
      expect(body['sucesso'], isTrue);
      expect(body['valor'], 20.0);
    } finally {
      client.close(force: true);
    }
  });

  test('POST /api/web/pedido rejeita CPF ausente ou invalido com 400', () async {
    final client = HttpClient();
    try {
      final req = await client.postUrl(Uri.parse('http://127.0.0.1:$porta/api/web/pedido'));
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({
        'cliente': {
          'nome': 'Cliente Sem CPF',
          'cpf': '12345678900',
          'telefone': '(17) 98888-1111',
          'tipoEntrega': 'retirada',
        },
        'formaPagamento': 'Pix',
        'itens': [
          {
            'itemId': 'item_frango',
            'categoriaId': 'cat_p',
            'quantidade': 1,
            'opcoesIds': <String>[],
          },
        ],
      }));

      final resp = await req.close();
      expect(resp.statusCode, HttpStatus.badRequest);
      final body = jsonDecode(await utf8.decodeStream(resp)) as Map<String, dynamic>;
      expect(body['sucesso'], isFalse);
      expect(body['mensagem'], contains('CPF'));
    } finally {
      client.close(force: true);
    }
  });
}
