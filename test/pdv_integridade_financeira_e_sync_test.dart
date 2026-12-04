import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/core/utils/texto_utils.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/gasto_fixo.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_programado.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_caixa_helper.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_pedidos_programados_helper.dart';
import 'package:nous/src/features/pdv/services/backup_merge_helper.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/delta_loja_helper.dart';
import 'package:nous/src/features/pdv/views/widgets/nova_venda/helpers/nova_venda_busca_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/mesclador_entidades_rede.dart';
import 'package:nous/src/features/pdv/views/widgets/financeiro/financeiro_operacoes_helper.dart';
import 'package:nous/src/features/pdv/views/widgets/nova_venda/calculadora_nova_venda.dart';

void main() {
  group('Integridade Financeira e Cálculos do PDV', () {
    test('calcularTotalAReceber não duplica pedido aceito com pagamento parcial',
        () {
      final pedidoParcial = PedidoLoja(
        id: 'ped-parcial-1',
        numero: 10,
        clienteNome: 'Maria',
        produtoNome: 'Almoço',
        dataHora: DateTime(2026, 12, 3, 12, 0),
        valor: 100.0,
        status: StatusPedido.aceito,
        formaPagamento: 'À Prazo',
        quitado: false,
        valorPago: 30.0,
      );

      final total = FinanceiroOperacoesHelper.calcularTotalAReceber(
        pedidosAceitos: [pedidoParcial],
        vendasConcluidas: [pedidoParcial],
      );

      expect(total, closeTo(70.0, 0.001));
    });

    test('formasDePagamento inclui Outro e soma bate com calcularTotalEntradas',
        () {
      expect(
        FinanceiroOperacoesHelper.formasDePagamento.contains('Outro'),
        isTrue,
      );

      final agora = DateTime(2026, 12, 3, 14, 0);
      final pedidoFiadoQuitadoOutro = PedidoLoja(
        id: 'ped-outro-1',
        numero: 11,
        clienteNome: 'João',
        produtoNome: 'Produto',
        dataHora: agora.subtract(const Duration(days: 2)),
        valor: 50.0,
        status: StatusPedido.concluido,
        formaPagamento: 'À Prazo',
        quitado: true,
        valorPago: 50.0,
        pagamentosFiado: [
          PagamentoFiado(
            id: 'pg-1',
            dataHora: agora,
            valor: 50.0,
            formaPagamento: 'Outro',
          ),
        ],
      );

      final porOutro = FinanceiroOperacoesHelper.calcularEntradasPorForma(
        const [],
        'Outro',
        pedidosComFiado: [pedidoFiadoQuitadoOutro],
        desde: DateTime(2026, 12, 3, 0, 0),
        ate: DateTime(2026, 12, 3, 23, 59),
      );
      final totalEntradas = FinanceiroOperacoesHelper.calcularTotalEntradas(
        const [],
        pedidosComFiado: [pedidoFiadoQuitadoOutro],
        desde: DateTime(2026, 12, 3, 0, 0),
        ate: DateTime(2026, 12, 3, 23, 59),
      );

      expect(porOutro, closeTo(50.0, 0.001));
      expect(totalEntradas, closeTo(50.0, 0.001));
    });

    test('Pedidos excluídos são ignorados em aPrazoEmAberto, entradas e turno',
        () {
      final agora = DateTime(2026, 12, 3, 15, 0);
      final pedidoExcluido = PedidoLoja(
        id: 'ped-excl-1',
        numero: 12,
        clienteNome: 'Carlos',
        produtoNome: 'Item',
        dataHora: agora,
        valor: 80.0,
        status: StatusPedido.concluido,
        formaPagamento: 'À Prazo',
        quitado: false,
        excluido: true,
      );

      expect(pedidoExcluido.aPrazoEmAberto, isFalse);
      expect(
        FinanceiroOperacoesHelper.calcularTotalAReceber(
          pedidosAceitos: [pedidoExcluido],
          vendasConcluidas: [pedidoExcluido],
        ),
        0.0,
      );
      final vendasTurno = FinanceiroOperacoesHelper.calcularVendasTurno(
        [pedidoExcluido],
        agora.subtract(const Duration(hours: 1)),
      );
      expect(vendasTurno.aPrazo, 0.0);
      expect(vendasTurno.dinheiro, 0.0);
      expect(vendasTurno.eletronico, 0.0);
    });

    test('calcularValorOuPorcentagem arredonda percentual para 2 casas', () {
      final resultado =
          CalculadoraNovaVenda.calcularValorOuPorcentagem('10%', 33.33);
      expect(resultado, 3.33);
    });

    test('aplicarPagamentoAPrazo não cria PagamentoFiado com valor zero', () {
      final pedidoSemSaldo = PedidoLoja(
        id: 'ped-zero',
        numero: 13,
        clienteNome: 'Ana',
        produtoNome: 'Item',
        dataHora: DateTime(2026, 12, 3, 10, 0),
        valor: 40.0,
        status: StatusPedido.concluido,
        formaPagamento: 'À Prazo',
        quitado: false,
        valorPago: 40.0,
      );

      final resultado = aplicarPagamentoAPrazo(
        [pedidoSemSaldo],
        '',
        20.0,
        clienteNome: 'Ana',
        formaPagamento: 'Pix',
      );

      expect(resultado.first.quitado, isTrue);
      expect(resultado.first.pagamentosFiado, isEmpty);
    });
  });

  group('Tombstones, Caixa e Mesclagem Soberana', () {
    test('PdvCaixaHelper bloqueia duplo turno aberto e exclui com tombstone',
        () {
      final lojaInicial = Loja(
        id: 'loja-1',
        nome: 'Loja Teste',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        cpfDonoOriginal: '11122233344',
      );

      final comPrimeiro = PdvCaixaHelper.abrirCaixa(
        lojaInicial,
        saldoInicial: 100.0,
        cpf: '11122233344',
        nome: 'Dono',
      );
      expect(comPrimeiro.turnosCaixa.length, 1);

      final tentativaSegundo = PdvCaixaHelper.abrirCaixa(
        comPrimeiro,
        saldoInicial: 200.0,
        cpf: '11122233344',
        nome: 'Dono',
      );
      expect(tentativaSegundo.turnosCaixa.length, 1);

      final turnoId = comPrimeiro.turnosCaixa.first.id;
      final aposExclusao =
          PdvCaixaHelper.excluirTurnoCaixa(comPrimeiro, turnoId);
      expect(aposExclusao.turnosCaixa, isEmpty);
      expect(
        FinanceiroOperacoesHelper.obterUltimoTurno([
          comPrimeiro.turnosCaixa.first.copyWith(excluido: true),
        ]),
        isNull,
      );
    });

    test('Quitação de estoque e funcionário nunca regride na mesclagem', () {
      final tAntigo = DateTime.utc(2026, 12, 3, 10, 0);
      final movPagoSemTs = MovimentoEstoque(
        id: 'mov-1',
        itemId: 'item-1',
        tipo: TipoMovimentoEstoque.entrada,
        quantidade: 5,
        custoUnitario: 10,
        dataHora: DateTime(2026, 12, 3, 9, 0),
        formaPagamento: 'À Prazo',
        pago: true,
        atualizadaEm: null,
      );
      final movNaoPagoComTs = movPagoSemTs.copyWith(
        pago: false,
        atualizadaEm: tAntigo,
      );

      final mescladoMov = ConsolidadorLojaLocal.mesclarDoisMovimentosEstoque(
        movNaoPagoComTs,
        movPagoSemTs,
      );
      expect(mescladoMov.pago, isTrue);

      final pagPagoSemTs = PagamentoFuncionario(
        id: 'pag-1',
        cpf: '123',
        nome: 'Func',
        valor: 150,
        dataHora: DateTime(2026, 12, 3, 9, 0),
        formaPagamento: 'À Prazo',
        pago: true,
      );
      final pagNaoPagoComTs = pagPagoSemTs.copyWith(
        pago: false,
        atualizadaEm: tAntigo,
      );

      final mescladoPag =
          ConsolidadorLojaLocal.mesclarDoisPagamentosFuncionario(
        pagNaoPagoComTs,
        pagPagoSemTs,
      );
      expect(mescladoPag.pago, isTrue);
    });

    test('BackupMergeHelper mescla fechamento de turno e quitação de estoque',
        () {
      final abertura = DateTime(2026, 12, 3, 8, 0);
      final fechamento = DateTime(2026, 12, 3, 18, 0);

      final lojaLocal = Loja(
        id: 'loja-1',
        nome: 'Loja',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        turnosCaixa: [
          TurnoCaixa(
            id: 't-1',
            dataAbertura: abertura,
            status: StatusTurnoCaixa.aberto,
            saldoInicial: 50.0,
          ),
        ],
        movimentosEstoque: [
          MovimentoEstoque(
            id: 'm-1',
            itemId: 'i-1',
            tipo: TipoMovimentoEstoque.entrada,
            quantidade: 2,
            custoUnitario: 20,
            dataHora: abertura,
            formaPagamento: 'À Prazo',
            pago: false,
          ),
        ],
      );

      final lojaBackup = Loja(
        id: 'loja-1',
        nome: 'Loja',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        turnosCaixa: [
          TurnoCaixa(
            id: 't-1',
            dataAbertura: abertura,
            dataFechamento: fechamento,
            status: StatusTurnoCaixa.fechado,
            saldoInicial: 50.0,
            saldoFinalInformado: 150.0,
            atualizadaEm: fechamento.toUtc(),
          ),
        ],
        movimentosEstoque: [
          MovimentoEstoque(
            id: 'm-1',
            itemId: 'i-1',
            tipo: TipoMovimentoEstoque.entrada,
            quantidade: 2,
            custoUnitario: 20,
            dataHora: abertura,
            formaPagamento: 'À Prazo',
            pago: true,
            atualizadaEm: fechamento.toUtc(),
          ),
        ],
      );

      final mesclada = BackupMergeHelper.mesclarLojas(
        existente: lojaLocal,
        importada: lojaBackup,
      );

      expect(mesclada.turnosCaixa.first.aberto, isFalse);
      expect(mesclada.turnosCaixa.first.saldoFinalInformado, 150.0);
      expect(mesclada.movimentosEstoque.first.pago, isTrue);
    });

    test(
        'TurnoCaixa fechado congela vendasDinheiro/Eletronico/APrazo e saldoEsperado mesmo após cancelamento posterior',
        () {
      final abertura = DateTime.now().subtract(const Duration(hours: 2));
      final pedido = PedidoLoja(
        id: 'ped-turno-1',
        numero: 1,
        clienteNome: 'João',
        produtoNome: 'Marmita',
        dataHora: abertura.add(const Duration(minutes: 30)),
        valor: 80.0,
        status: StatusPedido.concluido,
        formaPagamento: 'Dinheiro',
        quitado: true,
        valorPago: 80.0,
      );

      final lojaAberta = Loja(
        id: 'loja-1',
        nome: 'Loja',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        pedidosLoja: [pedido],
        turnosCaixa: [
          TurnoCaixa(
            id: 't-1',
            dataAbertura: abertura,
            saldoInicial: 100.0,
            status: StatusTurnoCaixa.aberto,
          ),
        ],
      );

      final lojaFechada = PdvCaixaHelper.fecharCaixa(
        lojaAberta,
        saldoInformado: 180.0,
        cpf: '111',
        nome: 'Operador',
      )!;
      final turnoFechado = lojaFechada.turnosCaixa.first;
      expect(turnoFechado.vendasDinheiroFechamento, 80.0);
      expect(turnoFechado.saldoEsperadoFechamento, 180.0);

      // Mesmo se o pedido for cancelado depois, o turno fechado mantém o snapshot
      final vendasAposCancelamento =
          FinanceiroOperacoesHelper.calcularVendasTurno(
        [pedido.copyWith(status: StatusPedido.cancelado)],
        turnoFechado.dataAbertura,
        dataFechamento: turnoFechado.dataFechamento,
        turno: turnoFechado,
      );
      expect(vendasAposCancelamento.dinheiro, 80.0);
    });

    test(
        'Tombstones de MesaLoja, GastoDiario, GastoFixo e PedidoProgramado impedem ressurreição em sync e backup',
        () {
      final tAntigo = DateTime(2026, 12, 3, 10, 0).toUtc();
      final tExclusao = DateTime(2026, 12, 3, 12, 0).toUtc();

      final mesaAtiva = MesaLoja(
        id: 'm-1',
        numero: '01',
        atualizadaEm: tAntigo,
      );
      final mesaExcluida = mesaAtiva.copyWith(
        excluido: true,
        atualizadaEm: tExclusao,
      );

      final gastoDiarioAtivo = GastoDiario(
        id: 'gd-1',
        dataHora: tAntigo,
        valor: 50.0,
        pago: false,
        atualizadaEm: tAntigo,
      );
      final gastoDiarioExcluido = gastoDiarioAtivo.copyWith(
        excluido: true,
        atualizadaEm: tExclusao,
      );

      final gastoFixoAtivo = GastoFixo(
        id: 'gf-1',
        descricao: 'Internet',
        valor: 100.0,
        dataCriacao: tAntigo,
        atualizadaEm: tAntigo,
      );
      final gastoFixoExcluido = gastoFixoAtivo.copyWith(
        excluido: true,
        ativo: false,
        atualizadaEm: tExclusao,
      );

      final progAtivo = PedidoProgramado(
        id: 'pp-1',
        lojaId: 'loja-1',
        clienteNome: 'Empresa X',
        itens: const [],
        valorTotal: 50.0,
        horario: '11:30',
        recorrente: true,
        diasSemana: const [1, 2, 3, 4, 5],
        dataCriacao: tAntigo,
        atualizadaEm: tAntigo,
      );
      final progExcluido = progAtivo.copyWith(
        excluido: true,
        ativo: false,
        atualizadaEm: tExclusao,
      );

      final lojaComTombstones = Loja(
        id: 'loja-1',
        nome: 'Loja',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        mesas: [mesaExcluida],
        gastosDiarios: [gastoDiarioExcluido],
        gastosFixos: [gastoFixoExcluido],
        pedidosProgramados: [progExcluido],
      );

      final lojaPeerDesatualizada = Loja(
        id: 'loja-1',
        nome: 'Loja',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        mesas: [mesaAtiva],
        gastosDiarios: [gastoDiarioAtivo],
        gastosFixos: [gastoFixoAtivo],
        pedidosProgramados: [progAtivo],
      );

      final resRede = MescladorEntidadesRede.mesclarEntidades(
        lojaBase: lojaPeerDesatualizada,
        lojaLocal: lojaComTombstones,
      );
      expect(resRede.loja.mesas.single.excluido, isTrue);
      expect(resRede.loja.gastosDiarios.single.excluido, isTrue);
      expect(resRede.loja.gastosFixos.single.excluido, isTrue);
      expect(resRede.loja.pedidosProgramados.single.excluido, isTrue);
      expect(resRede.loja.mesasAtivas, isEmpty);
      expect(resRede.loja.gastosFixosAtivos, isEmpty);
      expect(resRede.loja.pedidosProgramadosAtivos, isEmpty);

      final resBackup = BackupMergeHelper.mesclarLojas(
        existente: lojaComTombstones,
        importada: lojaPeerDesatualizada,
      );
      expect(resBackup.mesas.single.excluido, isTrue);
      expect(resBackup.gastosDiarios.single.excluido, isTrue);
      expect(resBackup.gastosFixos.single.excluido, isTrue);
      expect(resBackup.pedidosProgramados.single.excluido, isTrue);

      // Pedido programado excluído não gera pedido automático
      final geracao = PdvPedidosProgramadosHelper.verificarEGerar(
        lojaComTombstones,
      );
      expect(geracao.pedidosGerados, isEmpty);
    });

    test(
        'calcularDividaCliente inclui pedidoAtual apenas quando À Prazo em aberto e mescla protege quitação antiga',
        () {
      final antigoQuitado = PedidoLoja(
        id: 'ped-antigo-1',
        numero: 10,
        clienteId: 'cli-1',
        clienteNome: 'Maria',
        produtoNome: 'Almoço',
        dataHora: DateTime(2026, 10, 1, 12, 0),
        valor: 50.0,
        status: StatusPedido.concluido,
        formaPagamento: 'À Prazo',
        quitado: true,
        valorPago: 50.0,
        atualizadaEm: DateTime(2026, 12, 3, 10, 0).toUtc(),
      );
      final antigoDesatualizadoDoCelular = antigoQuitado.copyWith(
        quitado: false,
        valorPago: 0.0,
        atualizadaEm: DateTime(2026, 12, 3, 14, 0).toUtc(),
      );

      // Mesclagem monotônica nunca regride quitação mesmo se o celular tiver timestamp mais recente
      final mesclado = ConsolidadorLojaLocal.mesclarDoisPedidos(
        antigoQuitado,
        antigoDesatualizadoDoCelular,
      );
      expect(mesclado.quitado, isTrue);
      expect(mesclado.valorPago, 50.0);

      // Novo pedido à prazo ainda não salvo na lista entra no saldo devedor
      final pedidoAtualAPrazo = PedidoLoja(
        id: 'ped-novo-1',
        numero: 99,
        clienteId: 'cli-1',
        clienteNome: 'Maria',
        produtoNome: 'Janta',
        dataHora: DateTime(2026, 12, 3, 19, 0),
        valor: 35.0,
        status: StatusPedido.novo,
        formaPagamento: 'À Prazo',
        quitado: false,
      );
      expect(
        PedidoLoja.calcularDividaCliente(
          [antigoQuitado],
          clienteId: 'cli-1',
          clienteNome: 'Maria',
          pedidoAtual: pedidoAtualAPrazo,
        ),
        35.0,
      );

      // Em outras formas de pagamento (ex: Pix), o pedido atual não altera o saldo devedor
      final pedidoAtualPix = pedidoAtualAPrazo.copyWith(
        formaPagamento: 'Pix',
        quitado: true,
        valorPago: 35.0,
      );
      expect(
        PedidoLoja.calcularDividaCliente(
          [antigoQuitado],
          clienteId: 'cli-1',
          clienteNome: 'Maria',
          pedidoAtual: pedidoAtualPix,
        ),
        0.0,
      );
    });

    test(
        'ConfiguracoesImpressora personalizada da loja nunca volta ao padrão quando celular entra na rede',
        () {
      final cfgLoja = ConfiguracoesImpressora(
        larguraPapelMm: 80.0,
        rodape: 'Obrigado pela preferência!',
        tamanhoFonte: 'grande',
        camposClienteComanda: const ['cnpj', 'telefone', 'divida'],
        camposClientePersonalizados: true,
        imprimirAutomaticoAoConcluir: true,
        nomeImpressora: 'EPSON-TM-T20',
        atualizadaEm: DateTime(2026, 12, 3, 10, 0).toUtc(),
      );
      const cfgPadraoCelular = ConfiguracoesImpressora();

      // PC (local) recebe atualização de celular com config padrão e dadosAtualizadosEm mais recente
      final resPc = ConsolidadorLojaLocal.mesclarConfiguracoesImpressora(
        cfgLoja,
        cfgPadraoCelular,
      );
      expect(resPc.larguraPapelMm, 80.0);
      expect(resPc.rodape, 'Obrigado pela preferência!');
      expect(resPc.camposClienteComanda, ['cnpj', 'telefone', 'divida']);
      expect(resPc.imprimirAutomaticoAoConcluir, isTrue);
      expect(resPc.nomeImpressora, 'EPSON-TM-T20');

      // Celular (local com config padrão) recebe a config personalizada da loja
      final resCelular = ConsolidadorLojaLocal.mesclarConfiguracoesImpressora(
        cfgPadraoCelular,
        cfgLoja,
      );
      expect(resCelular.larguraPapelMm, 80.0);
      expect(resCelular.rodape, 'Obrigado pela preferência!');
      expect(resCelular.camposClienteComanda, ['cnpj', 'telefone', 'divida']);
      expect(resCelular.imprimirAutomaticoAoConcluir, isTrue);
    });

    test(
        'Turno fechado nunca reabre, layoutExpandido local é preservado e DeltaLojaHelper mantém atualizados recentes',
        () {
      final abertura = DateTime(2026, 12, 3, 8, 0);
      final turnoFechado = TurnoCaixa(
        id: 't-f1',
        dataAbertura: abertura,
        dataFechamento: DateTime(2026, 12, 3, 18, 0),
        status: StatusTurnoCaixa.fechado,
        saldoInicial: 100.0,
        saldoFinalInformado: 300.0,
        atualizadaEm: DateTime(2026, 12, 3, 18, 0).toUtc(),
      );
      final turnoAbertoComTimestampMaior = TurnoCaixa(
        id: 't-f1',
        dataAbertura: abertura,
        status: StatusTurnoCaixa.aberto,
        saldoInicial: 100.0,
        atualizadaEm: DateTime(2026, 12, 3, 19, 0).toUtc(),
      );
      final turnoMesclado = ConsolidadorLojaLocal.mesclarDoisTurnosCaixa(
        turnoFechado,
        turnoAbertoComTimestampMaior,
      );
      expect(turnoMesclado.aberto, isFalse);
      expect(turnoMesclado.saldoFinalInformado, 300.0);

      // DeltaLojaHelper preserva movimento antigo atualizado recentemente além do limite 50
      final agora = DateTime.now();
      final movAntigoQuitadoHoje = MovimentoEstoque(
        id: 'mov-antigo-quitado',
        itemId: 'i-1',
        tipo: TipoMovimentoEstoque.entrada,
        quantidade: 10,
        dataHora: agora.subtract(const Duration(days: 40)),
        formaPagamento: 'Pix',
        pago: true,
        atualizadaEm: agora.toUtc(),
      );
      final movsExtras = List.generate(
        55,
        (i) => MovimentoEstoque(
          id: 'mov-rec-$i',
          itemId: 'i-1',
          tipo: TipoMovimentoEstoque.saida,
          quantidade: 1,
          dataHora: agora.subtract(Duration(minutes: i)),
          pago: true,
        ),
      );
      final lojaCheia = Loja(
        id: 'loja-delta',
        nome: 'Loja',
        cnpj: '',
        telefone: '',
        endereco: '',
        numero: '',
        email: '',
        categorias: '',
        tags: '',
        movimentosEstoque: [movAntigoQuitadoHoje, ...movsExtras],
      );
      final compacta = DeltaLojaHelper.compactarParaRede(lojaCheia);
      expect(
        compacta.movimentosEstoque.any((m) => m.id == 'mov-antigo-quitado'),
        isTrue,
      );
    });

    test(
        'Busca humana encontra "Coca Coca Zero" ao digitar "Coca zero" e reconhece datas dd/mm e dd/mm/aaaa',
        () {
      const coca = ItemLoja(id: '1', nome: 'Coca Coca Zero', preco: '7,00');
      const suco = ItemLoja(id: '2', nome: 'Suco de Laranja', preco: '8,00');
      final encontrados = NovaVendaBuscaHelper.filtrarItens(
        termo: 'Coca zero',
        itensDisponiveis: const [coca, suco],
        categoriasEncontradas: const [],
      );
      expect(encontrados.map((e) => e.id).toList(), ['1']);

      final dataDiaMes = TextoUtils.extrairFiltroDataHumana('3/12');
      expect(dataDiaMes, isNotNull);
      expect(
        TextoUtils.correspondeDataHumana(DateTime(2026, 12, 3, 14, 30), dataDiaMes!),
        isTrue,
      );
      expect(
        TextoUtils.correspondeDataHumana(DateTime(2026, 12, 4, 14, 30), dataDiaMes),
        isFalse,
      );

      final dataCompleta = TextoUtils.extrairFiltroDataHumana('03/12/2026');
      expect(dataCompleta, isNotNull);
      expect(
        TextoUtils.correspondeDataHumana(DateTime(2026, 12, 3, 22, 0), dataCompleta!),
        isTrue,
      );
      expect(
        TextoUtils.correspondeDataHumana(DateTime(2025, 12, 3, 22, 0), dataCompleta),
        isFalse,
      );
    });
  });
}
