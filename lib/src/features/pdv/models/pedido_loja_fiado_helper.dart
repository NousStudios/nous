import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';

/// Aplica pagamento em pedidos à prazo em aberto de um cliente (ordem cronológica).
List<PedidoLoja> aplicarPagamentoAPrazo(
  List<PedidoLoja> pedidos,
  String clienteId,
  double valor, {
  String? clienteNome,
  String formaPagamento = 'Dinheiro',
  String autorCpf = '',
  String autorNome = '',
  String comentario = '',
  DateTime? dataPagamento,
}) {
  final abertos = pedidos
      .where(
        (p) =>
            !p.excluido &&
            p.status != StatusPedido.cancelado &&
            p.temAPrazo &&
            !p.quitado &&
            p.pertenceAoCliente(clienteId, clienteNomeAlvo: clienteNome),
      )
      .toList();
  abertos.sort((a, b) => a.dataHora.compareTo(b.dataHora));

  var restante = valor;
  final agora = dataPagamento ?? RelogioRedeService.agora();
  final atualizadaEmUtc = RelogioRedeService.agora().toUtc();
  final atualizados = <String, PedidoLoja>{};

  for (var i = 0; i < abertos.length; i++) {
    final pedido = abertos[i];
    if (restante <= 0.0001) break;
    final falta = pedido.valorRestante;
    if (falta <= 0.005) {
      if (!pedido.quitado) {
        atualizados[pedido.id] = pedido.copyWith(
          quitado: true,
          valorPago: pedido.valor,
          atualizadaEm: atualizadaEmUtc,
        );
      }
      continue;
    }
    final quitaIntegral = restante >= falta - 0.005;
    final valorAplicado = quitaIntegral ? falta : restante;
    final novoRegistro = PagamentoFiado(
      id: 'pgto_${pedido.id}_${agora.microsecondsSinceEpoch}_$i',
      dataHora: agora,
      valor: valorAplicado,
      formaPagamento: formaPagamento,
      autorCpf: autorCpf,
      autorNome: autorNome,
      comentario: comentario,
    );
    final novosPagamentosFiado = [...pedido.pagamentosFiado, novoRegistro];

    if (quitaIntegral) {
      atualizados[pedido.id] = pedido.copyWith(
        quitado: true,
        valorPago: pedido.valor,
        pagamentosFiado: novosPagamentosFiado,
        atualizadaEm: atualizadaEmUtc,
      );
      restante -= falta;
    } else {
      atualizados[pedido.id] = pedido.copyWith(
        valorPago: pedido.valorPagoEfetivo + restante,
        pagamentosFiado: novosPagamentosFiado,
        atualizadaEm: atualizadaEmUtc,
      );
      restante = 0;
    }
  }

  return pedidos.map((p) => atualizados[p.id] ?? p).toList();
}
