import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';

/// Utilitário compartilhado para cálculo de preço e montagem de [ItemVendido]
/// a partir de item, categoria, variante e acompanhamentos selecionados.
class ItemComandaMontagemHelper {
  ItemComandaMontagemHelper._();

  static double parsePreco(String texto) {
    final limpo = texto.replaceAll(RegExp(r'[^0-9,.]'), '');
    if (limpo.isEmpty) return 0.0;
    final normalizado = limpo.contains(',')
        ? limpo.replaceAll('.', '').replaceAll(',', '.')
        : limpo;
    return double.tryParse(normalizado) ?? 0.0;
  }

  static String formatarMoeda(double valor) =>
      'R\$ ${valor.toStringAsFixed(2).replaceAll('.', ',')}';

  static double calcularPrecoBase({
    required ItemLoja item,
    VarianteItem? variante,
    required bool modoItemSolto,
    CategoriaLoja? categoria,
  }) {
    final precoItemStr =
        (variante != null && variante.preco.trim().isNotEmpty)
            ? variante.preco
            : item.preco;
    var base = parsePreco(precoItemStr);
    if (!modoItemSolto && categoria != null) {
      base += parsePreco(categoria.preco);
    }
    return base;
  }

  static double calcularSubtotalItem({
    required ItemLoja item,
    VarianteItem? variante,
    required bool modoItemSolto,
    CategoriaLoja? categoria,
    required Map<String, int> acompanhamentosQuantidades,
    required List<ItemLoja> itensDisponiveis,
    required int quantidade,
  }) {
    var unitario = calcularPrecoBase(
      item: item,
      variante: variante,
      modoItemSolto: modoItemSolto,
      categoria: categoria,
    );
    for (final entrada in acompanhamentosQuantidades.entries) {
      if (entrada.value > 0) {
        final acompItem =
            itensDisponiveis.where((i) => i.id == entrada.key).firstOrNull;
        if (acompItem != null) {
          unitario += parsePreco(acompItem.preco) * entrada.value;
        }
      }
    }
    return unitario * quantidade;
  }

  static ItemVendido montarItemVendido({
    required ItemLoja item,
    VarianteItem? variante,
    required bool modoItemSolto,
    CategoriaLoja? categoria,
    required Map<String, int> acompanhamentosQuantidades,
    required List<ItemLoja> itensDisponiveis,
    required int quantidade,
    required String observacao,
  }) {
    final listaAcompanhamentos = <AcompanhamentoEscolhido>[];
    for (final entrada in acompanhamentosQuantidades.entries) {
      if (entrada.value > 0) {
        final acompItem =
            itensDisponiveis.where((i) => i.id == entrada.key).firstOrNull;
        if (acompItem != null) {
          listaAcompanhamentos.add(
            AcompanhamentoEscolhido(
              itemId: acompItem.id,
              nomeItem: acompItem.nome,
              precoItem: parsePreco(acompItem.preco),
              quantidadePorUnidade: entrada.value,
            ),
          );
        }
      }
    }

    final precoItemNum = parsePreco(
      (variante != null && variante.preco.trim().isNotEmpty)
          ? variante.preco
          : item.preco,
    );
    final precoCategoriaNum =
        (!modoItemSolto && categoria != null) ? parsePreco(categoria.preco) : 0.0;

    return ItemVendido(
      itemId: item.id,
      nomeItem: item.nome,
      foto: item.imagens.isNotEmpty ? item.imagens.first : '',
      categoriaId: (!modoItemSolto && categoria != null) ? categoria.id : null,
      nomeCategoria:
          (!modoItemSolto && categoria != null) ? categoria.nome : null,
      varianteNome: variante?.nome ?? '',
      precoItem: precoItemNum,
      precoCategoria: precoCategoriaNum,
      quantidade: quantidade,
      acompanhamentos: listaAcompanhamentos,
      observacao: observacao.trim(),
    );
  }
}
