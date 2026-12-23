import 'package:nous/src/features/compras/services/checkout_unificado_service.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/compras_usuario_service.dart';

/// Resumo financeiro imutável dos itens selecionados no Carrinho (em centavos).
class ResumoSelecaoCarrinho {
  final int totalLojasSelecionadas;
  final int totalItensSelecionados;
  final int subtotalCentavos;
  final int descontosLojaCentavos;
  final int descontoGlobalCentavos;
  final int freteCentavos;

  const ResumoSelecaoCarrinho({
    required this.totalLojasSelecionadas,
    required this.totalItensSelecionados,
    required this.subtotalCentavos,
    required this.descontosLojaCentavos,
    required this.descontoGlobalCentavos,
    required this.freteCentavos,
  });

  int get descontoTotalCentavos => descontosLojaCentavos + descontoGlobalCentavos;

  int get totalFinalCentavos {
    final t = subtotalCentavos - descontoTotalCentavos + freteCentavos;
    return t < 0 ? 0 : t;
  }
}

/// Helper puro para seleção multi-loja (checkboxes por loja e por item).
class SelecaoCarrinhoHelper {
  SelecaoCarrinhoHelper._();

  static String chaveItem(String lojaId, ItemVendido item) =>
      '$lojaId::${item.itemId}::${item.varianteNome}';

  static bool lojaTotalmenteSelecionada(
    CarrinhoPendenteLoja carrinho,
    Set<String> chavesSelecionadas,
  ) {
    if (carrinho.itens.isEmpty) return false;
    return carrinho.itens.every(
      (item) => chavesSelecionadas.contains(chaveItem(carrinho.lojaId, item)),
    );
  }

  static bool tudoSelecionado(
    List<CarrinhoPendenteLoja> carrinhos,
    Set<String> chavesSelecionadas,
  ) {
    if (carrinhos.isEmpty) return false;
    for (final c in carrinhos) {
      if (!lojaTotalmenteSelecionada(c, chavesSelecionadas)) return false;
    }
    return true;
  }

  static Set<String> selecionarTudo(List<CarrinhoPendenteLoja> carrinhos) {
    final set = <String>{};
    for (final c in carrinhos) {
      for (final item in c.itens) {
        set.add(chaveItem(c.lojaId, item));
      }
    }
    return set;
  }

  static List<GrupoLojaCheckoutInput> montarGruposSelecionados({
    required List<CarrinhoPendenteLoja> carrinhos,
    required Set<String> chavesSelecionadas,
    Map<String, String> cuponsPorLoja = const {},
  }) {
    final grupos = <GrupoLojaCheckoutInput>[];
    for (final c in carrinhos) {
      final selecionados = c.itens
          .where((i) => chavesSelecionadas.contains(chaveItem(c.lojaId, i)))
          .toList();
      if (selecionados.isEmpty) continue;
      final codLoja = cuponsPorLoja[c.lojaId]?.trim();
      grupos.add(
        GrupoLojaCheckoutInput(
          lojaId: c.lojaId,
          nomeLoja: c.loja?.nome ?? 'Loja parceira',
          itens: selecionados,
          cupomLojaCodigo: (codLoja != null && codLoja.isNotEmpty) ? codLoja : null,
        ),
      );
    }
    return grupos;
  }

  static ResumoSelecaoCarrinho calcularResumo({
    required List<CarrinhoPendenteLoja> carrinhos,
    required Set<String> chavesSelecionadas,
    Map<String, int> descontosPorLojaCentavos = const {},
    int descontoGlobalCentavos = 0,
    int freteCentavos = 0,
  }) {
    int lojas = 0;
    int qtdItens = 0;
    int subtotal = 0;
    int descLojas = 0;

    for (final c in carrinhos) {
      final selecionados = c.itens
          .where((i) => chavesSelecionadas.contains(chaveItem(c.lojaId, i)))
          .toList();
      if (selecionados.isEmpty) continue;
      lojas++;
      for (final item in selecionados) {
        qtdItens += item.quantidade;
      }
      final subLoja =
          CheckoutUnificadoService.calcularSubtotalItensCentavos(selecionados);
      subtotal += subLoja;
      final dLoja = (descontosPorLojaCentavos[c.lojaId] ?? 0).clamp(0, subLoja);
      descLojas += dLoja;
    }

    final baseGlobal = (subtotal - descLojas).clamp(0, subtotal);
    final descGlobal = descontoGlobalCentavos.clamp(0, baseGlobal);

    return ResumoSelecaoCarrinho(
      totalLojasSelecionadas: lojas,
      totalItensSelecionados: qtdItens,
      subtotalCentavos: subtotal,
      descontosLojaCentavos: descLojas,
      descontoGlobalCentavos: descGlobal,
      freteCentavos: freteCentavos < 0 ? 0 : freteCentavos,
    );
  }
}
