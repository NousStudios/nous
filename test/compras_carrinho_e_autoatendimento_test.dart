import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/chat/services/chat_autoatendimento_service.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/compras/services/carrinho_compras_service.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/compras_usuario_service.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  const cpfComprador = '52998224725';
  const cpfDono = '11122233344';
  const lojaId = 'loja_compras_teste_1';

  Loja criarLojaTeste() {
    return Loja(
      id: lojaId,
      cpfDonoOriginal: cpfDono,
      nome: 'Cantina do Bairro',
      cnpj: '12345678000190',
      telefone: '11999990000',
      endereco: 'Rua das Flores',
      numero: '42',
      email: 'cantina@nous.local',
      categorias: 'Lanches',
      tags: 'lanches',
      itensLoja: const [
        ItemLoja(
          id: 'item_lanche',
          nome: 'X-Burger Artesanal',
          preco: '22,50',
          descricao: 'Pão brioche e blend 160g',
          variantes: [
            VarianteItem(nome: 'Duplo', preco: '31,00'),
          ],
        ),
        ItemLoja(
          id: 'item_suco',
          nome: 'Suco Natural',
          preco: '9,00',
        ),
      ],
      categoriasLoja: const [
        CategoriaLoja(
          id: 'cat_lanches',
          nome: 'Lanches',
          itemIds: ['item_lanche'],
        ),
      ],
      membros: [
        MembroLoja(
          cpf: cpfDono,
          nome: 'Dono Cantina',
          papel: PapelMembro.dono,
          desde: DateTime(2026, 1, 1),
        ),
      ],
    );
  }

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('nous_compras_test_');
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
    await BancoDadosService.db;
  });

  setUp(() async {
    CarrinhoComprasService.totalItensNoCarrinho.value = 0;
    CarrinhoComprasService.ultimoItemAdicionado.value = null;
  });

  tearDownAll(() async {
    try {
      await (await BancoDadosService.db).close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('CarrinhoComprasService e ComprasUsuarioService', () {
    test('parsePreco interpreta formatos brasileiros, americanos e strings vazias', () {
      expect(CarrinhoComprasService.parsePreco('R\$ 1.250,90'), 1250.90);
      expect(CarrinhoComprasService.parsePreco('22,50'), 22.50);
      expect(CarrinhoComprasService.parsePreco('31.00'), 31.00);
      expect(CarrinhoComprasService.parsePreco(''), 0.0);
    });

    test('adiciona produtos, agrupa idênticos, separa variantes/adicionais e persiste no SQLite', () async {
      final loja = criarLojaTeste();
      await LojasService.salvar(cpfDono, [loja]);

      final pdv = PdvProvider();
      await pdv.entrarComCpf(cpfDono);

      final lanche = loja.itensLoja.first;
      final suco = loja.itensLoja.last;
      final adicionalQueijo = const AcompanhamentoEscolhido(
        itemId: 'adic_queijo',
        nomeItem: 'Queijo Extra',
        precoItem: 4.50,
        quantidadePorUnidade: 1,
      );

      final ok1 = await CarrinhoComprasService.adicionarProduto(
        pdv: pdv,
        loja: loja,
        item: lanche,
        variante: lanche.variantes.first,
        acompanhamentos: [adicionalQueijo],
        quantidade: 1,
      );
      expect(ok1, isTrue);

      // Mesmo item + mesma variante + mesmos adicionais => deve somar quantidade
      final ok2 = await CarrinhoComprasService.adicionarProduto(
        pdv: pdv,
        loja: loja,
        item: lanche,
        variante: lanche.variantes.first,
        acompanhamentos: [adicionalQueijo],
        quantidade: 2,
      );
      expect(ok2, isTrue);

      // Mesmo item sem variante => linha separada
      final ok3 = await CarrinhoComprasService.adicionarProduto(
        pdv: pdv,
        loja: loja,
        item: lanche,
        quantidade: 1,
      );
      expect(ok3, isTrue);

      await CarrinhoComprasService.adicionarProduto(
        pdv: pdv,
        loja: loja,
        item: suco,
        quantidade: 2,
      );

      expect(CarrinhoComprasService.totalItensNoCarrinho.value, 6);
      expect(CarrinhoComprasService.ultimoItemAdicionado.value?.nomeItem, 'Suco Natural');

      // Simula reabertura do app com novo PdvProvider
      final pdvNovo = PdvProvider();
      await pdvNovo.entrarComCpf(cpfDono);

      final carrinhos = await ComprasUsuarioService.carregarCarrinhosPendentes(pdvNovo);
      expect(carrinhos, hasLength(1));
      final carrinho = carrinhos.first;
      expect(carrinho.quantidadeTotal, 6);
      // 3 * (31.00 + 4.50) + 1 * 22.50 + 2 * 9.00 = 106.50 + 22.50 + 18.00 = 147.00
      expect(carrinho.total, closeTo(147.00, 0.001));

      // Atualiza quantidade para 0 e valida remoção
      await CarrinhoComprasService.atualizarQuantidadeItem(
        pdv: pdvNovo,
        lojaId: lojaId,
        itemId: 'item_suco',
        varianteNome: '',
        novaQuantidade: 0,
      );
      final aposRemocao = await ComprasUsuarioService.carregarCarrinhosPendentes(pdvNovo);
      expect(aposRemocao.first.quantidadeTotal, 4);

      await CarrinhoComprasService.limparCarrinhoLoja(pdv: pdvNovo, lojaId: lojaId);
      final aposLimpar = await ComprasUsuarioService.carregarCarrinhosPendentes(pdvNovo);
      expect(aposLimpar, isEmpty);
      expect(CarrinhoComprasService.totalItensNoCarrinho.value, 0);

      pdv.dispose();
      pdvNovo.dispose();
    });
  });

  group('Checkout de Autoatendimento via Vitrine/Chat', () {
    testWidgets('finaliza carrinho criando PedidoLoja sequencial, ficha de cliente e comanda no chat', (tester) async {
      late PdvProvider pdv;
      late AuthProvider auth;
      final itensCarrinho = [
        const ItemVendido(
          itemId: 'item_lanche',
          nomeItem: 'X-Burger Artesanal',
          varianteNome: 'Duplo',
          precoItem: 31.00,
          quantidade: 2,
          observacao: 'Sem cebola',
        ),
      ];

      await tester.runAsync(() async {
        final loja = criarLojaTeste();
        await LojasService.salvar(cpfDono, [loja]);

        pdv = PdvProvider();
        await pdv.entrarComCpf(cpfDono);
        auth = AuthProvider();
        await auth.carregarCacheContas();
        auth.updateCpf(cpfComprador);
        await auth.associarConta(
          nome: 'Cliente Comprador',
          dataNascimento: '1990-05-15',
        );
        await ComprasUsuarioService.salvarCarrinhoPendente(lojaId, itensCarrinho);
      });

      late BuildContext capturedContext;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<PdvProvider>.value(value: pdv),
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (ctx) {
                capturedContext = ctx;
                return const Scaffold(body: SizedBox.shrink());
              },
            ),
          ),
        ),
      );

      final pedido = await tester.runAsync(() async {
        final p = await ChatAutoatendimentoService.enviarPedidoAutoatendimento(
          context: capturedContext,
          lojaId: lojaId,
          carrinho: itensCarrinho,
          observacaoGeral: 'Troco para R\$ 100,00',
          formaPagamento: 'Dinheiro',
        );
        await ComprasUsuarioService.salvarCarrinhoPendente(lojaId, const []);
        return p;
      });

      expect(pedido, isNotNull);
      expect(pedido!.numero, 1);
      expect(pedido.valor, closeTo(62.00, 0.001));
      expect(pedido.status, StatusPedido.novo);
      expect(pedido.quitado, isFalse);
      expect(pedido.valorPago, 0.0);
      expect(pedido.formaPagamento, 'Dinheiro');

      final lojaAtualizada = pdv.buscarPorId(lojaId)!;
      expect(lojaAtualizada.pedidosLoja.any((p) => p.id == pedido.id), isTrue);
      expect(
        lojaAtualizada.clientesLoja.any(
          (c) => ChatService.normalizarCpf(c.cnpj) == cpfComprador,
        ),
        isTrue,
      );

      final carrinhosRestantes = await tester.runAsync(
        () => ComprasUsuarioService.carregarCarrinhosPendentes(pdv),
      );
      expect(carrinhosRestantes, isEmpty);

      pdv.dispose();
      auth.dispose();
    });
  });
}
