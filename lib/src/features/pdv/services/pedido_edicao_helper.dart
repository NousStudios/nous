import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';

/// Helper puro para recalcular totais, parcelas e quitação ao editar itens de um pedido.
class PedidoEdicaoHelper {
  PedidoEdicaoHelper._();

  static bool _ehPrazo(String forma) =>
      PedidoLoja.mesmaFormaPagamento(forma, 'À Prazo');

  static PedidoLoja aplicarEdicaoItens({
    required PedidoLoja pedidoOriginal,
    required List<ItemVendido> itensAtualizados,
    required double novoTotal,
    required String observacao,
  }) {
    final resumoItens = itensAtualizados
        .map((i) => '${i.quantidade}x ${i.nomeExibicao}')
        .join(', ');

    final List<PagamentoParcial> pagamentosExtrasAtualizados;
    if (pedidoOriginal.pagamentosExtras.length == 1) {
      pagamentosExtrasAtualizados = [
        pedidoOriginal.pagamentosExtras.first.copyWith(valor: novoTotal),
      ];
    } else if (pedidoOriginal.pagamentosExtras.length > 1) {
      final lista = List<PagamentoParcial>.from(pedidoOriginal.pagamentosExtras);
      final idxPrazo = lista.indexWhere((p) => _ehPrazo(p.forma));
      final idxAlvo = idxPrazo != -1 ? idxPrazo : lista.length - 1;
      var somaOutras = 0.0;
      for (var i = 0; i < lista.length; i++) {
        if (i != idxAlvo) somaOutras += lista[i].valor;
      }
      final alvoAjustado = novoTotal - somaOutras;
      if (alvoAjustado >= 0) {
        lista[idxAlvo] = lista[idxAlvo].copyWith(valor: alvoAjustado);
        pagamentosExtrasAtualizados = lista;
      } else {
        lista.removeAt(idxAlvo);
        var restante = novoTotal;
        final ajustadas = <PagamentoParcial>[];
        for (var i = 0; i < lista.length; i++) {
          if (i == lista.length - 1) {
            ajustadas.add(
              lista[i].copyWith(valor: restante < 0 ? 0.0 : restante),
            );
          } else {
            final v = lista[i].valor <= restante ? lista[i].valor : restante;
            ajustadas.add(lista[i].copyWith(valor: v < 0 ? 0.0 : v));
            restante -= v;
          }
        }
        pagamentosExtrasAtualizados =
            ajustadas.where((p) => p.valor > 0.005).toList();
      }
    } else {
      pagamentosExtrasAtualizados = pedidoOriginal.pagamentosExtras;
    }

    final temPrazoAtualizado = pagamentosExtrasAtualizados.isNotEmpty
        ? pagamentosExtrasAtualizados.any((p) => _ehPrazo(p.forma))
        : pedidoOriginal.temAPrazo;
    final pagoEfetivoAnterior = pedidoOriginal.valorPagoEfetivo;
    final entradaAtualizada = pagamentosExtrasAtualizados
        .where((p) => !_ehPrazo(p.forma))
        .fold<double>(0.0, (s, p) => s + p.valor);
    final basePago = pagoEfetivoAnterior >= entradaAtualizada
        ? pagoEfetivoAnterior
        : entradaAtualizada;
    final novoValorPago = basePago > 0.005
        ? basePago.clamp(0.0, novoTotal).toDouble()
        : (temPrazoAtualizado ? 0.0 : pedidoOriginal.valorPago);
    final novoQuitado = temPrazoAtualizado
        ? (novoTotal <= 0.005 || novoValorPago >= novoTotal - 0.005)
        : (pagoEfetivoAnterior > 0.005
            ? novoValorPago >= novoTotal - 0.005
            : pedidoOriginal.quitado);

    final subtotalItens =
        itensAtualizados.fold<double>(0.0, (s, i) => s + i.subtotal);
    final brutoAtual =
        subtotalItens + pedidoOriginal.frete + pedidoOriginal.acrescimo;
    final descontoAjustado = pedidoOriginal.desconto > brutoAtual
        ? brutoAtual
        : pedidoOriginal.desconto;

    final temDinheiro = pagamentosExtrasAtualizados.isNotEmpty
        ? pagamentosExtrasAtualizados
            .any((p) => PedidoLoja.mesmaFormaPagamento(p.forma, 'Dinheiro'))
        : PedidoLoja.mesmaFormaPagamento(
            pedidoOriginal.formaPagamento,
            'Dinheiro',
          );
    final novoValorRecebido = temPrazoAtualizado
        ? entradaAtualizada
        : (pedidoOriginal.valorRecebido > novoTotal && temDinheiro
            ? pedidoOriginal.valorRecebido
            : novoTotal);
    final novoTroco = (!temPrazoAtualizado &&
            temDinheiro &&
            novoValorRecebido > novoTotal + 0.005)
        ? (novoValorRecebido - novoTotal)
        : 0.0;

    return pedidoOriginal.copyWith(
      itens: itensAtualizados,
      produtoNome: resumoItens,
      valor: novoTotal,
      desconto: descontoAjustado,
      comentario: observacao,
      pagamentosExtras: pagamentosExtrasAtualizados,
      valorRecebido: novoValorRecebido,
      troco: novoTroco,
      valorPago: novoValorPago,
      quitado: novoQuitado,
      atualizadaEm: RelogioRedeService.agora().toUtc(),
    );
  }
}
