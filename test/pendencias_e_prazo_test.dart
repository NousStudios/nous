import 'package:flutter_test/flutter_test.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/services/impressao/impressao_utils.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/relatorios/pdf_formatacao_util.dart';
import 'package:nous/src/features/pdv/views/widgets/financeiro/financeiro_operacoes_helper.dart';

void main() {
  group('Pendências Agrupadas e Formas de Pagamento no Financeiro', () {
    test(
        'Múltiplos pedidos a prazo do mesmo cliente devem ser agrupados somando o total devido e indicando o último pedido',
        () {
      final dataAntiga = DateTime(2026, 10, 13, 11, 30);
      final dataRecente = DateTime(2026, 10, 13, 13, 15);

      final pedido1 = PedidoLoja(
        id: 'ped-1',
        numero: 101,
        clienteId: 'cli-joao',
        clienteNome: 'João da Marmita',
        produtoNome: 'Marmitex P',
        dataHora: dataAntiga,
        valor: 20.0,
        status: StatusPedido.concluido,
        formaPagamento: 'À Prazo',
        quitado: false,
        valorPago: 0.0,
      );

      final pedido2 = PedidoLoja(
        id: 'ped-2',
        numero: 108,
        clienteId: 'cli-joao',
        clienteNome: 'João da Marmita',
        produtoNome: 'Marmitex G + Refrigerante',
        dataHora: dataRecente,
        valor: 35.0,
        status: StatusPedido.concluido,
        formaPagamento: 'À Prazo',
        quitado: false,
        valorPago: 0.0,
      );

      final pedidos = [pedido1, pedido2];

      // Lógica de agrupamento espelhada da UI
      final abertos = pedidos.where((p) => p.aPrazoEmAberto).toList();
      final grupos = <String, List<PedidoLoja>>{};
      for (final p in abertos) {
        final chave = (p.clienteId != null && p.clienteId!.trim().isNotEmpty)
            ? 'id:${p.clienteId!.trim()}'
            : 'nome:${p.clienteNome.trim().toLowerCase()}';
        grupos.putIfAbsent(chave, () => []).add(p);
      }

      expect(grupos.length, 1);
      final grupoJoao = grupos['id:cli-joao']!;
      expect(grupoJoao.length, 2);

      grupoJoao.sort((a, b) => b.dataHora.compareTo(a.dataHora));
      final ultimo = grupoJoao.first;
      final totalDevido =
          grupoJoao.fold<double>(0.0, (s, p) => s + p.valorRestante);

      // O último pedido deve ser o pedido #108
      expect(ultimo.numero, 108);
      expect(ultimo.dataHora, dataRecente);
      // O total devido deve ser R$ 55,00 (20 + 35)
      expect(totalDevido, 55.0);
    });

    test(
        'Contabilização de Entradas por forma de pagamento soma valor de vendas à prazo corretamente',
        () {
      final vendasConcluidas = [
        PedidoLoja(
          id: 'v1',
          numero: 1,
          clienteNome: 'Cliente Pix',
          produtoNome: 'Marmita',
          dataHora: DateTime.now(),
          valor: 25.0,
          status: StatusPedido.concluido,
          formaPagamento: 'Pix',
          quitado: true,
          valorPago: 25.0,
        ),
        PedidoLoja(
          id: 'v2',
          numero: 2,
          clienteId: 'cli-1',
          clienteNome: 'Cliente Prazo',
          produtoNome: 'Marmita à prazo',
          dataHora: DateTime.now(),
          valor: 30.0,
          status: StatusPedido.concluido,
          formaPagamento: 'À Prazo',
          quitado: false,
          valorPago: 0.0,
        ),
      ];

      double entradasPorForma(String forma) {
        var soma = 0.0;
        final ehPrazo = forma.trim().toLowerCase() == 'à prazo' ||
            forma.trim().toLowerCase() == 'a prazo';
        for (final venda in vendasConcluidas) {
          for (final p in venda.todosPagamentos) {
            final pEhPrazo = p.forma.trim().toLowerCase() == 'à prazo' ||
                p.forma.trim().toLowerCase() == 'a prazo' ||
                p.forma.toLowerCase().contains('prazo');
            if (ehPrazo && pEhPrazo) {
              soma += p.valor;
            } else if (!ehPrazo &&
                !pEhPrazo &&
                p.forma.trim().toLowerCase() == forma.trim().toLowerCase()) {
              soma += p.valor;
            }
          }
        }
        return soma;
      }

      expect(entradasPorForma('Pix'), 25.0);
      expect(entradasPorForma('À Prazo'), 30.0);
      expect(entradasPorForma('Dinheiro'), 0.0);
    });

    test(
        'Quitar pedido a prazo zera valor restante e marca quitado como true',
        () {
      final pedidoOriginal = PedidoLoja(
        id: 'ped-fiado',
        numero: 99,
        clienteId: 'cli-99',
        clienteNome: 'Trabalhador Local',
        produtoNome: 'Almoço',
        dataHora: DateTime.now(),
        valor: 22.50,
        status: StatusPedido.concluido,
        formaPagamento: 'À Prazo',
        quitado: false,
        valorPago: 0.0,
      );

      expect(pedidoOriginal.aPrazoEmAberto, isTrue);
      expect(pedidoOriginal.valorRestante, 22.50);

      final pedidoQuitado = pedidoOriginal.copyWith(
        quitado: true,
        valorPago: pedidoOriginal.valor,
      );

      expect(pedidoQuitado.quitado, isTrue);
      expect(pedidoQuitado.valorRestante, 0.0);
      expect(pedidoQuitado.aPrazoEmAberto, isFalse);
    });

    test(
        'Abate de dívida atualiza atualizadaEm e nunca ressurge ao mesclar com versão antiga ou timestamp mais recente',
        () {
      final ontem = DateTime(2026, 12, 1, 10, 0);
      final pedidoAntesDoAbate = PedidoLoja(
        id: 'ped-abate-1',
        numero: 201,
        clienteId: 'cli-maria',
        clienteNome: 'Maria Silva',
        produtoNome: 'Almoço',
        dataHora: ontem,
        valor: 100.0,
        status: StatusPedido.concluido,
        formaPagamento: 'À Prazo',
        quitado: false,
        valorPago: 0.0,
        atualizadaEm: DateTime(2026, 12, 1, 12, 0),
      );

      final listaAposAbate = aplicarPagamentoAPrazo(
        [pedidoAntesDoAbate],
        'cli-maria',
        40.0,
        clienteNome: 'Maria Silva',
      );
      final pedidoAbatido = listaAposAbate.first;

      expect(pedidoAbatido.valorPago, 40.0);
      expect(pedidoAbatido.valorRestante, 60.0);
      expect(pedidoAbatido.quitado, isFalse);
      expect(pedidoAbatido.atualizadaEm, isNotNull);
      expect(
        pedidoAbatido.atualizadaEm!.isAfter(pedidoAntesDoAbate.atualizadaEm!),
        isTrue,
      );

      // Simula uma versão obsoleta vinda de outro aparelho/cache com timestamp artificialmente maior
      final versaoObsoletaComTimestampMaior = pedidoAntesDoAbate.copyWith(
        atualizadaEm: DateTime(2099, 1, 1),
      );

      final mesclado1 = ConsolidadorLojaLocal.mesclarDoisPedidos(
        versaoObsoletaComTimestampMaior,
        pedidoAbatido,
      );
      final mesclado2 = ConsolidadorLojaLocal.mesclarDoisPedidos(
        pedidoAbatido,
        versaoObsoletaComTimestampMaior,
      );

      expect(mesclado1.valorPago, 40.0);
      expect(mesclado1.valorRestante, 60.0);
      expect(mesclado2.valorPago, 40.0);
      expect(mesclado2.valorRestante, 60.0);

      // Quitação total também nunca pode regredir
      final listaQuitada = aplicarPagamentoAPrazo(
        [pedidoAbatido],
        'cli-maria',
        60.0,
        clienteNome: 'Maria Silva',
      );
      final pedidoQuitado = listaQuitada.first;
      final mescladoQuitado = ConsolidadorLojaLocal.mesclarDoisPedidos(
        pedidoQuitado,
        versaoObsoletaComTimestampMaior,
      );

      expect(mescladoQuitado.quitado, isTrue);
      expect(mescladoQuitado.valorPago, 100.0);
      expect(mescladoQuitado.valorRestante, 0.0);
    });

    test(
        'Cálculo de dívida e abate não misturam clientes homônimos com IDs distintos',
        () {
      final p1 = PedidoLoja(
        id: 'p-1',
        numero: 1,
        clienteId: 'cli-1',
        clienteNome: 'José Souza',
        produtoNome: 'Café',
        dataHora: DateTime(2026, 12, 1, 8, 0),
        valor: 30.0,
        status: StatusPedido.concluido,
        formaPagamento: 'À Prazo',
      );
      final p2 = PedidoLoja(
        id: 'p-2',
        numero: 2,
        clienteId: 'cli-2',
        clienteNome: 'José Souza',
        produtoNome: 'Almoço',
        dataHora: DateTime(2026, 12, 1, 12, 0),
        valor: 50.0,
        status: StatusPedido.concluido,
        formaPagamento: 'À Prazo',
      );
      final pLegadoSemId = PedidoLoja(
        id: 'p-3',
        numero: 3,
        clienteId: null,
        clienteNome: 'Jose Souza', // sem acento
        produtoNome: 'Suco',
        dataHora: DateTime(2026, 12, 1, 14, 0),
        valor: 10.0,
        status: StatusPedido.concluido,
        formaPagamento: 'À Prazo',
      );

      final pedidos = [p1, p2, pLegadoSemId];
      // cli-1 deve ver p1 (30) + pLegadoSemId (10) = 40, nunca p2 (50)
      expect(
        PedidoLoja.calcularDividaCliente(
          pedidos,
          clienteId: 'cli-1',
          clienteNome: 'José Souza',
        ),
        40.0,
      );
      // cli-2 deve ver p2 (50) + pLegadoSemId (10) = 60, nunca p1 (30)
      expect(
        PedidoLoja.calcularDividaCliente(
          pedidos,
          clienteId: 'cli-2',
          clienteNome: 'José Souza',
        ),
        60.0,
      );
    });

    test(
        'Vendas mistas com troco, Cartão de Crédito/Débito e recebimentos de fiado são contabilizados corretamente no Financeiro e Caixa',
        () {
      final hoje = DateTime(2026, 12, 2, 10, 0);
      final ontem = DateTime(2026, 12, 1, 15, 0);
      final inicioHoje = DateTime(2026, 12, 2, 0, 0);
      final fimHoje = DateTime(2026, 12, 2, 23, 59, 59);

      // 1. Venda mista de R$ 100 paga com R$ 60 Pix + R$ 50 Dinheiro (troco R$ 10)
      final vendaMista = PedidoLoja(
        id: 'v-mista',
        numero: 10,
        clienteNome: 'Cliente Misto',
        produtoNome: 'Combo',
        dataHora: hoje,
        valor: 100.0,
        status: StatusPedido.concluido,
        pagamentosExtras: const [
          PagamentoParcial(forma: 'Pix', valor: 60.0),
          PagamentoParcial(forma: 'Dinheiro', valor: 50.0),
        ],
        troco: 10.0,
        quitado: true,
        valorPago: 100.0,
      );

      // 2. Venda de mesa gravada como "Cartão de Crédito"
      final vendaCartao = PedidoLoja(
        id: 'v-cartao',
        numero: 11,
        clienteNome: 'Mesa 1',
        produtoNome: 'Jantar',
        dataHora: hoje,
        valor: 80.0,
        status: StatusPedido.concluido,
        formaPagamento: 'Cartão de Crédito',
        quitado: true,
        valorPago: 80.0,
      );

      // 3. Pedido novo (autoatendimento não confirmado) não deve entrar no Caixa
      final pedidoNovo = PedidoLoja(
        id: 'v-novo',
        numero: 12,
        clienteNome: 'Online',
        produtoNome: 'Lanche',
        dataHora: hoje,
        valor: 45.0,
        status: StatusPedido.novo,
        formaPagamento: 'Dinheiro',
      );

      // 4. Venda À Prazo de ontem abatida hoje via Pix (R$ 30)
      final vendaFiadoOntem = PedidoLoja(
        id: 'v-fiado-ontem',
        numero: 9,
        clienteId: 'cli-ana',
        clienteNome: 'Ana',
        produtoNome: 'Marmita',
        dataHora: ontem,
        valor: 50.0,
        status: StatusPedido.concluido,
        formaPagamento: 'À Prazo',
        quitado: false,
        valorPago: 0.0,
      );
      final vendaFiadoAbatidaHoje = aplicarPagamentoAPrazo(
        [vendaFiadoOntem],
        'cli-ana',
        30.0,
        clienteNome: 'Ana',
        formaPagamento: 'Pix',
        dataPagamento: hoje,
      ).first;

      final vendasHoje = [vendaMista, vendaCartao];
      final todosPedidos = [
        vendaMista,
        vendaCartao,
        pedidoNovo,
        vendaFiadoAbatidaHoje,
      ];

      final pixHoje = FinanceiroOperacoesHelper.calcularEntradasPorForma(
        vendasHoje,
        'Pix',
        pedidosComFiado: todosPedidos,
        desde: inicioHoje,
        ate: fimHoje,
      );
      final dinheiroHoje = FinanceiroOperacoesHelper.calcularEntradasPorForma(
        vendasHoje,
        'Dinheiro',
        pedidosComFiado: todosPedidos,
        desde: inicioHoje,
        ate: fimHoje,
      );
      final creditoHoje = FinanceiroOperacoesHelper.calcularEntradasPorForma(
        vendasHoje,
        'Crédito',
        pedidosComFiado: todosPedidos,
        desde: inicioHoje,
        ate: fimHoje,
      );
      final totalEntradasHoje = FinanceiroOperacoesHelper.calcularTotalEntradas(
        vendasHoje,
        pedidosComFiado: todosPedidos,
        desde: inicioHoje,
        ate: fimHoje,
      );

      // Pix: 60 da venda mista + 30 do abate de fiado hoje = 90
      expect(pixHoje, 90.0);
      // Dinheiro: 50 - 10 troco = 40
      expect(dinheiroHoje, 40.0);
      // Crédito: 80 ("Cartão de Crédito")
      expect(creditoHoje, 80.0);
      // Total entradas: 90 + 40 + 80 = 210 (não infla com troco nem soma À Prazo)
      expect(totalEntradasHoje, 210.0);

      // Caixa do turno de hoje: deve somar Dinheiro=40, Eletrônico=140, ignorar pedidoNovo
      final vendasTurno = FinanceiroOperacoesHelper.calcularVendasTurno(
        todosPedidos,
        inicioHoje,
      );
      expect(vendasTurno.dinheiro, 40.0);
      expect(vendasTurno.eletronico, 140.0);
      expect(vendasTurno.aPrazo, 0.0);

      // obterUltimoTurno deve escolher o mais recente independente da ordem
      final turnoAntigo = TurnoCaixa(
        id: 't1',
        dataAbertura: ontem,
        saldoInicial: 50.0,
        abertoPorCpf: '1',
        abertoPorNome: 'Op',
      );
      final turnoRecente = TurnoCaixa(
        id: 't2',
        dataAbertura: hoje,
        saldoInicial: 100.0,
        abertoPorCpf: '1',
        abertoPorNome: 'Op',
      );
      expect(
        FinanceiroOperacoesHelper.obterUltimoTurno([turnoRecente, turnoAntigo])
            ?.id,
        't2',
      );
    });

    test('Comanda térmica e PDF exibem Saldo devedor apenas quando marcado e > 0',
        () {
      const cli = Cliente(
        id: 'cli-div',
        nome: 'Carlos',
        telefone: '11999990000',
      );

      final comDivida = ImpressaoUtils.dadosDoCliente(
        cli,
        ['telefone', 'divida'],
        dividaCliente: 45.5,
      );
      expect(comDivida.any((e) => e.key == 'Saldo devedor'), isTrue);
      expect(
        comDivida.firstWhere((e) => e.key == 'Saldo devedor').value,
        'R\$ 45,50',
      );

      final semMarcar = ImpressaoUtils.dadosDoCliente(
        cli,
        ['telefone'],
        dividaCliente: 45.5,
      );
      expect(semMarcar.any((e) => e.key == 'Saldo devedor'), isFalse);

      final pdfDivida = PdfFormatacaoUtil.dadosDoCliente(
        cli,
        ['divida'],
        dividaCliente: 0.0,
      );
      expect(pdfDivida, isEmpty);
    });
  });
}
