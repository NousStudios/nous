import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/impressao_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/sincronizador_financeiro_rede.dart';
import 'package:nous/src/features/pdv/views/widgets/financeiro/financeiro_operacoes_helper.dart';

typedef DadosPeriodoFinanceiro = ({
  List<PedidoLoja> pedidos,
  List<MovimentoEstoque> movimentos,
  List<PagamentoFuncionario> pagamentos,
  List<GastoDiario> gastos,
  List<TurnoCaixa> turnos,
});

/// Helper para carga de dados multi-tabela do período financeiro, filtragem de vendas
/// e ações de impressão/exportação (PDF e DRE).
class FinanceiroAcoesHelper {
  FinanceiroAcoesHelper._();

  static Future<DadosPeriodoFinanceiro?> carregarDadosLocaisPeriodo({
    required BuildContext context,
    required String lojaId,
    required DateTime? desde,
    required DateTime? ate,
    required bool Function() deveContinuar,
  }) async {
    final pdv = context.read<PdvProvider>();
    final movimentosSqlite = await pdv.obterHistoricoMovimentosPaginado(
      lojaId: lojaId,
      limite: null,
      dataInicio: desde,
      dataFim: ate,
    );
    final pagamentosSqlite = await pdv.obterHistoricoPagamentosPaginado(
      lojaId: lojaId,
      limite: null,
      dataInicio: desde,
      dataFim: ate,
    );
    final gastosSqlite = await pdv.obterHistoricoGastosDiariosPaginado(
      lojaId: lojaId,
      limite: null,
      dataInicio: desde,
      dataFim: ate,
    );

    final pedidosAcumulados = <PedidoLoja>[];
    if (desde != null || ate != null) {
      final lote = await pdv.obterHistoricoPedidosPaginado(
        lojaId: lojaId,
        limite: null,
        dataInicio: desde,
        dataFim: ate,
      );
      final fiadosNoPeriodo = await pdv.obterPedidosComFiadoNoPeriodo(
        lojaId: lojaId,
        dataInicio: desde,
        dataFim: ate,
      );
      final mapaPeriodo = <String, PedidoLoja>{
        for (final p in lote) p.id: p,
        for (final p in fiadosNoPeriodo) p.id: p,
      };
      pedidosAcumulados.addAll(mapaPeriodo.values);
    } else {
      const tamanhoLote = 500;
      var offset = 0;
      while (true) {
        final lote = await pdv.obterHistoricoPedidosPaginado(
          lojaId: lojaId,
          limite: tamanhoLote,
          offset: offset,
        );
        if (!deveContinuar()) return null;
        pedidosAcumulados.addAll(lote);
        if (lote.length < tamanhoLote) break;
        offset += tamanhoLote;
        await Future.delayed(Duration.zero);
      }
    }

    if (!deveContinuar()) return null;
    return (
      pedidos: pedidosAcumulados,
      movimentos: movimentosSqlite,
      pagamentos: pagamentosSqlite,
      gastos: gastosSqlite,
      turnos: const <TurnoCaixa>[],
    );
  }

  static Future<DadosPeriodoFinanceiro?> buscarEMesclarRemoto({
    required BuildContext context,
    required String lojaId,
    required DateTime? desde,
    required DateTime? ate,
    required DadosPeriodoFinanceiro local,
  }) async {
    final cpfRemetente = context.read<AuthProvider>().contaAtual?.cpf ?? '';
    final remoto = await SincronizadorFinanceiroRede.buscarEMesclarPeriodoDoBalcao(
      lojaId: lojaId,
      cpfRemetente: cpfRemetente,
      desde: desde,
      ate: ate,
    );
    if (remoto == null) return null;

    final mapaPed = <String, PedidoLoja>{
      for (final p in local.pedidos) p.id: p,
      for (final p in remoto.pedidos) p.id: p,
    };
    final mapaMov = <String, MovimentoEstoque>{
      for (final m in local.movimentos) m.id: m,
      for (final m in remoto.movimentos) m.id: m,
    };
    final mapaPag = <String, PagamentoFuncionario>{
      for (final p in local.pagamentos) p.id: p,
      for (final p in remoto.pagamentos) p.id: p,
    };
    final mapaGas = <String, GastoDiario>{
      for (final g in local.gastos) g.id: g,
      for (final g in remoto.gastosDiarios) g.id: g,
    };
    return (
      pedidos: mapaPed.values.toList(),
      movimentos: mapaMov.values.toList(),
      pagamentos: mapaPag.values.toList(),
      gastos: mapaGas.values.toList(),
      turnos: remoto.turnosCaixa,
    );
  }

