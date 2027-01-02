import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/views/widgets/financeiro/financeiro_operacoes_helper.dart';
import 'package:nous/src/features/pdv/views/widgets/financeiro/seletor_periodo_financeiro_widget.dart';

/// Bloco que renderiza o dashboard de métricas do período selecionado:
/// Faturamento, Quantidade de Vendas, Ticket Médio, Saldo do Caixa e Pedidos em Aberto.
class BlocoResumoOperacionalWidget extends StatelessWidget {
  final AppTheme theme;
  final Loja? loja;
  final PeriodoFinanceiro periodo;
  final DateTime? desde;
  final DateTime? ate;
  final bool ehDiaUnico;
  final String rotuloPeriodoAtual;
  final BoxDecoration decoracaoBloco;
  final String Function(double v) valorFormatado;
  final double Function(String forma) entradasPorForma;
  final List<GastoDiario> gastosDiarios;
  final List<PedidoLoja>? pedidosPeriodo;
  final double? totalEntradasReais;
  final bool desconsiderarQuitacoesDividas;
  final ValueChanged<bool>? onToggleDesconsiderarQuitacoesDividas;

  const BlocoResumoOperacionalWidget({
    super.key,
    required this.theme,
    required this.loja,
    required this.periodo,
    required this.desde,
    required this.ate,
    required this.ehDiaUnico,
    required this.rotuloPeriodoAtual,
    required this.decoracaoBloco,
    required this.valorFormatado,
    required this.entradasPorForma,
    this.gastosDiarios = const [],
    this.pedidosPeriodo,
    this.totalEntradasReais,
    this.desconsiderarQuitacoesDividas = false,
    this.onToggleDesconsiderarQuitacoesDividas,
  });

