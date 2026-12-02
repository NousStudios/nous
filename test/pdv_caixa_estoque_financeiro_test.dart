import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_caixa_helper.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_estoque_financeiro_helper.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/turnos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/outbox_pdv_service.dart';
import 'package:nous/src/features/pdv/views/widgets/financeiro/financeiro_operacoes_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Loja _loja({
  String id = 'loja_test_1',
  String cpfDono = '11122233344',
  List<ItemLoja> itens = const [],
  List<PedidoLoja> pedidos = const [],
  List<MovimentoEstoque> estoque = const [],
  List<PagamentoFuncionario> pagamentos = const [],
  List<TurnoCaixa> turnos = const [],
}) =>
    Loja(
      id: id,
      cpfDonoOriginal: cpfDono,
      nome: 'Loja Teste PDV',
      cnpj: '12.345.678/0001-90',
      telefone: '11999999999',
      endereco: 'Rua Central',
      numero: '100',
      email: 'loja@nous.org',
      categorias: 'Restaurante',
      tags: 'Lanches',
      itensLoja: itens,
      pedidosLoja: pedidos,
      movimentosEstoque: estoque,
      pagamentosFuncionarios: pagamentos,
      turnosCaixa: turnos,
    );

PedidoLoja _pedido({
  required String id,
  required int numero,
  required DateTime dataHora,
  String lojaId = 'loja_ped_1',
  StatusPedido status = StatusPedido.concluido,
  double valor = 50.0,
  double valorPago = 50.0,
  bool quitado = true,
  String formaPagamento = 'Dinheiro',
}) =>
    PedidoLoja(
      id: id,
      lojaId: lojaId,
      numero: numero,
      clienteNome: 'Cliente $numero',
      produtoNome: 'Produto $numero',
      dataHora: dataHora,
      valor: valor,
      valorPago: valorPago,
      quitado: quitado,
      status: status,
      formaPagamento: formaPagamento,
    );