  static Loja? mesclarLojaComDadosDoPeriodo({
    required Loja? loja,
    required List<MovimentoEstoque> movimentosPeriodoBanco,
    required List<PagamentoFuncionario> pagamentosPeriodoBanco,
    required List<GastoDiario> gastosPeriodoBanco,
    required List<TurnoCaixa> turnosPeriodoBanco,
  }) {
    if (loja == null) return null;
    final mapaMov = <String, MovimentoEstoque>{
      for (final m in movimentosPeriodoBanco) m.id: m,
      for (final m in loja.movimentosEstoque) m.id: m,
    };
    final mapaPag = <String, PagamentoFuncionario>{
      for (final p in pagamentosPeriodoBanco) p.id: p,
      for (final p in loja.pagamentosFuncionarios) p.id: p,
    };
    final mapaGastos = <String, GastoDiario>{
      for (final g in gastosPeriodoBanco) g.id: g,
      for (final g in loja.gastosDiarios) g.id: g,
    };
    final mapaTurnos = <String, TurnoCaixa>{
      for (final t in turnosPeriodoBanco) t.id: t,
      for (final t in loja.turnosCaixa) t.id: t,
    };
    return loja.copyWith(
      movimentosEstoque: mapaMov.values.toList()
        ..sort((a, b) => b.dataHora.compareTo(a.dataHora)),
      pagamentosFuncionarios: mapaPag.values.toList()
        ..sort((a, b) => b.dataHora.compareTo(a.dataHora)),
      gastosDiarios: mapaGastos.values.toList()
        ..sort((a, b) => b.dataHora.compareTo(a.dataHora)),
      turnosCaixa: mapaTurnos.values.toList()
        ..sort((a, b) => b.dataAbertura.compareTo(a.dataAbertura)),
    );
  }

  static List<PedidoLoja> todosPedidosDisponiveis({
    required Loja? loja,
    required List<PedidoLoja> fallbackPedidos,
    required List<PedidoLoja> pedidosPeriodoBanco,
  }) {
    final memoria = loja?.pedidosLoja ?? fallbackPedidos;
    final mapa = <String, PedidoLoja>{
      for (final p in pedidosPeriodoBanco)
        if (!p.excluido) p.id: p,
    };
    for (final p in memoria) {
      if (p.excluido) {
        mapa.remove(p.id);
      } else {
        mapa[p.id] = p;
      }
    }
    return mapa.values.toList()..sort((a, b) => b.dataHora.compareTo(a.dataHora));
  }

  static List<PedidoLoja> filtrarVendas({
    required List<PedidoLoja> todosPedidos,
    required DateTime? desde,
    required DateTime? ate,
    required String? formaFiltroVendas,
    required String termoBusca,
  }) {
    final termo = termoBusca.trim().toLowerCase().replaceAll('#', '');
    return todosPedidos.where((p) {
      if (p.status == StatusPedido.cancelado) return false;
      if (desde != null && p.dataHora.isBefore(desde)) return false;
      if (ate != null && p.dataHora.isAfter(ate)) return false;
      if (formaFiltroVendas != null &&
          !p.todosPagamentos.any(
            (pag) => PedidoLoja.mesmaFormaPagamento(pag.forma, formaFiltroVendas),
          )) {
        return false;
      }
      if (termo.isEmpty) return true;
      final numero = p.numero.toString().padLeft(4, '0');
      final formas =
          p.todosPagamentos.map((pag) => pag.forma.toLowerCase()).join(' ');
      return p.clienteNome.toLowerCase().contains(termo) ||
          p.produtoNome.toLowerCase().contains(termo) ||
          formas.contains(termo) ||
          p.comanda.toLowerCase().contains(termo) ||
          numero.contains(termo);
    }).toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
  }

  static List<GastoDiario> _gastosDoPeriodo(
    Loja loja,
    DateTime? desde,
    DateTime? ate,
  ) =>
      loja.gastosDiarios.where((g) {
        if (desde != null && g.dataHora.isBefore(desde)) return false;
        if (ate != null && g.dataHora.isAfter(ate)) return false;
        return true;
      }).toList();

