import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/core/utils/dinheiro_utils.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';

/// Resultado da validação e montagem unificada de um [PedidoLoja].
class ResultadoFinalizacaoVenda {
  final PedidoLoja? pedido;
  final String? erro;

  const ResultadoFinalizacaoVenda.sucesso(this.pedido) : erro = null;
  const ResultadoFinalizacaoVenda.falha(this.erro) : pedido = null;

  bool get valido => pedido != null && erro == null;
}

/// Serviço soberano e único para validar regras financeiras e montar [PedidoLoja]
/// em todas as portas de entrada do PDV (Nova Venda, Modo Balcão e Mesas).
///
/// Garante invariantes contábeis idênticas em 100% do sistema:
/// - Desconto nunca excede o valor bruto (`subtotal + frete + acréscimo`);
/// - Troco só existe quando há cobertura em Dinheiro (e nunca em venda À Prazo);
/// - Arredondamento exato em centavos via [DinheiroUtils];
/// - `formaPagamento: ''` quando há 2+ pagamentos (`pagamentosExtras`);
/// - Carimbos de `dataHora` e `atualizadaEm` via [RelogioRedeService].
class ServicoFinalizacaoVenda {
  const ServicoFinalizacaoVenda._();

  static const String formaAPrazo = 'À Prazo';
  static const String formaDinheiro = 'Dinheiro';

  static String _valorBr(double v) =>
      DinheiroUtils.arredondarCentavos(v).toStringAsFixed(2).replaceAll('.', ',');

