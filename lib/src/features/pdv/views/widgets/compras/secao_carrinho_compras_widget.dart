import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/banco/services/dinheiro_centavos_helper.dart';
import 'package:nous/src/features/busca/controllers/helpers/busca_mapa_modelos.dart';
import 'package:nous/src/features/busca/views/detalhes_produto_mercado_view.dart';
import 'package:nous/src/features/compras/services/selecao_carrinho_helper.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/compras_usuario_service.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';

/// Seção "Carrinho" multi-loja (estilo Mercado Livre / Shopee) nos padrões Nous:
/// - Hover individual em cada item (suprimido sobre checkbox e botões `-`/`+`).
/// - Clique no item abre `DetalhesProdutoMercadoView`.
/// - Disposição limpa no card da loja com "Continuar na loja" centralizado.
class SecaoCarrinhoComprasWidget extends StatelessWidget {
  final AppTheme theme;
  final List<CarrinhoPendenteLoja> carrinhos;
  final Set<String> chavesSelecionadas;
  final ResumoSelecaoCarrinho resumo;
  final Map<String, String> cuponsAplicadosLoja;
  final Map<String, int> descontosPorLojaCentavos;
  final String? cupomGlobalAplicado;
  final VoidCallback onExplorarProdutos;
  final void Function(CarrinhoPendenteLoja carrinho) onContinuarCompra;
  final void Function(CarrinhoPendenteLoja carrinho) onLimparCarrinho;
  final void Function(
    CarrinhoPendenteLoja carrinho,
    ItemVendido item,
    int novaQuantidade,
  ) onAlterarQuantidade;
  final void Function(bool selecionar) onAlternarSelecionarTudo;
  final void Function(CarrinhoPendenteLoja carrinho, bool selecionar)
      onAlternarSelecionarLoja;
  final void Function(
    CarrinhoPendenteLoja carrinho,
    ItemVendido item,
    bool selecionar,
  ) onAlternarSelecionarItem;
  final void Function(CarrinhoPendenteLoja carrinho) onAbrirCupomLoja;
  final void Function(CarrinhoPendenteLoja carrinho) onRemoverCupomLoja;
  final VoidCallback onAbrirCupomGlobal;
  final VoidCallback onRemoverCupomGlobal;
  final VoidCallback onFinalizarSelecionados;

  const SecaoCarrinhoComprasWidget({
    super.key,
    required this.theme,
    required this.carrinhos,
    required this.chavesSelecionadas,
    required this.resumo,
    required this.cuponsAplicadosLoja,
    required this.descontosPorLojaCentavos,
    required this.cupomGlobalAplicado,
    required this.onExplorarProdutos,
    required this.onContinuarCompra,
    required this.onLimparCarrinho,
    required this.onAlterarQuantidade,
    required this.onAlternarSelecionarTudo,
    required this.onAlternarSelecionarLoja,
    required this.onAlternarSelecionarItem,
    required this.onAbrirCupomLoja,
    required this.onRemoverCupomLoja,
    required this.onAbrirCupomGlobal,
    required this.onRemoverCupomGlobal,
    required this.onFinalizarSelecionados,
  });