  static Future<void> imprimir({
    required Loja loja,
    required String rotuloPeriodo,
    required List<PedidoLoja> vendasConcluidas,
    required List<PedidoLoja> pedidosAceitos,
    required List<PedidoLoja> todosPedidos,
    required DateTime? desde,
    required DateTime? ate,
    required bool desconsiderarQuitacoesDividas,
    required bool contarEstoque,
  }) =>
      ImpressaoService.imprimirFinanceiro(
        config: loja.configuracoesImpressora,
        loja: loja,
        periodo: rotuloPeriodo,
        vendas: vendasConcluidas,
        pedidosAceitos: pedidosAceitos,
        pedidosComFiado:
            desconsiderarQuitacoesDividas ? const <PedidoLoja>[] : todosPedidos,
        desde: desde,
        ate: ate,
        pagamentos: FinanceiroOperacoesHelper.obterPagamentosDoPeriodo(
          loja: loja,
          desde: desde,
          ate: ate,
        ),
        movimentos: FinanceiroOperacoesHelper.obterMovimentosDoPeriodo(
          loja: loja,
          desde: desde,
          ate: ate,
        ),
        gastos: _gastosDoPeriodo(loja, desde, ate),
        saidaEstoque: FinanceiroOperacoesHelper.obterSaidaEstoquePagaDoPeriodo(
          loja: loja,
          desde: desde,
          ate: ate,
        ),
        contarEstoque: contarEstoque,
      );

  static Future<String?> exportarPdf({
    required Loja loja,
    required String rotuloPeriodo,
    required List<PedidoLoja> vendasConcluidas,
    required List<PedidoLoja> pedidosAceitos,
    required DateTime? desde,
    required DateTime? ate,
    required bool contarEstoque,
  }) =>
      ImpressaoService.exportarFinanceiroPDF(
        loja: loja,
        periodo: rotuloPeriodo,
        rodape: loja.configuracoesImpressora.rodape,
        vendas: vendasConcluidas,
        pedidosAceitos: pedidosAceitos,
        pagamentos: FinanceiroOperacoesHelper.obterPagamentosDoPeriodo(
          loja: loja,
          desde: desde,
          ate: ate,
        ),
        movimentos: FinanceiroOperacoesHelper.obterMovimentosDoPeriodo(
          loja: loja,
          desde: desde,
          ate: ate,
        ),
        gastos: _gastosDoPeriodo(loja, desde, ate),
        saidaEstoque: FinanceiroOperacoesHelper.obterSaidaEstoquePagaDoPeriodo(
          loja: loja,
          desde: desde,
          ate: ate,
        ),
        contarEstoque: contarEstoque,
      );

  static Future<String?> exportarDrePdf({
    required Loja loja,
    required String rotuloPeriodo,
    required List<PedidoLoja> vendasConcluidas,
    required List<PedidoLoja> todosPedidos,
    required DateTime? desde,
    required DateTime? ate,
    required bool desconsiderarQuitacoesDividas,
  }) {
    final pedidosComFiadoEfetivos =
        desconsiderarQuitacoesDividas ? const <PedidoLoja>[] : todosPedidos;
    final receita = FinanceiroOperacoesHelper.calcularTotalEntradas(
      vendasConcluidas,
      pedidosComFiado: pedidosComFiadoEfetivos,
      desde: desde,
      ate: ate,
    );
    final cmv = FinanceiroOperacoesHelper.obterSaidaEstoquePagaDoPeriodo(
      loja: loja,
      desde: desde,
      ate: ate,
    );
    final lucroBruto = receita - cmv;
    final margemBruta = receita > 0 ? (lucroBruto / receita * 100) : 0.0;
    final pagamentos = FinanceiroOperacoesHelper.obterPagamentosDoPeriodo(
      loja: loja,
      desde: desde,
      ate: ate,
    );
    final despesasPessoal =
        FinanceiroOperacoesHelper.obterTotalPagamentosPagos(pagamentos);
    final gastosOperacionais = FinanceiroOperacoesHelper.obterTotalGastosPagos(
      _gastosDoPeriodo(loja, desde, ate),
    );
    final resultadoLiquido = lucroBruto - despesasPessoal - gastosOperacionais;
    final margemLiquida =
        receita > 0 ? (resultadoLiquido / receita * 100) : 0.0;

    return ImpressaoService.exportarDREPDF(
      loja: loja,
      periodo: rotuloPeriodo,
      receita: receita,
      cmv: cmv,
      lucroBruto: lucroBruto,
      margemBruta: margemBruta,
      despesasPessoal: despesasPessoal,
      gastosOperacionais: gastosOperacionais,
      resultadoLiquido: resultadoLiquido,
      margemLiquida: margemLiquida,
      rodape: loja.configuracoesImpressora.rodape,
    );
  }
}
