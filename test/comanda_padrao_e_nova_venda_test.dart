import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/modelos_nova_venda.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/relatorios/pdf_formatacao_util.dart';
import 'package:nous/src/features/pdv/views/widgets/comanda_pedido.dart';
import 'package:nous/src/features/pdv/views/widgets/nova_venda/bloco_produtos_nova_venda_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/nova_venda/cliente_seletor_nova_venda_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/nova_venda/comanda_resumo_nova_venda_widget.dart';

void main() {
  const theme = AppTheme();

  Cliente criarClienteCompleto() {
    return Cliente(
      id: 'cli-1',
      nome: 'Maria das Graças Silva Pereira de Alcântara',
      cnpj: '12.345.678/0001-99',
      telefone: '(11) 98888-7777',
      endereco: 'Rua das Flores Muito Longas do Centro Histórico',
      numero: '1234',
      email: 'maria.alcantara@exemplo.com.br',
      redesSociais: '@maria_alcantara_oficial',
      descricao: 'Entregar no portão lateral azul após tocar interfone',
    );
  }

  PedidoLoja criarPedidoExemplo() {
    return PedidoLoja(
      id: 'ped-7',
      numero: 7,
      dataHora: DateTime(2026, 12, 10, 14, 30),
      clienteId: 'cli-1',
      clienteNome: 'Maria das Graças Silva Pereira de Alcântara',
      produtoNome: 'X-Tudo Artesanal Especial da Casa com Bacon Extra',
      itens: [
        ItemVendido(
          itemId: 'it-1',
          nomeItem: 'X-Tudo Artesanal Especial da Casa com Bacon Extra',
          foto: 'caminho/inexistente/foto.png',
          quantidade: 2,
          precoItem: 35.0,
          observacao: 'Sem cebola e maionese à parte',
          acompanhamentos: [
            AcompanhamentoEscolhido(
              itemId: 'ac-1',
              nomeItem: 'Batata Frita Média Crocante',
              quantidadePorUnidade: 1,
              precoItem: 5.0,
            ),
          ],
        ),
      ],
      valor: 90.0,
      frete: 10.0,
      formaPagamento: 'Pix',
      nomeVendedor: 'Lanchonete Popular e Cozinha Solidária do Bairro',
      cnpjVendedor: '98.765.432/0001-10',
      comentario: 'Tocar campainha duas vezes',
    );
  }

  group('Padronização de ComandaPedido', () {
    testWidgets(
        'exibe título Pedido, rodapé da loja, sem fotos e respeita todos os 7 campos do cliente',
        (tester) async {
      final config = ConfiguracoesImpressora(
        rodape: 'Obrigado pela preferência!\nVolte sempre',
        camposClienteComanda: kCamposClienteComanda,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ComandaPedido(
                theme: theme,
                pedido: criarPedidoExemplo(),
                cliente: criarClienteCompleto(),
                configuracoesImpressora: config,
                dividaCliente: 42.5,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pedido'), findsOneWidget);
      expect(find.text('Comanda'), findsNothing);
      expect(find.text('Pedido #0007'), findsOneWidget);
      expect(find.text('Obrigado pela preferência!'), findsOneWidget);
      expect(find.text('Volte sempre'), findsOneWidget);
      expect(find.text('linktr.ee/nous72'), findsNothing);
      expect(find.byType(Image), findsNothing);
      expect(find.text('Email: '), findsOneWidget);
      expect(find.text('Redes sociais: '), findsOneWidget);
      expect(find.text('Descrição: '), findsOneWidget);
      expect(find.text('Saldo devedor: '), findsOneWidget);
      expect(find.text('Obs: Sem cebola e maionese à parte'), findsOneWidget);
      expect(find.text('Obs Pedido: Tocar campainha duas vezes'), findsOneWidget);
    });

    testWidgets('omite rodapé quando configurado como vazio na loja',
        (tester) async {
      const config = ConfiguracoesImpressora(rodape: '');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ComandaPedido(
                theme: theme,
                pedido: criarPedidoExemplo(),
                configuracoesImpressora: config,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('linktr.ee/nous72'), findsNothing);
    });

    testWidgets('não estoura em tela estreita (280px) com textos longos',
        (tester) async {
      tester.view.physicalSize = const Size(280, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(8),
              child: ComandaPedido(
                theme: theme,
                pedido: criarPedidoExemplo(),
                cliente: criarClienteCompleto(),
                configuracoesImpressora: ConfiguracoesImpressora(
                  camposClienteComanda: kCamposClienteComanda,
                  tamanhoFonte: 'grande',
                ),
                dividaCliente: 120.0,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  group('Nova Venda: tempo real, foco automático e tela estreita', () {
    testWidgets(
        'move o foco para busca de itens/categorias ao selecionar um cliente',
        (tester) async {
      final clienteCtrl = TextEditingController();
      final clienteFocus = FocusNode();
      final buscaCtrl = TextEditingController();
      final buscaFocus = FocusNode();
      addTearDown(() {
        clienteCtrl.dispose();
        clienteFocus.dispose();
        buscaCtrl.dispose();
        buscaFocus.dispose();
      });

      final cliente = criarClienteCompleto();
      var clienteFocado = true;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return Column(
                  children: [
                    ClienteSeletorNovaVendaWidget(
                      theme: theme,
                      clienteController: clienteCtrl,
                      clienteFocusNode: clienteFocus,
                      clienteSelecionado: null,
                      clienteFocado: clienteFocado,
                      sugestoes: [cliente],
                      todosClientes: [cliente],
                      onClienteFocadoChanged: (v) =>
                          setState(() => clienteFocado = v),
                      onDigitarCliente: (_) {},
                      onSelecionarCliente: (c) {
                        clienteCtrl.text = c.nome;
                        setState(() => clienteFocado = false);
                      },
                      onAvancarParaProduto: () => buscaFocus.requestFocus(),
                      onNovoCliente: () {},
                      obterDadoPrioritario: (c) => c.telefone,
                      decoracaoDoBloco: const BoxDecoration(),
                      decoracaoCampo: (d) => InputDecoration(hintText: d),
                      tituloDoBloco: (t) => Text(t),
                      botaoPequeno: (r, cb) =>
                          TextButton(onPressed: cb, child: Text(r)),
                    ),
                    TextField(
                      key: const Key('campo_busca_itens'),
                      controller: buscaCtrl,
                      focusNode: buscaFocus,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );

      expect(buscaFocus.hasFocus, isFalse);
      await tester.tap(find.text(cliente.nome));
      await tester.pumpAndSettle();

      expect(buscaFocus.hasFocus, isTrue);
    });

    testWidgets(
        'atualiza observação do item em tempo real na prévia da comanda ao digitar',
        (tester) async {
      final linha = LinhaCarrinho(chave: 'it-1', itemId: 'it-1');
      final buscaCtrl = TextEditingController();
      final buscaFocus = FocusNode();
      final comandaScroll = ScrollController();
      addTearDown(() {
        linha.observacaoController.dispose();
        buscaCtrl.dispose();
        buscaFocus.dispose();
        comandaScroll.dispose();
      });

      final item = ItemLoja(
        id: 'it-1',
        nome: 'Pastel de Carne',
        preco: '12,00',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return SingleChildScrollView(
                  child: Column(
                    children: [
                      BlocoProdutosNovaVendaWidget(
                        theme: theme,
                        buscaController: buscaCtrl,
                        buscaFocusNode: buscaFocus,
                        buscaFocada: false,
                        onBuscaFocadaChanged: (_) {},
                        onSubmeterBusca: (_) {},
                        onAbrirNovoProduto: () {},
                        categoriasEncontradas: const [],
                        itensEncontrados: const [],
                        todasCategorias: const [],
                        todosItens: [item],
                        carrinho: [linha],
                        saldoDoItem: (_) => 10,
                        nomeExibicaoLinha: (_) => item.nome,
                        precoBaseUnitarioDaLinha: (_) => 12.0,
                        subtotalBaseDaLinha: (l) => 12.0 * l.quantidade,
                        resumoAcompanhamentos: (_) => '',
                        gruposDaCategoria: (_) => const [],
                        buscarItem: (_) => item,
                        onSelecionarCategoriaNaBusca: (_) {},
                        onSelecionarItemNaBusca: (_) {},
                        onAlterarQuantidade: (_, _) {},
                        onEditarAcompanhamentos: (_) {},
                        onObservacaoAlterada: () => setState(() {}),
                        decoracaoDoBloco: const BoxDecoration(),
                        decoracaoCampo: (d) => InputDecoration(hintText: d),
                        tituloDoBloco: (t) => Text(t),
                        botaoPequeno: (r, cb) =>
                            TextButton(onPressed: cb, child: Text(r)),
                        valorComVirgula: (v) =>
                            v.toStringAsFixed(2).replaceAll('.', ','),
                        precoComoNumero: (_) => 12.0,
                      ),
                      ComandaResumoNovaVendaWidget(
                        theme: theme,
                        scrollController: comandaScroll,
                        larguraComanda: 320,
                        nomeVendedor: 'Pastelaria Central',
                        cnpjVendedor: '00.000.000/0001-00',
                        proximoNumero: 12,
                        dataHoraFormatada: '10/12/2026 15:00',
                        nomeClienteDigitado: 'João',
                        clienteSelecionado: null,
                        deveMostrarCampoCliente: (_) => true,
                        carrinho: [linha],
                        nomeExibicaoLinha: (_) => item.nome,
                        subtotalBaseLinha: (l) => 12.0 * l.quantidade,
                        buscarItem: (_) => item,
                        precoComoNumero: (_) => 12.0,
                        valorComVirgula: (v) =>
                            v.toStringAsFixed(2).replaceAll('.', ','),
                        subtotalDosItens: 12.0,
                        frete: 0,
                        desconto: 0,
                        rotuloDesconto: 'Desconto',
                        acrescimo: 0,
                        rotuloAcrescimo: 'Acréscimo',
                        total: 12.0,
                        pagamentos: const [],
                        troco: 0,
                        configuracoesImpressora:
                            const ConfiguracoesImpressora(rodape: 'Rodapé Teste'),
                        decoracaoDoBloco: const BoxDecoration(),
                        tituloDoBloco: (t) => Text(t),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );

      expect(find.text('Obs: Sem cebola'), findsNothing);
      expect(find.text('Rodapé Teste'), findsOneWidget);
      expect(find.text('Pedido'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Observação do item'),
        'Sem cebola',
      );
      await tester.pump();

      expect(find.text('Obs: Sem cebola'), findsOneWidget);
    });

    testWidgets(
        'ComandaResumoNovaVendaWidget não estoura em tela estreita (280px)',
        (tester) async {
      tester.view.physicalSize = const Size(280, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final erros = <FlutterErrorDetails>[];
      final oldOnError = FlutterError.onError;
      FlutterError.onError = (details) => erros.add(details);
      addTearDown(() => FlutterError.onError = oldOnError);

      final comandaScroll = ScrollController();
      final linha = LinhaCarrinho(chave: 'it-1', itemId: 'it-1');
      linha.observacaoController.text =
          'Observação muito longa para testar quebra de linha em tela estreita';
      addTearDown(() {
        comandaScroll.dispose();
        linha.observacaoController.dispose();
      });

      final item = ItemLoja(
        id: 'it-1',
        nome: 'Combo Gigante Especial da Casa com Refrigerante 2L',
        preco: '55,90',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(8),
              child: ComandaResumoNovaVendaWidget(
                theme: theme,
                scrollController: comandaScroll,
                larguraComanda: 320,
                nomeVendedor:
                    'Restaurante e Lanchonete Popular Nome Muito Extenso',
                cnpjVendedor: '12.345.678/0001-99',
                proximoNumero: 99,
                dataHoraFormatada: '10/12/2026 15:00',
                nomeClienteDigitado:
                    'Maria das Graças Silva Pereira de Alcântara',
                clienteSelecionado: criarClienteCompleto(),
                deveMostrarCampoCliente: (_) => true,
                carrinho: [linha],
                nomeExibicaoLinha: (_) => item.nome,
                subtotalBaseLinha: (_) => 55.90,
                buscarItem: (_) => item,
                precoComoNumero: (_) => 55.90,
                valorComVirgula: (v) =>
                    v.toStringAsFixed(2).replaceAll('.', ','),
                subtotalDosItens: 55.90,
                frete: 10.0,
                desconto: 0,
                rotuloDesconto: 'Desconto',
                acrescimo: 0,
                rotuloAcrescimo: 'Acréscimo',
                total: 65.90,
                pagamentos: const [],
                troco: 0,
                configuracoesImpressora: const ConfiguracoesImpressora(
                  tamanhoFonte: 'grande',
                  rodape: 'Rodapé personalizado',
                ),
                dividaCliente: 30.0,
                decoracaoDoBloco: const BoxDecoration(),
                tituloDoBloco: (t) => Text(t),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(erros, isEmpty);
      expect(tester.takeException(), isNull);
    });
  });

  group('PdfFormatacaoUtil.dadosDoCliente', () {
    test('inclui todos os 7 campos configurados incluindo email, redes e descrição',
        () {
      final linhas = PdfFormatacaoUtil.dadosDoCliente(
        criarClienteCompleto(),
        kCamposClienteComanda,
        dividaCliente: 75.0,
      );

      final chaves = linhas.map((e) => e.key).toList();
      expect(chaves, containsAll([
        'CNPJ',
        'Telefone',
        'Endereço',
        'Email',
        'Redes sociais',
        'Descrição',
        'Saldo devedor',
      ]));
    });
  });
}