  /// Valida os parâmetros financeiros e monta o [PedidoLoja] padronizado.
  static ResultadoFinalizacaoVenda montarPedido({
    String? idCustomizado,
    required int numero,
    required String lojaId,
    required List<ItemVendido> itens,
    required List<PagamentoParcial> pagamentos,
    required StatusPedido statusInicial,
    required String clienteNome,
    String? clienteId,
    required String produtoNome,
    required String comanda,
    String comentario = '',
    double frete = 0.0,
    double desconto = 0.0,
    double acrescimo = 0.0,
    double? valorRecebidoInformado,
    double? trocoInformado,
    String nomeVendedor = '',
    String cnpjVendedor = '',
    String enderecoEntrega = '',
    DateTime? agoraCustomizado,
    bool exigirClienteIdSePrazo = true,
  }) {
    if (itens.isEmpty) {
      return const ResultadoFinalizacaoVenda.falha(
        'Adicione ao menos um produto.',
      );
    }
    if (pagamentos.isEmpty) {
      return const ResultadoFinalizacaoVenda.falha(
        'Escolha ao menos uma forma de pagamento.',
      );
    }

    final subtotalItens = DinheiroUtils.somar(itens.map((i) => i.subtotal));
    final freteExato = DinheiroUtils.arredondarCentavos(frete);
    final acrescimoExato = DinheiroUtils.arredondarCentavos(acrescimo);
    final descontoExato = DinheiroUtils.arredondarCentavos(desconto);
    final bruto = DinheiroUtils.somar([subtotalItens, freteExato, acrescimoExato]);

    if (descontoExato < 0 || freteExato < 0 || acrescimoExato < 0) {
      return const ResultadoFinalizacaoVenda.falha(
        'Desconto, frete e acréscimo não podem ser negativos.',
      );
    }

    if (descontoExato > bruto + 0.005) {
      return ResultadoFinalizacaoVenda.falha(
        'O desconto não pode exceder o valor bruto do pedido (R\$ ${_valorBr(bruto)}).',
      );
    }

    final totalFinal = DinheiroUtils.arredondarCentavos(
      (bruto - descontoExato).clamp(0.0, double.infinity),
    );

    final temAPrazo = pagamentos.any(
      (p) => PedidoLoja.mesmaFormaPagamento(p.forma, formaAPrazo),
    );
    if (temAPrazo &&
        exigirClienteIdSePrazo &&
        (clienteId == null || clienteId.trim().isEmpty)) {
      return const ResultadoFinalizacaoVenda.falha(
        'Selecione um cliente cadastrado para vender à prazo.',
      );
    }

    final totalPagamentos = DinheiroUtils.somar(pagamentos.map((p) => p.valor));
    final valorPagoNaoPrazo = DinheiroUtils.somar(
      pagamentos
          .where((p) => !PedidoLoja.mesmaFormaPagamento(p.forma, formaAPrazo))
          .map((p) => p.valor),
    );
    final totalDinheiro = DinheiroUtils.somar(
      pagamentos
          .where((p) => PedidoLoja.mesmaFormaPagamento(p.forma, formaDinheiro))
          .map((p) => p.valor),
    );

    // Determina troco e valor recebido exatos
    final double trocoFinal;
    final double valorRecebidoFinal;
    if (trocoInformado != null && valorRecebidoInformado != null) {
      trocoFinal = trocoInformado > 0.005
          ? DinheiroUtils.arredondarCentavos(trocoInformado)
          : 0.0;
      valorRecebidoFinal = DinheiroUtils.arredondarCentavos(
        valorRecebidoInformado,
      );
    } else {
      final excesso = DinheiroUtils.arredondarCentavos(
        totalPagamentos - totalFinal,
      );
      trocoFinal = excesso > 0.005 ? excesso : 0.0;
      valorRecebidoFinal = valorPagoNaoPrazo;
    }

    if (trocoFinal > 0.005) {
      if (totalDinheiro <= 0.005) {
        return const ResultadoFinalizacaoVenda.falha(
          'Somente pagamentos em Dinheiro podem gerar troco.',
        );
      }
      if (temAPrazo && trocoFinal > totalDinheiro + 0.005) {
        return const ResultadoFinalizacaoVenda.falha(
          'Troco excede o valor pago em Dinheiro.',
        );
      }
    }

    final valorEntradaAVista = DinheiroUtils.arredondarCentavos(
      (valorPagoNaoPrazo - trocoFinal).clamp(0.0, totalFinal),
    );
    final quitadoFinal =
        !temAPrazo || valorEntradaAVista >= totalFinal - 0.005;
    final valorPagoFinal = !temAPrazo ? totalFinal : valorEntradaAVista;

    final formaUnica = pagamentos.length == 1 ? pagamentos.first.forma : '';
    final extras = pagamentos.length > 1
        ? List<PagamentoParcial>.from(pagamentos)
        : const <PagamentoParcial>[];

    final agoraRede = agoraCustomizado ?? RelogioRedeService.agora();
    final pedido = PedidoLoja(
      id: (idCustomizado != null && idCustomizado.isNotEmpty)
          ? idCustomizado
          : gerarIdUnico(),
      numero: numero,
      clienteId: (clienteId != null && clienteId.trim().isNotEmpty)
          ? clienteId.trim()
          : null,
      clienteNome: clienteNome.trim().isEmpty ? 'Cliente' : clienteNome.trim(),
      produtoNome: produtoNome,
      dataHora: agoraRede,
      atualizadaEm: agoraRede.toUtc(),
      valor: totalFinal,
      status: statusInicial,
      comanda: comanda,
      comentario: comentario,
      formaPagamento: formaUnica,
      pagamentosExtras: extras,
      valorRecebido: valorRecebidoFinal,
      troco: trocoFinal,
      quitado: quitadoFinal,
      valorPago: valorPagoFinal,
      itens: List<ItemVendido>.from(itens),
      frete: freteExato,
      desconto: descontoExato,
      acrescimo: acrescimoExato,
      nomeVendedor: nomeVendedor,
      cnpjVendedor: cnpjVendedor,
      lojaId: lojaId,
      enderecoEntrega: enderecoEntrega.trim(),
    );

    return ResultadoFinalizacaoVenda.sucesso(pedido);
  }
}