  Widget _itemMetricaResumo({
    required IconData icone,
    required String rotulo,
    required String valor,
    bool destaque = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: destaque
              ? theme.textColor.withValues(alpha: 0.35)
              : theme.borderColor.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icone, size: 14, color: theme.secondaryTextColor),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  rotulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.getTextStyle(
                    fontSize: 11,
                    color: theme.secondaryTextColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            valor,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.getTextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loja == null) return const SizedBox.shrink();

    final todosPedidos = pedidosPeriodo ?? loja!.pedidosLoja;

    final pedidosPeriodoConcluidos = todosPedidos.where((p) {
      final elegivel = p.status == StatusPedido.concluido ||
          (p.status == StatusPedido.aceito &&
              (p.quitado || p.valorPago > 0.005));
      if (!elegivel) return false;
      if (desde != null && p.dataHora.isBefore(desde!)) return false;
      if (ate != null && p.dataHora.isAfter(ate!)) return false;
      return true;
    }).toList();

    final pedidosPeriodoEmAberto = todosPedidos.where((p) {
      if (p.status == StatusPedido.cancelado) return false;
      if (p.status == StatusPedido.aceito && !p.quitado) {
        if (desde != null && p.dataHora.isBefore(desde!)) return false;
        if (ate != null && p.dataHora.isAfter(ate!)) return false;
        return true;
      }
      if (p.status == StatusPedido.concluido && p.aPrazoEmAberto) {
        if (desde != null && p.dataHora.isBefore(desde!)) return false;
        if (ate != null && p.dataHora.isAfter(ate!)) return false;
        return true;
      }
      return false;
    }).toList();

    final totalVendas = pedidosPeriodoConcluidos.length;
    final valorVendasPeriodo = pedidosPeriodoConcluidos.fold<double>(
      0.0,
      (soma, p) => soma + p.valor,
    );
    final faturamento = totalEntradasReais ?? valorVendasPeriodo;
    final totalEmAberto = pedidosPeriodoEmAberto.fold<double>(
      0.0,
      (soma, p) => soma + p.valorRestante,
    );
    final ticketMedio =
        totalVendas == 0 ? 0.0 : valorVendasPeriodo / totalVendas;
    final totalGastosDeclarados =
        FinanceiroOperacoesHelper.obterTotalGastosPagos(gastosDiarios);
    final saldoOperacional = faturamento - totalGastosDeclarados;

    // Cálculo do Total Devido (Passivo pendente no período: diárias, compras estoque, gastos avulsos)
    bool dentroDoPeriodo(DateTime data) {
      if (desde != null && data.isBefore(desde!)) return false;
      if (ate != null && data.isAfter(ate!)) return false;
      return true;
    }

    final pagamentosDevidos = loja!.pagamentosFuncionarios
        .where((p) =>
            !p.excluido &&
            dentroDoPeriodo(p.dataHora) &&
            !FinanceiroOperacoesHelper.despesaPaga(p.pago, p.formaPagamento))
        .fold<double>(0.0, (s, p) => s + p.valor);

    final comprasEstoqueDevidas = loja!.movimentosEstoque
        .where((m) =>
            !m.excluido &&
            dentroDoPeriodo(m.dataHora) &&
            !FinanceiroOperacoesHelper.despesaPaga(m.pago, m.formaPagamento))
        .fold<double>(0.0, (s, m) => s + m.custoTotal);

    final gastosDiariosDevidos = gastosDiarios
        .where((g) =>
            !g.excluido &&
            !FinanceiroOperacoesHelper.despesaPaga(g.pago, g.formaPagamento))
        .fold<double>(0.0, (s, g) => s + g.valor);

    final totalDevido =
        pagamentosDevidos + comprasEstoqueDevidas + gastosDiariosDevidos;

    final ehFretes = loja?.ehFretesEViagens ?? false;
    final String tituloBloco;
    final String rotuloVendas;
    final String rotuloAReceber;

    if (periodo == PeriodoFinanceiro.hoje) {
      tituloBloco = 'Resumo Operacional do Dia';
      rotuloVendas = ehFretes ? 'Rotas Hoje' : 'Vendas Hoje';
      rotuloAReceber = 'A receber hoje';
    } else if (ehDiaUnico) {
      tituloBloco = 'Resumo Operacional do Dia ($rotuloPeriodoAtual)';
      rotuloVendas = ehFretes ? 'Rotas do Dia' : 'Vendas do Dia';
      rotuloAReceber = 'A receber no dia';
    } else {
      tituloBloco = 'Resumo Operacional ($rotuloPeriodoAtual)';
      rotuloVendas = ehFretes ? 'Rotas no Período' : 'Vendas no Período';
      rotuloAReceber = 'A receber no período';
    }

    double saldoEmDinheiro = 0.0;
    final bool caixaAberto;

    if (periodo == PeriodoFinanceiro.hoje) {
      final turnoAberto = loja!.turnosCaixa
          .where((t) => t.aberto && !t.excluido)
          .firstOrNull;
      caixaAberto = turnoAberto != null;
      if (turnoAberto != null) {
        final vendasTurno = FinanceiroOperacoesHelper.calcularVendasTurno(
          todosPedidos,
          turnoAberto.dataAbertura,
        );
        saldoEmDinheiro = turnoAberto.saldoInicial +
            turnoAberto.totalSuprimentos -
            turnoAberto.totalSangrias +
            vendasTurno.dinheiro;
        if (saldoEmDinheiro < 0) saldoEmDinheiro = 0.0;
      } else {
        final ultimoTurno =
            FinanceiroOperacoesHelper.obterUltimoTurno(loja!.turnosCaixa);
        if (ultimoTurno != null && ultimoTurno.saldoFinalInformado != null) {
          saldoEmDinheiro = ultimoTurno.saldoFinalInformado!;
        }
      }
    } else {
      final turnosDoPeriodo = loja!.turnosCaixa.where((t) {
        if (t.excluido) return false;
        if (desde != null && t.dataAbertura.isBefore(desde!)) return false;
        if (ate != null && t.dataAbertura.isAfter(ate!)) return false;
        return true;
      }).toList();

      final turnoAbertoPeriodo =
          turnosDoPeriodo.where((t) => t.aberto).firstOrNull;
      caixaAberto = turnoAbertoPeriodo != null;

      final turnoRef = turnoAbertoPeriodo ??
          FinanceiroOperacoesHelper.obterUltimoTurno(turnosDoPeriodo);
      if (turnoRef != null) {
        if (turnoRef.aberto) {
          final vendasTurno = FinanceiroOperacoesHelper.calcularVendasTurno(
            todosPedidos,
            turnoRef.dataAbertura,
          );
          saldoEmDinheiro = turnoRef.saldoInicial +
              turnoRef.totalSuprimentos -
              turnoRef.totalSangrias +
              vendasTurno.dinheiro;
        } else if (turnoRef.saldoFinalInformado != null) {
          saldoEmDinheiro = turnoRef.saldoFinalInformado!;
        } else {
          saldoEmDinheiro = entradasPorForma('Dinheiro');
        }
      } else {
        saldoEmDinheiro = entradasPorForma('Dinheiro');
      }
      if (saldoEmDinheiro < 0) saldoEmDinheiro = 0.0;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: decoracaoBloco,
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.dashboard_outlined, size: 20, color: theme.textColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tituloBloco,
                  style: theme.getTextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: theme.textColor,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: caixaAberto
                      ? theme.borderColor.withValues(alpha: 0.25)
                      : theme.dangerColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: caixaAberto ? theme.borderColor : theme.dangerColor,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      caixaAberto ? Icons.lock_open : Icons.lock_outline,
                      size: 13,
                      color: caixaAberto ? theme.textColor : theme.dangerColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      caixaAberto ? 'Caixa Aberto' : 'Caixa Fechado',
                      style: theme.getTextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: caixaAberto ? theme.textColor : theme.dangerColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _itemMetricaResumo(
                  icone: Icons.attach_money,
                  rotulo: 'Faturamento',
                  valor: valorFormatado(faturamento),
                  destaque: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _itemMetricaResumo(
                  icone: Icons.receipt_long_outlined,
                  rotulo: rotuloVendas,
                  valor: '$totalVendas',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _itemMetricaResumo(
                  icone: Icons.trending_up,
                  rotulo: ehFretes ? 'Média por Rota' : 'Ticket Médio',
                  valor: valorFormatado(ticketMedio),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _itemMetricaResumo(
                  icone: Icons.point_of_sale_outlined,
                  rotulo: 'Saldo Caixa (Dinheiro)',
                  valor: valorFormatado(saldoEmDinheiro),
                ),
              ),
            ],
          ),
          if (onToggleDesconsiderarQuitacoesDividas != null) ...[
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => onToggleDesconsiderarQuitacoesDividas!(
                !desconsiderarQuitacoesDividas,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: Checkbox(
                        value: desconsiderarQuitacoesDividas,
                        onChanged: (valor) =>
                            onToggleDesconsiderarQuitacoesDividas!(
                          valor ?? false,
                        ),
                        activeColor: theme.buttonColor,
                        checkColor: theme.buttonTextColor,
                        side: BorderSide(color: theme.borderColor),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Desconsiderar quitações de dívidas',
                        style: theme.getTextStyle(
                          fontSize: 12,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (totalGastosDeclarados > 0) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _itemMetricaResumo(
                    icone: Icons.shopping_basket_outlined,
                    rotulo: 'Gastos Declarados',
                    valor: valorFormatado(totalGastosDeclarados),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _itemMetricaResumo(
                    icone: Icons.balance_outlined,
                    rotulo: 'Saldo Operacional',
                    valor:
                        '${saldoOperacional >= 0 ? "+" : ""}${valorFormatado(saldoOperacional)}',
                    destaque: true,
                  ),
                ),
              ],
            ),
          ],
          if (totalDevido > 0 || totalEmAberto > 0) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _itemMetricaResumo(
                    icone: Icons.money_off_csred_outlined,
                    rotulo: 'Total Devido (A Pagar)',
                    valor: valorFormatado(totalDevido),
                    destaque: totalDevido > 0,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _itemMetricaResumo(
                    icone: Icons.pending_actions_outlined,
                    rotulo: 'A Receber (Pedidos)',
                    valor: valorFormatado(totalEmAberto),
                  ),
                ),
              ],
            ),
          ],
          if (pedidosPeriodoEmAberto.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              '$rotuloAReceber (${pedidosPeriodoEmAberto.length} ${pedidosPeriodoEmAberto.length == 1 ? 'pedido em aberto' : 'pedidos em aberto'}): ${valorFormatado(totalEmAberto)}',
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 11,
                color: theme.secondaryTextColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
