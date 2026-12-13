import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/loja/clientes_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/gastos_diarios_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/movimentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pagamentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/registros_ponto_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/turnos_repositorio_loja.dart';

/// Helper para proteger coleções locais contra regressão durante persistência de loja.
class LojasProtecaoColecoesHelper {
  LojasProtecaoColecoesHelper._();

  static Future<Loja> protegerColecoesBanco(
    DatabaseExecutor txn,
    Loja loja,
  ) async {
    final pedidosBanco = await PedidosRepositorioLoja.buscarPorIds(
      loja.id,
      loja.pedidosLoja.map((p) => p.id),
      executor: txn,
    );
    final movsBanco = await MovimentosRepositorioLoja.buscarPorIds(
      loja.id,
      loja.movimentosEstoque.map((m) => m.id),
      executor: txn,
    );
    final turnosBanco = await TurnosRepositorioLoja.buscarPorIds(
      loja.id,
      loja.turnosCaixa.map((t) => t.id),
      executor: txn,
    );
    final gastosBanco = await GastosDiariosRepositorioLoja.buscarPorIds(
      loja.id,
      loja.gastosDiarios.map((g) => g.id),
      executor: txn,
    );
    final pagamentosBanco = await PagamentosRepositorioLoja.buscarPorIds(
      loja.id,
      loja.pagamentosFuncionarios.map((p) => p.id),
      executor: txn,
    );

    if (pedidosBanco.isEmpty &&
        movsBanco.isEmpty &&
        turnosBanco.isEmpty &&
        gastosBanco.isEmpty &&
        pagamentosBanco.isEmpty) {
      return loja;
    }

    final pedidosProt = pedidosBanco.isEmpty
        ? loja.pedidosLoja
        : ConsolidadorLojaLocal.protegerPedidosNaoMesclados(
            novos: loja.pedidosLoja,
            locais: pedidosBanco.values.toList(),
          );
    final movsProt = movsBanco.isEmpty
        ? loja.movimentosEstoque
        : loja.movimentosEstoque
            .map(
              (m) => movsBanco[m.id] != null
                  ? ConsolidadorLojaLocal.mesclarDoisMovimentosEstoque(
                      movsBanco[m.id]!,
                      m,
                    )
                  : m,
            )
            .toList();
    final turnosProt = turnosBanco.isEmpty
        ? loja.turnosCaixa
        : loja.turnosCaixa
            .map(
              (t) => turnosBanco[t.id] != null
                  ? ConsolidadorLojaLocal.mesclarDoisTurnosCaixa(
                      turnosBanco[t.id]!,
                      t,
                    )
                  : t,
            )
            .toList();
    final gastosProt = gastosBanco.isEmpty
        ? loja.gastosDiarios
        : loja.gastosDiarios
            .map(
              (g) => gastosBanco[g.id] != null
                  ? ConsolidadorLojaLocal.mesclarDoisGastosDiarios(
                      gastosBanco[g.id]!,
                      g,
                    )
                  : g,
            )
            .toList();
    final pagamentosProt = pagamentosBanco.isEmpty
        ? loja.pagamentosFuncionarios
        : loja.pagamentosFuncionarios
            .map(
              (p) => pagamentosBanco[p.id] != null
                  ? ConsolidadorLojaLocal.mesclarDoisPagamentosFuncionario(
                      pagamentosBanco[p.id]!,
                      p,
                    )
                  : p,
            )
            .toList();

    final clientesBanco = await ClientesRepositorioLoja.buscarPorIds(
      loja.id,
      loja.clientesLoja.map((c) => c.id),
      executor: txn,
    );
    final clientesProt = clientesBanco.isEmpty
        ? loja.clientesLoja
        : loja.clientesLoja.map((c) {
            final b = clientesBanco[c.id];
            if (b == null) return c;
            if (b.excluido || c.excluido) {
              return (b.excluido ? b : c).copyWith(excluido: true);
            }
            return c;
          }).toList();

    final pontosBanco = await RegistrosPontoRepositorioLoja.buscarPorIds(
      loja.id,
      loja.registrosPonto.map((r) => r.id),
      executor: txn,
    );
    final pontosProt = pontosBanco.isEmpty
        ? loja.registrosPonto
        : loja.registrosPonto.map((r) {
            final b = pontosBanco[r.id];
            if (b == null) return r;
            if (b.excluido || r.excluido) {
              return (b.excluido ? b : r).copyWith(excluido: true);
            }
            if (b.dataHoraSaida != null && r.dataHoraSaida == null) {
              return r.copyWith(dataHoraSaida: b.dataHoraSaida);
            }
            return r;
          }).toList();

    return loja.copyWith(
      pedidosLoja: pedidosProt,
      movimentosEstoque: movsProt,
      turnosCaixa: turnosProt,
      gastosDiarios: gastosProt,
      pagamentosFuncionarios: pagamentosProt,
      clientesLoja: clientesProt,
      registrosPonto: pontosProt,
    );
  }
}
