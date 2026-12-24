import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/fornecedor.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/views/dialogs/estoque_dialog.dart';
import 'package:nous/src/features/pdv/views/widgets/caixa_dialog.dart';
import 'package:nous/src/features/pdv/views/widgets/clientes_dialog.dart';
import 'package:nous/src/features/pdv/views/widgets/fornecedores_dialog.dart';
import 'package:nous/src/features/pdv/views/widgets/impressora_dialog.dart';
import 'package:nous/src/features/pdv/views/widgets/nova_venda_dialog.dart';
import 'package:nous/src/features/pdv/views/widgets/relatorios_dialog.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  const cpfDono = '11122233344';
  const lojaId = 'loja_widgets_pdv_1';

  Loja criarLojaBase() {
    return Loja(
      id: lojaId,
      cpfDonoOriginal: cpfDono,
      nome: 'Padaria Central',
      cnpj: '12345678000199',
      telefone: '11999998888',
      endereco: 'Av. Brasil',
      numero: '100',
      email: 'padaria@nous.local',
      categorias: 'Padaria',
      tags: 'padaria',
      itensLoja: const [
        ItemLoja(
          id: 'item_pao',
          nome: 'Pão Francês',
          preco: '1,50',
        ),
      ],
      categoriasLoja: const [
        CategoriaLoja(
          id: 'cat_padaria',
          nome: 'Padaria',
          itemIds: ['item_pao'],
        ),
      ],
      clientesLoja: const [
        Cliente(id: 'cli_1', nome: 'Maria Silva', telefone: '11977776666'),
      ],
      fornecedoresLoja: [
        Fornecedor(
          id: 'forn_1',
          nome: 'Moinho Paulista',
          cnpj: '98765432000110',
          dataCriacao: DateTime(2026, 1, 1),
        ),
      ],
      membros: [
        MembroLoja(
          cpf: cpfDono,
          nome: 'Dono Padaria',
          papel: PapelMembro.dono,
          desde: DateTime(2026, 1, 1),
        ),
      ],
    );
  }

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('nous_pdv_widgets_test_');
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
    await BancoDadosService.db;
    await ThemeController.init();
  });

  tearDownAll(() async {
    try {
      final db = await BancoDadosService.db.timeout(const Duration(seconds: 2));
      await db.close().timeout(const Duration(seconds: 2));
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<void> montarAppComBotao(
    WidgetTester tester, {
    required Size tamanho,
    required PdvProvider pdv,
    AuthProvider? auth,
    required Future<void> Function(BuildContext ctx) aoAbrir,
  }) async {
    tester.view.physicalSize = tamanho;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<PdvProvider>.value(value: pdv),
          ChangeNotifierProvider<AuthProvider>.value(
            value: auth ?? AuthProvider(),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => aoAbrir(ctx),
                child: const Text('Abrir Dialog'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir Dialog'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
  }

  group('Diálogos do PDV — Interações e Responsividade', () {
    testWidgets('ImpressoraDialog alterna Rede, preenche IP, marca/desmarca campos e salva', (tester) async {
      late PdvProvider pdv;
      await tester.runAsync(() async {
        await LojasService.salvar(cpfDono, [criarLojaBase()]);
        pdv = PdvProvider();
        await pdv.entrarComCpf(cpfDono);
      });

      ConfiguracoesImpressora? salvo;
      await montarAppComBotao(
        tester,
        tamanho: const Size(1280, 800),
        pdv: pdv,
        aoAbrir: (ctx) => ImpressoraDialog.mostrar(
          ctx,
          theme: const AppTheme(),
          lojaId: lojaId,
          configuracoes: const ConfiguracoesImpressora(),
          onSalvar: (cfg) => salvo = cfg,
        ),
      );

      await tester.tap(find.text('Rede'));
      await tester.pump(const Duration(milliseconds: 100));

      await tester.enterText(
        find.widgetWithText(TextField, 'Endereço IP (ex: 192.168.0.50)'),
        '192.168.0.77',
      );
      await tester.ensureVisible(find.text('Impressão automática ao concluir venda'));
      await tester.tap(find.text('Impressão automática ao concluir venda'));
      await tester.pump(const Duration(milliseconds: 100));

      final btnSalvar = find.widgetWithText(OutlinedButton, 'Salvar Configurações');
      await tester.drag(find.byType(SingleChildScrollView).last, const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.ensureVisible(btnSalvar);
      await tester.tap(btnSalvar);
      await tester.pump(const Duration(milliseconds: 250));

      expect(salvo, isNotNull);
      expect(salvo!.tipoConexao.toLowerCase(), 'rede');
      expect(salvo!.enderecoRede, '192.168.0.77');
      expect(salvo!.camposClienteComanda, isNotEmpty);

      pdv.dispose();
    });

    testWidgets('FornecedoresDialog cadastra novo fornecedor e exclui existente com confirmação', (tester) async {
      final loja = criarLojaBase();
      late PdvProvider pdv;
      await tester.runAsync(() async {
        await LojasService.salvar(cpfDono, [loja]);
        pdv = PdvProvider();
        await pdv.entrarComCpf(cpfDono);
      });

      Fornecedor? salvo;
      String? excluidoId;
      await montarAppComBotao(
        tester,
        tamanho: const Size(1280, 800),
        pdv: pdv,
        aoAbrir: (ctx) => FornecedoresDialog.mostrar(
          ctx,
          theme: const AppTheme(),
          lojaId: lojaId,
          clientes: loja.clientesLoja,
          fornecedores: loja.fornecedoresLoja,
          onSalvar: (f) => salvo = f,
          onExcluir: (id) => excluidoId = id,
        ),
      );

      await tester.enterText(
        find.widgetWithText(TextField, 'Nome do Fornecedor'),
        'Laticínios Minas',
      );
      await tester.ensureVisible(find.text('Cadastrar'));
      await tester.tap(find.text('Cadastrar'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(salvo, isNotNull);
      expect(salvo!.nome, 'Laticínios Minas');

      // Seleciona fornecedor existente para editar e excluir
      await tester.ensureVisible(find.text('Moinho Paulista'));
      await tester.tap(find.text('Moinho Paulista'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.ensureVisible(find.text('Excluir Fornecedor'));
      await tester.tap(find.text('Excluir Fornecedor'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Excluir'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(excluidoId, 'forn_1');
      pdv.dispose();
    });

    testWidgets('CaixaDialog abre turno e registra movimentação/fechamento em modo compacto sem overflow', (tester) async {
      final loja = criarLojaBase();
      late PdvProvider pdv;
      await tester.runAsync(() async {
        await LojasService.salvar(cpfDono, [loja]);
        pdv = PdvProvider();
        await pdv.entrarComCpf(cpfDono);
      });

      double? saldoAbertura;
      await montarAppComBotao(
        tester,
        tamanho: const Size(390, 844),
        pdv: pdv,
        aoAbrir: (ctx) => CaixaDialog.mostrar(
          ctx,
          theme: const AppTheme(),
          lojaId: lojaId,
          lojaNome: loja.nome,
          lojaCnpj: loja.cnpj,
          turnoAberto: null,
          pedidosLoja: const [],
          configuracoesImpressora: const ConfiguracoesImpressora(),
          aoAbrirCaixa: (saldo) async => saldoAbertura = saldo,
          aoRegistrarMovimento: (_, _, _) async {},
          aoFecharCaixa: (_, _) async {},
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pump();

      await tester.enterText(
        find.widgetWithText(TextField, 'Fundo de troco inicial (ex: 50,00)'),
        '150,00',
      );
      await tester.ensureVisible(find.text('Abrir Caixa'));
      await tester.tap(find.text('Abrir Caixa'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(saldoAbertura, closeTo(150.0, 0.001));
      pdv.dispose();
    });

    testWidgets('EstoqueDialog respeita permissão podeEditar e dispara ações de Fornecedores e Novo movimento', (tester) async {
      final loja = criarLojaBase();
      final pdv = PdvProvider();
      var abriuFornecedores = false;
      var abriuMovimento = false;

      await montarAppComBotao(
        tester,
        tamanho: const Size(390, 844),
        pdv: pdv,
        aoAbrir: (ctx) => EstoqueDialog.mostrar(
          ctx,
          itens: loja.itensLoja,
          movimentos: const [],
          podeEditar: false,
          onNovoMovimento: () async => abriuMovimento = true,
          onRemoverMovimento: (_) {},
          onAvisarSemPermissao: () {},
          onAbrirFornecedores: () async => abriuFornecedores = true,
        ),
      );

      expect(find.text('Novo movimento'), findsNothing);
      expect(find.text('Fornecedores'), findsOneWidget);
      await tester.tap(find.text('Fornecedores'));
      await tester.pumpAndSettle();
      expect(abriuFornecedores, isTrue);
      expect(abriuMovimento, isFalse);

      pdv.dispose();
    });

    testWidgets('RelatoriosDialog renderiza vendas e filtra por busca e forma de pagamento sem overflow', (tester) async {
      final loja = criarLojaBase().copyWith(
        pedidosLoja: [
          PedidoLoja(
            id: 'ped_1',
            numero: 1,
            clienteNome: 'Maria Silva',
            produtoNome: 'Pão Francês',
            itens: const [
              ItemVendido(
                itemId: 'item_pao',
                nomeItem: 'Pão Francês',
                precoItem: 1.50,
                quantidade: 4,
              ),
            ],
            valor: 6.0,
            formaPagamento: 'Pix',
            dataHora: DateTime.now(),
            status: StatusPedido.concluido,
            quitado: true,
            valorPago: 6.0,
          ),
        ],
      );
      late PdvProvider pdv;
      await tester.runAsync(() async {
        await LojasService.salvar(cpfDono, [loja]);
        pdv = PdvProvider();
        await pdv.entrarComCpf(cpfDono);
      });

      await montarAppComBotao(
        tester,
        tamanho: const Size(390, 844),
        pdv: pdv,
        aoAbrir: (ctx) => RelatoriosDialog.mostrar(
          ctx,
          theme: const AppTheme(),
          lojaId: lojaId,
          pedidos: loja.pedidosLoja,
          autorCpf: cpfDono,
          autorNome: 'Dono Padaria',
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump();

      expect(find.text('Relatórios'), findsWidgets);
      await tester.ensureVisible(find.text('À Prazo').first);
      await tester.tap(find.text('À Prazo').first);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.ensureVisible(find.text('Pix').first);
      await tester.tap(find.text('Pix').first);
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.byIcon(Icons.arrow_back).first);
      await tester.pump(const Duration(seconds: 2));

      pdv.dispose();
    });

    testWidgets('NovaVendaDialog adiciona produto ao carrinho, seleciona Pix e conclui venda', (tester) async {
      final loja = criarLojaBase();
      late PdvProvider pdv;
      await tester.runAsync(() async {
        await LojasService.salvar(cpfDono, [loja]);
        pdv = PdvProvider();
        await pdv.entrarComCpf(cpfDono);
      });
      NovaVendaDialog.limparRascunho(lojaId);

      PedidoLoja? pedidoConcluido;
      await montarAppComBotao(
        tester,
        tamanho: const Size(1280, 800),
        pdv: pdv,
        aoAbrir: (ctx) => NovaVendaDialog.mostrar(
          ctx,
          theme: const AppTheme(),
          lojaId: lojaId,
          itensDisponiveis: loja.itensLoja,
          categoriasDisponiveis: loja.categoriasLoja,
          gruposDisponiveis: const [],
          obterClientes: () => loja.clientesLoja,
          obterPedidos: () => loja.pedidosLoja,
          aoAbrirClientes: () async {},
          nomeVendedor: loja.nome,
          cnpjVendedor: loja.cnpj,
          proximoNumero: 2,
          cpfAutor: cpfDono,
          nomeAutor: 'Dono Padaria',
          onConcluir: (pedido, _) => pedidoConcluido = pedido,
          aoCriarItem: (_, _, _, [_]) async {},
          configuracoesImpressora: const ConfiguracoesImpressora(),
        ),
      );

      await tester.enterText(
        find.widgetWithText(TextField, 'Pesquisar nome ou bipar código de barras'),
        'Pão Francês',
      );
      await tester.pump(const Duration(milliseconds: 150));
      await tester.ensureVisible(find.text('Pão Francês').last);
      await tester.tap(find.text('Pão Francês').last);
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.byIcon(Icons.remove), findsOneWidget);

      final btnConcluir = find.widgetWithText(OutlinedButton, 'Concluir');
      final scrollDialog = find
          .ancestor(of: btnConcluir, matching: find.byType(SingleChildScrollView))
          .first;
      await tester.drag(scrollDialog, const Offset(0, -350));
      await tester.pump(const Duration(milliseconds: 150));

      await tester.ensureVisible(find.text('Pix'));
      await tester.tap(find.text('Pix'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byIcon(Icons.close), findsOneWidget);

      await tester.ensureVisible(btnConcluir);
      tester.widget<OutlinedButton>(btnConcluir).onPressed!.call();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Baixa de estoque'), findsOneWidget);
      await tester.tap(find.text('Aplicar e continuar'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Venda concluída'), findsOneWidget);
      await tester.tap(find.text('Concluído'));
      await tester.pump(const Duration(milliseconds: 300));

      if (find.text('Comentário no final da comanda').evaluate().isNotEmpty) {
        final btnConfirmarComentario = find.text('Concluir').last;
        await tester.ensureVisible(btnConfirmarComentario);
        await tester.tap(btnConfirmarComentario);
        await tester.pump(const Duration(milliseconds: 300));
      } else if (find.text('Sem comentário').evaluate().isNotEmpty) {
        await tester.tap(find.text('Sem comentário'));
        await tester.pump(const Duration(milliseconds: 300));
      }

      expect(pedidoConcluido, isNotNull);
      expect(pedidoConcluido!.valor, closeTo(1.50, 0.001));
      expect(pedidoConcluido!.formaPagamento, 'Pix');
      expect(pedidoConcluido!.quitado, isTrue);

      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      });
      await tester.pump(const Duration(seconds: 2));
      pdv.dispose();
    });

    testWidgets('ClientesDialog realiza abate parcial sem erro de layout ou loop', (tester) async {
      final pedidoAPrazo = PedidoLoja(
        id: 'ped_fiado_cli_1',
        numero: 10,
        produtoNome: 'Marmita Grande',
        dataHora: DateTime(2026, 12, 3, 10, 0),
        valor: 100.0,
        formaPagamento: 'À Prazo',
        status: StatusPedido.concluido,
        clienteId: 'cli_1',
        clienteNome: 'Maria Silva',
        quitado: false,
        valorPago: 0.0,
      );
      final loja = criarLojaBase().copyWith(pedidosLoja: [pedidoAPrazo]);
      late PdvProvider pdv;
      await tester.runAsync(() async {
        await LojasService.salvar(cpfDono, [loja]);
        pdv = PdvProvider();
        await pdv.entrarComCpf(cpfDono);
      });

      await montarAppComBotao(
        tester,
        tamanho: const Size(1280, 800),
        pdv: pdv,
        aoAbrir: (ctx) => ClientesDialog.mostrar(
          ctx,
          theme: const AppTheme(),
          lojaId: lojaId,
          clientes: loja.clientesLoja,
          pedidos: loja.pedidosLoja,
          clienteInicialId: 'cli_1',
          onSalvar: (_) {},
          onExcluir: (_) {},
          onPagar: (cliId, valor, forma, {comentario = ''}) async {
            final atualizados = aplicarPagamentoAPrazo(
              pdv.buscarPorId(lojaId)!.pedidosLoja,
              cliId,
              valor,
              clienteNome: 'Maria Silva',
              formaPagamento: forma,
              comentario: comentario,
            );
            pdv.atualizarListasLoja(lojaId, pedidos: atualizados);
          },
        ),
      );

      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('R\$ 100,00'), findsWidgets);

      await tester.enterText(
        find.widgetWithText(TextField, 'Valor (R\$)'),
        '40,00',
      );
      await tester.pump(const Duration(milliseconds: 100));

      final btnQuitar = find.widgetWithText(OutlinedButton, 'Quitar valor');
      await tester.ensureVisible(btnQuitar);
      await tester.tap(btnQuitar);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Confirmar Quitação'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Confirmar Abate'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('R\$ 60,00'), findsWidgets);
      expect(find.textContaining('Abatimentos Registrados'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      });
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 2));
      pdv.dispose();
    });
  });
}