MovimentoEstoque _mov(
  String id,
  String itemId,
  TipoMovimentoEstoque tipo,
  double qtd,
  DateTime data, {
  double custo = 0,
}) =>
    MovimentoEstoque(
      id: id,
      itemId: itemId,
      tipo: tipo,
      quantidade: qtd,
      custoUnitario: custo,
      dataHora: data,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('nous_pdv_caixa_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall _) async => tempDir.path,
    );
    SharedPreferences.setMockInitialValues({});
    await BancoDadosService.inicializar();
  });

  tearDownAll(() async {
    try {
      await (await BancoDadosService.db).close();
    } catch (_) {}
    BancoDadosService.resetDbInstanciaParaTestes();
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('PdvCaixaHelper e PdvProvider', () {
    test('Helper abre, movimenta, rejeita sem turno, fecha e exclui turno', () {
      final base = _loja(id: 'loja_helper_caixa');
      expect(
        PdvCaixaHelper.registrarMovimentoCaixa(
          base,
          tipo: TipoMovimentoCaixa.sangria,
          valor: 20.0,
          motivo: 'Sem turno',
          cpf: '11122233344',
          nome: 'Operador',
        ),
        isNull,
      );

      final aberta = PdvCaixaHelper.abrirCaixa(base, saldoInicial: 150.0, cpf: '11122233344', nome: 'Operador');
      expect(aberta.turnosCaixa, hasLength(1));
      expect(aberta.turnoCaixaAberto!.saldoInicial, 150.0);

      final sup = PdvCaixaHelper.registrarMovimentoCaixa(
        aberta,
        tipo: TipoMovimentoCaixa.suprimento,
        valor: 50.0,
        motivo: 'Troco',
        cpf: '11122233344',
        nome: 'Operador',
      )!;
      final sang = PdvCaixaHelper.registrarMovimentoCaixa(
        sup,
        tipo: TipoMovimentoCaixa.sangria,
        valor: 30.0,
        motivo: 'Motoboy',
        cpf: '11122233344',
        nome: 'Operador',
      )!;
      expect(sang.turnoCaixaAberto!.movimentacoes.map((m) => m.tipo), [
        TipoMovimentoCaixa.suprimento,
        TipoMovimentoCaixa.sangria,
      ]);

      final fechada = PdvCaixaHelper.fecharCaixa(
        sang,
        saldoInformado: 170.0,
        cpf: '11122233344',
        nome: 'Operador',
        observacao: 'Caixa batido',
      )!;
      expect(fechada.turnoCaixaAberto, isNull);
      expect(fechada.turnosCaixa.first.status, StatusTurnoCaixa.fechado);
      expect(fechada.turnosCaixa.first.saldoFinalInformado, 170.0);
      expect(fechada.turnosCaixa.first.observacao, 'Caixa batido');

      final excluida = PdvCaixaHelper.excluirTurnoCaixa(fechada, fechada.turnosCaixa.first.id);
      expect(excluida.turnosCaixa, isEmpty);
    });

    test('PdvProvider persiste fluxo completo de caixa no SQLite', () async {
      const cpf = '99988877766';
      const lojaId = 'loja_provider_caixa_1';
      final provider = PdvProvider();
      await provider.entrarComCpf(cpf);
      await provider.adicionarOuAtualizarLoja(_loja(id: lojaId, cpfDono: cpf));

      await provider.registrarMovimentoCaixa(
        lojaId,
        tipo: TipoMovimentoCaixa.suprimento,
        valor: 25.0,
        motivo: 'Sem turno',
        cpf: cpf,
        nome: 'Maria',
      );
      expect(provider.turnoCaixaAberto(lojaId), isNull);

      await provider.abrirCaixa(lojaId, 100.0, cpf: cpf, nome: 'Maria');
      expect(provider.turnoCaixaAberto(lojaId), isNotNull);

      await provider.registrarMovimentoCaixa(
        lojaId,
        tipo: TipoMovimentoCaixa.suprimento,
        valor: 40.0,
        motivo: 'Reforço',
        cpf: cpf,
        nome: 'Maria',
      );
      await provider.registrarMovimentoCaixa(
        lojaId,
        tipo: TipoMovimentoCaixa.sangria,
        valor: 15.0,
        motivo: 'Gelo',
        cpf: cpf,
        nome: 'Maria',
      );
      expect(provider.turnoCaixaAberto(lojaId)!.movimentacoes, hasLength(2));

      final turnoId = provider.turnoCaixaAberto(lojaId)!.id;
      await provider.fecharCaixa(lojaId, 125.0, cpf: cpf, nome: 'Maria', observacao: 'Fim do expediente');
      expect(provider.turnoCaixaAberto(lojaId), isNull);
      expect(provider.buscarPorId(lojaId)!.turnosCaixa.first.status, StatusTurnoCaixa.fechado);

      final noBanco = await TurnosRepositorioLoja.carregarPaginado(lojaId: lojaId);
      expect(noBanco, hasLength(1));
      expect(noBanco.first.movimentacoes, hasLength(2));

      await provider.excluirTurnoCaixa(lojaId, turnoId);
      expect(provider.buscarPorId(lojaId)!.turnosCaixa, isEmpty);
    });
  });

  group('TurnosRepositorioLoja e LojasService', () {
    test('salva em turnos_caixa, zera dados_json e pagina corretamente', () async {
      const cpf = '55544433322';
      const lojaId = 'loja_turnos_repo_1';
      final base = DateTime(2026, 11, 1, 8, 0);
      final turnos = [
        TurnoCaixa(
          id: 'turno_aberto_1',
          dataAbertura: base.add(const Duration(days: 5)),
          saldoInicial: 200.0,
          abertoPorCpf: cpf,
          abertoPorNome: 'Dono',
          status: StatusTurnoCaixa.aberto,
        ),
        for (int i = 0; i < 4; i++)
          TurnoCaixa(
            id: 'turno_fechado_$i',
            dataAbertura: base.add(Duration(days: i)),
            dataFechamento: base.add(Duration(days: i, hours: 10)),
            saldoInicial: 100.0 + i,
            saldoFinalInformado: 300.0 + i,
            status: StatusTurnoCaixa.fechado,
          ),
      ];

      await LojasService.salvarLojaIndividual(_loja(id: lojaId, cpfDono: cpf, turnos: turnos));

      final db = await BancoDadosService.db;
      final rows = await db.query('lojas', columns: ['dados_json'], where: 'id = ?', whereArgs: [lojaId]);
      final dadosJson = jsonDecode(rows.first['dados_json'] as String) as Map<String, dynamic>;
      expect(dadosJson['turnosCaixa'], isEmpty);

      expect(await TurnosRepositorioLoja.contarTotal(lojaId: lojaId), 5);
      expect(
        await TurnosRepositorioLoja.contarTotal(
          lojaId: lojaId,
          dataInicio: base.add(const Duration(days: 2)),
          dataFim: base.add(const Duration(days: 5)),
        ),
        3,
      );

      final pag1 = await TurnosRepositorioLoja.carregarPaginado(lojaId: lojaId, limite: 2, offset: 0);
      final pag2 = await TurnosRepositorioLoja.carregarPaginado(lojaId: lojaId, limite: 2, offset: 2);
      expect(pag1.map((t) => t.id), ['turno_aberto_1', 'turno_fechado_3']);
      expect(pag2.map((t) => t.id), ['turno_fechado_2', 'turno_fechado_1']);

      final mem = await TurnosRepositorioLoja.carregarParaMemoria(lojaId, limite: 2);
      expect(mem.map((t) => t.id), ['turno_aberto_1', 'turno_fechado_3', 'turno_fechado_2']);
    });
  });

  group('OutboxPdvService', () {
    test('enfileira com idempotência, drena sucesso/falha e limpa por loja', () async {
      await OutboxPdvService.limparPorLoja('loja_outbox_1');
      await OutboxPdvService.limparPorLoja('loja_outbox_2');

      await OutboxPdvService.enfileirarEvento(
        id: 'evt_1',
        entidadeTipo: 'pedido',
        entidadeId: 'ped_1',
        lojaId: 'loja_outbox_1',
        tipoEvento: 'criado',
        payload: {'numero': 1, 'valor': 35.0},
      );
      await OutboxPdvService.enfileirarEvento(
        id: 'evt_1',
        entidadeTipo: 'pedido',
        entidadeId: 'ped_1',
        lojaId: 'loja_outbox_1',
        tipoEvento: 'atualizado',
        payload: {'numero': 1, 'valor': 40.0},
      );
      await OutboxPdvService.enfileirarEvento(
        id: 'evt_2',
        entidadeTipo: 'movimento_estoque',
        entidadeId: 'mov_1',
        lojaId: 'loja_outbox_1',
        tipoEvento: 'entrada',
        payload: {'qtd': 5},
      );
      await OutboxPdvService.enfileirarEvento(
        id: 'evt_outra_loja',
        entidadeTipo: 'pedido',
        entidadeId: 'ped_99',
        lojaId: 'loja_outbox_2',
        tipoEvento: 'criado',
        payload: {'numero': 99},
      );

      expect(await OutboxPdvService.contarPendentes(lojaId: 'loja_outbox_1'), 2);
      final pendentes = await OutboxPdvService.listarPendentes(lojaId: 'loja_outbox_1');
      expect(pendentes.first['tipo_evento'], 'atualizado');
      expect(pendentes.first['payload']['valor'], 40.0);

      final resParcial = await OutboxPdvService.drenarPendentes(
        lojaId: 'loja_outbox_1',
        despachante: (evt) async => evt['id'] == 'evt_1',
      );
      expect((resParcial.entregues, resParcial.falhas), (1, 1));

      final restantes = await OutboxPdvService.listarPendentes(lojaId: 'loja_outbox_1');
      expect(restantes.single['id'], 'evt_2');
      expect(restantes.single['tentativas'], 1);

      final resErro = await OutboxPdvService.drenarPendentes(
        lojaId: 'loja_outbox_1',
        despachante: (_) async => throw StateError('Rede indisponível'),
      );
      expect((resErro.entregues, resErro.falhas), (0, 1));
      final aposErro = await OutboxPdvService.listarPendentes(lojaId: 'loja_outbox_1');
      expect(aposErro.single['tentativas'], 2);
      expect(aposErro.single['ultimo_erro'], contains('Rede indisponível'));

      await OutboxPdvService.limparPorLoja('loja_outbox_1');
      expect(await OutboxPdvService.contarPendentes(lojaId: 'loja_outbox_1'), 0);
      expect(await OutboxPdvService.contarPendentes(lojaId: 'loja_outbox_2'), 1);
      await OutboxPdvService.limparPorLoja('loja_outbox_2');
    });
  });

  group('PdvEstoqueFinanceiroHelper e PedidosRepositorioLoja', () {
    test('resetarTransacoes preserva saldo físico com custo zero', () {
      final d = DateTime(2026, 11, 10);
      final loja = _loja(
        pedidos: [_pedido(id: 'p1', numero: 1, dataHora: d)],
        turnos: [TurnoCaixa(id: 't1', dataAbertura: d)],
        pagamentos: [PagamentoFuncionario(id: 'pag1', cpf: '123', nome: 'Func', valor: 100.0, dataHora: d)],
        estoque: [
          _mov('m1', 'item_a', TipoMovimentoEstoque.entrada, 10.0, d, custo: 12.0),
          _mov('m2', 'item_a', TipoMovimentoEstoque.saida, 3.0, d, custo: 12.0),
          _mov('m3', 'item_z', TipoMovimentoEstoque.entrada, 5.0, d),
          _mov('m4', 'item_z', TipoMovimentoEstoque.saida, 5.0, d),
        ],
      );

      final resetada = PdvEstoqueFinanceiroHelper.resetarTransacoes(loja, autorCpf: '11122233344', autorNome: 'Admin');
      expect(resetada.pedidosLoja, isEmpty);
      expect(resetada.turnosCaixa, isEmpty);
      expect(resetada.pagamentosFuncionarios, isEmpty);
      expect(resetada.acoes.first.tipo, TipoAcao.transacoesResetadas);
      expect(resetada.movimentosEstoque, hasLength(1));
      expect(resetada.movimentosEstoque.first.itemId, 'item_a');
      expect(resetada.movimentosEstoque.first.quantidade, 7.0);
      expect(resetada.movimentosEstoque.first.custoUnitario, 0.0);
    });

    test('quitarPedido com suprimento em dinheiro e atualizar precoCusto', () {
      final loja = _loja(
        itens: const [ItemLoja(id: 'item_1', nome: 'Queijo', preco: '30,00', precoCusto: '10,00')],
        pedidos: [
          _pedido(
            id: 'ped_prazo',
            numero: 42,
            dataHora: DateTime(2026, 11, 10),
            valor: 80.0,
            valorPago: 20.0,
            quitado: false,
            formaPagamento: 'À prazo',
          ),
        ],
      );

      late Loja atualizada;
      double? supValor;
      String? supMotivo;
      RegistroAcao? acao;

      PdvEstoqueFinanceiroHelper.executarQuitarPedido(
        loja: loja,
        pedidoId: 'ped_prazo',
        formaRecebimento: 'Dinheiro',
        autorCpf: '111',
        autorNome: 'Caixa',
        autorEmail: 'caixa@nous.org',
        salvarEAtualizar: (l) => atualizada = l,
        registrarSuprimentoCaixa: (v, m) {
          supValor = v;
          supMotivo = m;
        },
        registrarAcao: (a) => acao = a,
      );

      expect(atualizada.pedidosLoja.first.quitado, isTrue);
      expect(atualizada.pedidosLoja.first.valorPago, 80.0);
      expect(supValor, 60.0);
      expect(supMotivo, contains('#42'));
      expect(acao?.tipo, TipoAcao.pagamentoPrazoRecebido);

      final comEstoque = PdvEstoqueFinanceiroHelper.adicionarMovimentoEstoque(
        atualizada,
        _mov('mov_custo', 'item_1', TipoMovimentoEstoque.entrada, 5, DateTime(2026, 11, 11), custo: 14.5),
      );
      expect(comEstoque.movimentosEstoque, hasLength(1));
      expect(comEstoque.itensLoja.first.precoCusto, '14,50');
    });

    test('PedidosRepositorioLoja paginação e carregarParaMemoria', () async {
      const lojaId = 'loja_ped_repo_1';
      await PedidosRepositorioLoja.excluirTodosDaLoja(lojaId);
      final base = DateTime(2026, 11, 1, 10, 0);
      final pedidos = [
        _pedido(
          id: 'ped_ativo_1',
          numero: 101,
          lojaId: lojaId,
          dataHora: base.add(const Duration(days: 10)),
          status: StatusPedido.novo,
        ),
        for (int i = 0; i < 4; i++)
          _pedido(id: 'ped_conc_$i', numero: i + 1, lojaId: lojaId, dataHora: base.add(Duration(days: i))),
      ];

      final db = await BancoDadosService.db;
      await db.transaction((txn) => PedidosRepositorioLoja.salvarLote(txn, lojaId, pedidos));

      expect(await PedidosRepositorioLoja.contarTotal(lojaId: lojaId), 5);
      expect(await PedidosRepositorioLoja.contarTotal(lojaId: lojaId, status: StatusPedido.concluido), 4);

      final pag1 = await PedidosRepositorioLoja.carregarPaginado(
          lojaId: lojaId, status: StatusPedido.concluido, limite: 2, offset: 0);
      final pag2 = await PedidosRepositorioLoja.carregarPaginado(
          lojaId: lojaId, status: StatusPedido.concluido, limite: 2, offset: 2);
      expect(pag1.map((p) => p.id), ['ped_conc_3', 'ped_conc_2']);
      expect(pag2.map((p) => p.id), ['ped_conc_1', 'ped_conc_0']);

      final mem = await PedidosRepositorioLoja.carregarParaMemoria(lojaId, limiteHistorico: 2);
      expect(mem.map((p) => p.id), ['ped_ativo_1', 'ped_conc_3', 'ped_conc_2']);
    });

    test('FinanceiroOperacoesHelper regime de caixa ignora despesas a prazo nao pagas', () {
      final agora = DateTime(2026, 12, 2, 12, 0);
      final loja = _loja().copyWith(
        movimentosEstoque: [
          MovimentoEstoque(
            id: 'mov_pago',
            itemId: 'item_1',
            tipo: TipoMovimentoEstoque.entrada,
            quantidade: 2,
            custoUnitario: 25.0,
            dataHora: agora,
            formaPagamento: 'Pix',
            pago: true,
          ),
          MovimentoEstoque(
            id: 'mov_prazo_aberto',
            itemId: 'item_1',
            tipo: TipoMovimentoEstoque.entrada,
            quantidade: 4,
            custoUnitario: 25.0,
            dataHora: agora,
            formaPagamento: 'À Prazo',
            pago: false,
          ),
        ],
      );

      final saidaPaga = FinanceiroOperacoesHelper.obterSaidaEstoquePagaDoPeriodo(
        loja: loja,
        desde: DateTime(2026, 12, 2),
        ate: DateTime(2026, 12, 2, 23, 59, 59),
      );
      expect(saidaPaga, 50.0);

      final pagamentos = [
        PagamentoFuncionario(
          id: 'pag_1',
          cpf: '111',
          nome: 'Ana',
          valor: 80.0,
          dataHora: agora,
          formaPagamento: 'Dinheiro',
          pago: true,
        ),
        PagamentoFuncionario(
          id: 'pag_2',
          cpf: '222',
          nome: 'Beto',
          valor: 120.0,
          dataHora: agora,
          formaPagamento: 'À Prazo',
          pago: false,
        ),
      ];
      expect(FinanceiroOperacoesHelper.obterTotalPagamentosPagos(pagamentos), 80.0);

      final gastos = [
        GastoDiario(
          id: 'g_1',
          descricao: 'Gás',
          valor: 110.0,
          dataHora: agora,
          formaPagamento: 'Dinheiro',
          pago: true,
        ),
        GastoDiario(
          id: 'g_2',
          descricao: 'Luz',
          valor: 300.0,
          dataHora: agora,
          formaPagamento: 'À Prazo',
          pago: false,
        ),
      ];
      expect(FinanceiroOperacoesHelper.obterTotalGastosPagos(gastos), 110.0);
    });
  });
}
