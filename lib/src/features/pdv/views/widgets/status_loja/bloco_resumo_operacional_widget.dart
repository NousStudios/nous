import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_pedidos_e_turnos.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/sincronizador_financeiro_rede.dart';
import 'package:nous/src/features/pdv/views/widgets/financeiro/financeiro_operacoes_helper.dart';

/// Card que exibe o resumo operacional e financeiro do dia da loja.
class BlocoResumoOperacionalWidget extends StatefulWidget {
  final String lojaId;
  final AppTheme theme;

  const BlocoResumoOperacionalWidget({
    super.key,
    required this.lojaId,
    required this.theme,
  });

  @override
  State<BlocoResumoOperacionalWidget> createState() =>
      _BlocoResumoOperacionalWidgetState();
}

class _BlocoResumoOperacionalWidgetState
    extends State<BlocoResumoOperacionalWidget> {
  List<PedidoLoja> _pedidosHojeBanco = const [];
  List<TurnoCaixa> _turnosHojeBanco = const [];

  String get lojaId => widget.lojaId;
  AppTheme get theme => widget.theme;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _carregarDadosHoje();
    });
  }

  @override
  void didUpdateWidget(covariant BlocoResumoOperacionalWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lojaId != widget.lojaId) {
      _carregarDadosHoje();
    }
  }

  Future<void> _carregarDadosHoje() async {
    final agora = DateTime.now();
    final hoje = DateTime(agora.year, agora.month, agora.day);
    try {
      final pdv = context.read<PdvProvider>();
      final cpf = context.read<AuthProvider>().contaAtual?.cpf ?? '';
      final lojaAtual = pdv.buscarPorId(lojaId);
      final turnoAberto = lojaAtual?.turnosCaixa
          .where((t) => t.aberto && !t.excluido)
          .firstOrNull;
      final dataInicioPedidos = (turnoAberto != null &&
              turnoAberto.dataAbertura.isBefore(hoje))
          ? turnoAberto.dataAbertura
          : hoje;

      final doDia = await pdv.obterHistoricoPedidosPaginado(
        lojaId: lojaId,
        limite: null,
        dataInicio: dataInicioPedidos,
      );
      final fiados = await PedidosRepositorioLoja.carregarComPagamentosFiado(
        lojaId: lojaId,
        dataInicio: hoje,
      );
      final mapa = <String, PedidoLoja>{
        for (final p in doDia) p.id: p,
      };
      for (final p in fiados) {
        final ant = mapa[p.id];
        mapa[p.id] = ant == null
            ? p
            : ConsolidadorPedidosETurnos.mesclarDoisPedidos(ant, p);
      }
      if (mounted) {
        setState(() => _pedidosHojeBanco = mapa.values.toList());
      }
      final remoto =
          await SincronizadorFinanceiroRede.buscarEMesclarPeriodoDoBalcao(
        lojaId: lojaId,
        cpfRemetente: cpf,
        desde: dataInicioPedidos,
      );
      if (remoto != null && mounted) {
        for (final p in remoto.pedidos) {
          final ant = mapa[p.id];
          mapa[p.id] = ant == null
              ? p
              : ConsolidadorPedidosETurnos.mesclarDoisPedidos(ant, p);
        }
        setState(() {
          _pedidosHojeBanco = mapa.values.toList();
          _turnosHojeBanco = remoto.turnosCaixa;
        });
      }
    } catch (_) {}
  }

  BoxDecoration _decoracaoDoBloco(AppTheme theme) {
    return BoxDecoration(
      color: theme.cardBackgroundColor,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: theme.borderColor),
    );
  }

  Widget _itemMetrica({
    required AppTheme theme,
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
    final pdv = context.watch<PdvProvider>();
    final loja = pdv.buscarPorId(lojaId);
    if (loja == null) return const SizedBox.shrink();

    final agora = DateTime.now();
    final hoje = DateTime(agora.year, agora.month, agora.day);

    final mapaPedidos = <String, PedidoLoja>{
      for (final p in _pedidosHojeBanco)
        if (!p.excluido) p.id: p,
    };
    for (final p in loja.pedidosLoja) {
      if (p.excluido) {
        mapaPedidos.remove(p.id);
      } else {
        final ant = mapaPedidos[p.id];
        mapaPedidos[p.id] = ant == null
            ? p
            : ConsolidadorPedidosETurnos.mesclarDoisPedidos(ant, p);
      }
    }
    final pedidosAtivos = mapaPedidos.values.toList();

    final pedidosHojeConcluidos = pedidosAtivos.where((p) {
      final elegivel = p.status == StatusPedido.concluido ||
          (p.status == StatusPedido.aceito &&
              (p.quitado || p.valorPago > 0.005));
      if (!elegivel) return false;
      final dataPedido =
          DateTime(p.dataHora.year, p.dataHora.month, p.dataHora.day);
      return dataPedido == hoje;
    }).toList();

    final pedidosHojeEmAberto = pedidosAtivos.where((p) {
      if (p.status == StatusPedido.cancelado || p.quitado) return false;
      final emAberto = (p.status == StatusPedido.aceito && !p.quitado) ||
          (p.status == StatusPedido.concluido && p.aPrazoEmAberto);
      if (!emAberto) return false;
      final dataPedido =
          DateTime(p.dataHora.year, p.dataHora.month, p.dataHora.day);
      return dataPedido == hoje;
    }).toList();

    final totalVendasHoje = pedidosHojeConcluidos.length;
    final valorVendasHoje = pedidosHojeConcluidos.fold<double>(
      0.0,
      (soma, p) => soma + p.valor,
    );
    final faturamentoHoje = FinanceiroOperacoesHelper.calcularTotalEntradas(
      pedidosHojeConcluidos,
      pedidosComFiado: pedidosAtivos,
      desde: hoje,
    );
    final totalEmAbertoHoje = pedidosHojeEmAberto.fold<double>(
      0.0,
      (soma, p) => soma + p.valorRestante,
    );
    final ticketMedio =
        totalVendasHoje == 0 ? 0.0 : valorVendasHoje / totalVendasHoje;

    // Situação do caixa e saldo em dinheiro
    final mapaTurnos = <String, TurnoCaixa>{
      for (final t in _turnosHojeBanco)
        if (!t.excluido) t.id: t,
    };
    for (final t in loja.turnosCaixa) {
      if (t.excluido) {
        mapaTurnos.remove(t.id);
      } else {
        final ant = mapaTurnos[t.id];
        mapaTurnos[t.id] = ant == null
            ? t
            : ConsolidadorPedidosETurnos.mesclarDoisTurnosCaixa(ant, t);
      }
    }
    final turnosAtivos = mapaTurnos.values.toList();
    final turnoAberto =
        turnosAtivos.where((t) => t.aberto && !t.excluido).firstOrNull;
    final caixaAberto = turnoAberto != null;

    double saldoEmDinheiro = 0.0;
    if (turnoAberto != null) {
      final vendasTurno = FinanceiroOperacoesHelper.calcularVendasTurno(
        pedidosAtivos,
        turnoAberto.dataAbertura,
      );
      saldoEmDinheiro = turnoAberto.saldoInicial +
          turnoAberto.totalSuprimentos -
          turnoAberto.totalSangrias +
          vendasTurno.dinheiro;
      if (saldoEmDinheiro < 0) saldoEmDinheiro = 0.0;
    } else {
      final ultimoTurno =
          FinanceiroOperacoesHelper.obterUltimoTurno(turnosAtivos);
      if (ultimoTurno != null && ultimoTurno.saldoFinalInformado != null) {
        saldoEmDinheiro = ultimoTurno.saldoFinalInformado!;
      }
    }

    String moeda(double v) =>
        'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _decoracaoDoBloco(theme),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.dashboard_outlined, size: 20, color: theme.textColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Resumo Operacional do Dia',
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
                child: _itemMetrica(
                  theme: theme,
                  icone: Icons.attach_money,
                  rotulo: 'Faturamento',
                  valor: moeda(faturamentoHoje),
                  destaque: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _itemMetrica(
                  theme: theme,
                  icone: Icons.receipt_long_outlined,
                  rotulo: 'Vendas Hoje',
                  valor: '$totalVendasHoje',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _itemMetrica(
                  theme: theme,
                  icone: Icons.trending_up,
                  rotulo: 'Ticket Médio',
                  valor: moeda(ticketMedio),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _itemMetrica(
                  theme: theme,
                  icone: Icons.point_of_sale_outlined,
                  rotulo: 'Saldo Caixa (Dinheiro)',
                  valor: moeda(saldoEmDinheiro),
                ),
              ),
            ],
          ),
          if (pedidosHojeEmAberto.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'A receber hoje (${pedidosHojeEmAberto.length} ${pedidosHojeEmAberto.length == 1 ? 'pedido em aberto' : 'pedidos em aberto'}): ${moeda(totalEmAbertoHoje)}',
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
