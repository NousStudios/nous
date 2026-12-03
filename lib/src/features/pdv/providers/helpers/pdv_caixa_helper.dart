import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/views/widgets/financeiro/financeiro_operacoes_helper.dart';

/// Helper especialista para operações de turno e movimentação de caixa no PDV.
class PdvCaixaHelper {
  static Loja abrirCaixa(
    Loja loja, {
    required double saldoInicial,
    required String cpf,
    required String nome,
  }) {
    final jaTemAberto = loja.turnosCaixa.any((t) => !t.excluido && t.aberto);
    if (jaTemAberto) return loja;

    final novoTurno = TurnoCaixa.abrir(
      saldoInicial: saldoInicial,
      abertoPorCpf: cpf,
      abertoPorNome: nome,
    );

    final novosTurnos = [...loja.turnosCaixa, novoTurno];
    return loja.copyWith(turnosCaixa: novosTurnos);
  }

  static Loja? registrarMovimentoCaixa(
    Loja loja, {
    required TipoMovimentoCaixa tipo,
    required double valor,
    required String motivo,
    required String cpf,
    required String nome,
  }) {
    final aberto = loja.turnoCaixaAberto;
    if (aberto == null) return null;

    final mov = MovimentoCaixa.novo(
      tipo: tipo,
      valor: valor,
      motivo: motivo,
      autorCpf: cpf,
      autorNome: nome,
    );

    final turnoAtualizado = aberto.copyWith(
      movimentacoes: [...aberto.movimentacoes, mov],
      atualizadaEm: RelogioRedeService.agora().toUtc(),
    );

    final novosTurnos = loja.turnosCaixa
        .map((t) => t.id == turnoAtualizado.id ? turnoAtualizado : t)
        .toList();

    return loja.copyWith(turnosCaixa: novosTurnos);
  }

  static Loja? fecharCaixa(
    Loja loja, {
    required double saldoInformado,
    required String cpf,
    required String nome,
    String observacao = '',
    List<PedidoLoja>? pedidosTurno,
  }) {
    final aberto = loja.turnoCaixaAberto;
    if (aberto == null) return null;

    final agora = RelogioRedeService.agora();
    final vendas = FinanceiroOperacoesHelper.calcularVendasTurno(
      pedidosTurno ?? loja.pedidosLoja,
      aberto.dataAbertura,
      dataFechamento: agora,
    );
    final saldoEsperado = aberto.saldoInicial +
        vendas.dinheiro +
        aberto.totalSuprimentos -
        aberto.totalSangrias;
    final turnoFechado = aberto.copyWith(
      status: StatusTurnoCaixa.fechado,
      dataFechamento: agora,
      fechadoPorCpf: cpf,
      fechadoPorNome: nome,
      saldoFinalInformado: saldoInformado,
      observacao: observacao,
      atualizadaEm: agora.toUtc(),
      vendasDinheiroFechamento: vendas.dinheiro,
      vendasEletronicoFechamento: vendas.eletronico,
      vendasAPrazoFechamento: vendas.aPrazo,
      saldoEsperadoFechamento: saldoEsperado < 0 ? 0.0 : saldoEsperado,
    );

    final novosTurnos = loja.turnosCaixa
        .map((t) => t.id == turnoFechado.id ? turnoFechado : t)
        .toList();

    return loja.copyWith(turnosCaixa: novosTurnos);
  }

  static Loja excluirTurnoCaixa(Loja loja, String turnoId) {
    final novosTurnos = loja.turnosCaixa.where((t) => t.id != turnoId).toList();
    return loja.copyWith(turnosCaixa: novosTurnos);
  }
}