  void _abrirDetalhesProduto(
    BuildContext context,
    CarrinhoPendenteLoja carrinho,
    ItemVendido item,
  ) {
    final loja = carrinho.loja;
    if (loja == null) return;
    final itemLoja = loja.itensLoja
            .where((i) => i.id == item.itemId)
            .firstOrNull ??
        ItemLoja(
          id: item.itemId,
          nome: item.nomeItem,
          preco: item.precoUnitario.toStringAsFixed(2).replaceAll('.', ','),
          imagens: item.foto.isNotEmpty ? [item.foto] : const [],
        );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetalhesProdutoMercadoView(
          produto: ProdutoMapaItem(item: itemLoja, loja: loja),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (carrinhos.isEmpty) {
      return Column(
        children: [
          EstadoVazioContainer(
            theme: theme,
            mensagem: 'Seu carrinho está vazio no momento.',
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ZonaBloqueioHoverPai(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.buttonColor,
                  foregroundColor: theme.buttonTextColor,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: onExplorarProdutos,
                icon: const Icon(Icons.search_rounded, size: 18),
                label: Text(
                  'Explorar produtos e serviços',
                  style: theme.getTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: theme.buttonTextColor,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    final todosMarcados =
        SelecaoCarrinhoHelper.tudoSelecionado(carrinhos, chavesSelecionadas);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Barra superior: Selecionar tudo
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              ZonaBloqueioHoverPai(
                child: Checkbox(
                  value: todosMarcados,
                  activeColor: theme.buttonColor,
                  checkColor: theme.buttonTextColor,
                  overlayColor: WidgetStateProperty.all(Colors.transparent),
                  splashRadius: 0,
                  onChanged: (v) => onAlternarSelecionarTudo(v ?? false),
                  visualDensity: VisualDensity.compact,
                ),
              ),
              Expanded(
                child: Text(
                  'Selecionar tudo (${resumo.totalItensSelecionados} itens em ${resumo.totalLojasSelecionadas} ${resumo.totalLojasSelecionadas == 1 ? 'loja' : 'lojas'})',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: theme.textColor,
                  ),
                ),
              ),
            ],
          ),
        ),

        // Cards por loja
        ...carrinhos.map((carrinho) {
          final nomeLoja = carrinho.loja?.nome ?? 'Loja parceira';
          final lojaMarcada = SelecaoCarrinhoHelper.lojaTotalmenteSelecionada(
            carrinho,
            chavesSelecionadas,
          );
          final cupomLoja = cuponsAplicadosLoja[carrinho.lojaId];
          final descLoja = descontosPorLojaCentavos[carrinho.lojaId] ?? 0;

          return ZonaBloqueioHoverPai(
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.backgroundColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: lojaMarcada
                      ? theme.textColor.withValues(alpha: 0.7)
                      : theme.borderColor.withValues(alpha: 0.7),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Cabeçalho da loja: checkbox + miniatura da loja + nome + total + limpar discreto
                  Row(
                    children: [
                      Checkbox(
                        value: lojaMarcada,
                        activeColor: theme.buttonColor,
                        checkColor: theme.buttonTextColor,
                        overlayColor:
                            WidgetStateProperty.all(Colors.transparent),
                        splashRadius: 0,
                        onChanged: (v) =>
                            onAlternarSelecionarLoja(carrinho, v ?? false),
                        visualDensity: VisualDensity.compact,
                      ),
                      ClipOval(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: ImagemService.construirImagem(
                            carrinho.loja?.logo ?? '',
                            fit: BoxFit.cover,
                            cacheWidth: 80,
                            fallback: Container(
                              color: theme.cardBackgroundColor,
                              child: Icon(
                                Icons.storefront_outlined,
                                size: 15,
                                color: theme.textColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          nomeLoja,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.getTextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                      Text(
                        DinheiroCentavosHelper.formatarBrl(
                          DinheiroCentavosHelper.deDouble(carrinho.total),
                        ),
                        style: theme.getTextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Limpar loja',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => onLimparCarrinho(carrinho),
                        icon: Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: theme.dangerColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Carrossel horizontal de itens com hover individual e clique para Detalhes do Produto
                  SizedBox(
                    height: 176,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: carrinho.itens.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (ctx, i) {
                        final item = carrinho.itens[i];
                        final marcado = chavesSelecionadas.contains(
                          SelecaoCarrinhoHelper.chaveItem(
                            carrinho.lojaId,
                            item,
                          ),
                        );
                        return Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(13),
                            border: marcado
                                ? Border.all(
                                    color: theme.textColor
                                        .withValues(alpha: 0.28),
                                    width: 1.0,
                                  )
                                : null,
                          ),
                          child: CardHoverNous(
                            theme: theme,
                            width: 134,
                            borderRadius: 12,
                            padding: const EdgeInsets.all(8),
                            selecionado: false,
                            onTap: () => _abrirDetalhesProduto(
                              ctx,
                              carrinho,
                              item,
                            ),
                            child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: SizedBox(
                                      height: 62,
                                      width: double.infinity,
                                      child: ImagemService.construirImagem(
                                        item.foto,
                                        fit: BoxFit.cover,
                                        cacheWidth: 220,
                                        fallback: Container(
                                          color: theme.backgroundColor
                                              .withValues(alpha: 0.6),
                                          child: Icon(
                                            Icons.shopping_bag_outlined,
                                            size: 24,
                                            color: theme.secondaryTextColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 3,
                                    left: 3,
                                    child: ZonaBloqueioHoverPai(
                                      child: InkWell(
                                        onTap: () => onAlternarSelecionarItem(
                                          carrinho,
                                          item,
                                          !marcado,
                                        ),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: theme.cardBackgroundColor
                                                .withValues(alpha: 0.92),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          padding: const EdgeInsets.all(2),
                                          child: Icon(
                                            marcado
                                                ? Icons.check_box_rounded
                                                : Icons
                                                    .check_box_outline_blank_rounded,
                                            size: 16,
                                            color: theme.textColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                item.nomeItem,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.getTextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                              if (item.varianteNome.isNotEmpty)
                                Text(
                                  item.varianteNome,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.getTextStyle(
                                    fontSize: 10,
                                    color: theme.secondaryTextColor,
                                  ),
                                ),
                              Text(
                                DinheiroCentavosHelper.formatarBrl(
                                  DinheiroCentavosHelper.deDouble(
                                    item.precoUnitario,
                                  ),
                                ),
                                style: theme.getTextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: theme.secondaryTextColor,
                                ),
                              ),
                              const Spacer(),
                              ZonaBloqueioHoverPai(
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => onAlterarQuantidade(
                                        carrinho,
                                        item,
                                        item.quantidade - 1,
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(2),
                                        child: Icon(
                                          Icons.remove_circle_outline,
                                          size: 19,
                                          color: theme.secondaryTextColor,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${item.quantidade}',
                                      style: theme.getTextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                        color: theme.textColor,
                                      ),
                                    ),
                                    InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => onAlterarQuantidade(
                                        carrinho,
                                        item,
                                        item.quantidade + 1,
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(2),
                                        child: Icon(
                                          Icons.add_circle_outline,
                                          size: 19,
                                          color: theme.textColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Divider(
                    height: 1,
                    color: theme.borderColor.withValues(alpha: 0.45),
                  ),
                  const SizedBox(height: 6),

                  // Linha clicável "Cupom da loja" (sem botão Adicionar separado)
                  CardHoverNous(
                    theme: theme,
                    destaqueInterno: false,
                    borderRadius: 10,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    onTap: cupomLoja == null
                        ? () => onAbrirCupomLoja(carrinho)
                        : null,
                    child: Row(
                      children: [
                        Icon(
                          Icons.confirmation_number_outlined,
                          size: 16,
                          color: cupomLoja != null
                              ? theme.textColor
                              : theme.secondaryTextColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            cupomLoja != null
                                ? 'Cupom $cupomLoja (- ${DinheiroCentavosHelper.formatarBrl(descLoja)})'
                                : 'Cupom da loja',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.getTextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: cupomLoja != null
                                  ? theme.textColor
                                  : theme.secondaryTextColor,
                            ),
                          ),
                        ),
                        if (cupomLoja != null)
                          IconButton(
                            tooltip: 'Remover cupom',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 28,
                              minHeight: 28,
                            ),
                            onPressed: () => onRemoverCupomLoja(carrinho),
                            icon: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: theme.dangerColor,
                            ),
                          )
                        else
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: theme.secondaryTextColor,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Botão "Continuar na loja" centralizado ao final do subcontainer
                  Center(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: theme.borderColor),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 9,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => onContinuarCompra(carrinho),
                      icon: Icon(
                        Icons.storefront_outlined,
                        size: 16,
                        color: theme.textColor,
                      ),
                      label: Text(
                        'Continuar na loja',
                        style: theme.getTextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),

        // Rodapé unificado: Cupom Nous + Resumo + Comprar selecionados
        ZonaBloqueioHoverPai(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.backgroundColor.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: theme.borderColor.withValues(alpha: 0.8),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.local_offer_outlined,
                      size: 16,
                      color: theme.textColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        cupomGlobalAplicado != null
                            ? 'Cupom Nous: $cupomGlobalAplicado (- ${DinheiroCentavosHelper.formatarBrl(resumo.descontoGlobalCentavos)})'
                            : 'Cupom Nous (aplicado em todas as lojas selecionadas)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.getTextStyle(
                          fontSize: 12,
                          fontWeight: cupomGlobalAplicado != null
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: cupomGlobalAplicado != null
                          ? onRemoverCupomGlobal
                          : onAbrirCupomGlobal,
                      child: Text(
                        cupomGlobalAplicado != null ? 'Remover' : 'Inserir',
                        style: theme.getTextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: cupomGlobalAplicado != null
                              ? theme.dangerColor
                              : theme.textColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total selecionado',
                      style: theme.getTextStyle(
                        fontSize: 13,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                    Text(
                      DinheiroCentavosHelper.formatarBrl(
                        resumo.totalFinalCentavos,
                      ),
                      style: theme.getTextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.buttonColor,
                    foregroundColor: theme.buttonTextColor,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: resumo.totalItensSelecionados > 0
                      ? onFinalizarSelecionados
                      : null,
                  icon: const Icon(Icons.payment_rounded, size: 18),
                  label: Text(
                    resumo.totalItensSelecionados > 0
                        ? 'Comprar selecionados (${resumo.totalLojasSelecionadas} ${resumo.totalLojasSelecionadas == 1 ? 'loja' : 'lojas'})'
                        : 'Selecione itens para comprar',
                    style: theme.getTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: theme.buttonTextColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
