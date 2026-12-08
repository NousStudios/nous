import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';

/// Compacta o objeto [Loja] para transmissões contínuas de atualização (`loja_atualizada`),
/// evitando o tráfego de "Big Blob" com milhares de registros históricos antigos.
///
/// Como `LojasService.consolidarLojaComImagensLocais(..., manterItensAusentes: true)`
/// preserva localmente o histórico ausente, enviar apenas os registros ativos e os
/// mais recentes reduz drasticamente o consumo de banda (especialmente em 4G/internet)
/// sem perda de dados históricos.
class DeltaLojaHelper {
  DeltaLojaHelper._();

  static const int limitePedidosRecentes = 30;
  static const int limiteMovimentosRecentes = 50;
  static const int limiteAcoesRecentes = 100;
  static const int limiteTurnosFechadosRecentes = 5;
  static const int limitePagamentosRecentes = 30;

  static Loja compactarParaRede(Loja loja) {
    final limiteRecente =
        RelogioRedeService.agora().toUtc().subtract(const Duration(days: 7));
    bool ehRecente(DateTime? dt) =>
        dt != null && !dt.toUtc().isBefore(limiteRecente);

    // 1. Pedidos: mantém ativos, a prazo em aberto, atualizados recentemente + últimos N
    final pedidosPrioritarios = <String, PedidoLoja>{};
    final pedidosHistorico = <PedidoLoja>[];
    for (final p in loja.pedidosLoja) {
      final ativo = p.status != StatusPedido.concluido &&
          p.status != StatusPedido.cancelado;
      final abateRecente = p.pagamentosFiado.any((pg) => ehRecente(pg.dataHora));
      if (ativo ||
          p.aPrazoEmAberto ||
          ehRecente(p.atualizadaEm) ||
          abateRecente) {
        pedidosPrioritarios[p.id] = p;
      } else {
        pedidosHistorico.add(p);
      }
    }
    pedidosHistorico.sort((a, b) => b.dataHora.compareTo(a.dataHora));
    for (final p in pedidosHistorico.take(limitePedidosRecentes)) {
      pedidosPrioritarios.putIfAbsent(p.id, () => p);
    }
    final pedidosCompactados = pedidosPrioritarios.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));

    // 2. Movimentos de estoque: pendentes (!pago), atualizados recentemente + últimos N
    final movimentosOrdenados = List.of(loja.movimentosEstoque)
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
    final mapaMovs = <String, dynamic>{};
    for (final m in movimentosOrdenados) {
      if (!m.pago || ehRecente(m.atualizadaEm)) {
        mapaMovs[m.id] = m;
      }
    }
    for (final m in movimentosOrdenados.take(limiteMovimentosRecentes)) {
      mapaMovs.putIfAbsent(m.id, () => m);
    }
    final movimentosCompactados = mapaMovs.values
        .cast<dynamic>()
        .toList()
        .cast<MovimentoEstoque>()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));

    // 3. Ações de auditoria recentes
    final acoesOrdenadas = List.of(loja.acoes)
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
    final acoesCompactadas = acoesOrdenadas.take(limiteAcoesRecentes).toList();

    // 4. Turnos de caixa: abertos, atualizados/fechados recentemente + últimos N fechados
    final mapaTurnos = <String, TurnoCaixa>{};
    final turnosFechados = <TurnoCaixa>[];
    for (final t in loja.turnosCaixa) {
      if (t.aberto ||
          ehRecente(t.atualizadaEm) ||
          ehRecente(t.dataFechamento)) {
        mapaTurnos[t.id] = t;
      } else {
        turnosFechados.add(t);
      }
    }
    turnosFechados.sort((a, b) => b.dataAbertura.compareTo(a.dataAbertura));
    for (final t in turnosFechados.take(limiteTurnosFechadosRecentes)) {
      mapaTurnos.putIfAbsent(t.id, () => t);
    }
    final turnosCompactados = mapaTurnos.values.toList()
      ..sort((a, b) => b.dataAbertura.compareTo(a.dataAbertura));

    // 5. Pagamentos de funcionários: pendentes (!pago), atualizados recentemente + últimos N
    final pagamentosOrdenados = List.of(loja.pagamentosFuncionarios)
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
    final mapaPags = <String, PagamentoFuncionario>{};
    for (final pg in pagamentosOrdenados) {
      if (!pg.pago || ehRecente(pg.atualizadaEm)) {
        mapaPags[pg.id] = pg;
      }
    }
    for (final pg in pagamentosOrdenados.take(limitePagamentosRecentes)) {
      mapaPags.putIfAbsent(pg.id, () => pg);
    }
    final pagamentosCompactados = mapaPags.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));

    return loja.copyWith(
      pedidosLoja: pedidosCompactados,
      movimentosEstoque: movimentosCompactados,
      acoes: acoesCompactadas,
      turnosCaixa: turnosCompactados,
      pagamentosFuncionarios: pagamentosCompactados,
    );
  }
}
