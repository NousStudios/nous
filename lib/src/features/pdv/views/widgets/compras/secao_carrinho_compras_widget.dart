import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/banco/services/dinheiro_centavos_helper.dart';
import 'package:nous/src/features/compras/services/selecao_carrinho_helper.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/compras_usuario_service.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';

/// Seção "Carrinho" multi-loja (estilo Mercado Livre / Shopee) nos padrões Nous:
/// - Checkbox por loja e por item + "Selecionar tudo".
/// - Campo de cupom por loja + cupom global Nous no resumo.
/// - Mantém botão "Continuar a compra" (vitrine da loja) e adiciona "Comprar selecionados".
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
              Checkbox(
                value: todosMarcados,
                activeColor: theme.buttonColor,
                checkColor: theme.buttonTextColor,
                onChanged: (v) => onAlternarSelecionarTudo(v ?? false),
                visualDensity: VisualDensity.compact,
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

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.backgroundColor.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: lojaMarcada
                    ? theme.textColor.withValues(alpha: 0.7)
                    : theme.borderColor.withValues(alpha: 0.7),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Cabeçalho da loja com checkbox
                Row(
                  children: [
                    Checkbox(
                      value: lojaMarcada,
                      activeColor: theme.buttonColor,
                      checkColor: theme.buttonTextColor,
                      onChanged: (v) =>
                          onAlternarSelecionarLoja(carrinho, v ?? false),
                      visualDensity: VisualDensity.compact,
                    ),
                    Icon(
                      Icons.storefront_outlined,
                      size: 16,
                      color: theme.textColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        nomeLoja,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.getTextStyle(
                          fontSize: 13.5,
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
                  ],
                ),
                const SizedBox(height: 8),

                // Carrossel horizontal de itens com checkbox individual
                SizedBox(
                  height: 162,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: carrinho.itens.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (ctx, i) {
                      final item = carrinho.itens[i];
                      final marcado = chavesSelecionadas.contains(
                        SelecaoCarrinhoHelper.chaveItem(carrinho.lojaId, item),
                      );
                      return Container(
                        width: 122,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: theme.cardBackgroundColor,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: marcado
                                ? theme.textColor.withValues(alpha: 0.7)
                                : theme.borderColor.withValues(alpha: 0.65),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: SizedBox(
                                    height: 54,
                                    width: double.infinity,
                                    child: ImagemService.construirImagem(
                                      item.foto,
                                      fit: BoxFit.cover,
                                      cacheWidth: 200,
                                      fallback: Container(
                                        color: theme.backgroundColor
                                            .withValues(alpha: 0.6),
                                        child: Icon(
                                          Icons.shopping_bag_outlined,
                                          size: 22,
                                          color: theme.secondaryTextColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 2,
                                  left: 2,
                                  child: InkWell(
                                    onTap: () => onAlternarSelecionarItem(
                                      carrinho,
                                      item,
                                      !marcado,
                                    ),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: theme.cardBackgroundColor
                                            .withValues(alpha: 0.9),
                                        borderRadius: BorderRadius.circular(6),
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
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              item.nomeItem,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.getTextStyle(
                                fontSize: 11,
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
                                  fontSize: 9.5,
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
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: theme.secondaryTextColor,
                              ),
                            ),
                            const Spacer(),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                InkWell(
                                  onTap: () => onAlterarQuantidade(
                                    carrinho,
                                    item,
                                    item.quantidade - 1,
                                  ),
                                  child: Icon(
                                    Icons.remove_circle_outline,
                                    size: 18,
                                    color: theme.secondaryTextColor,
                                  ),
                                ),
                                Text(
                                  '${item.quantidade}',
                                  style: theme.getTextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: theme.textColor,
                                  ),
                                ),
                                InkWell(
                                  onTap: () => onAlterarQuantidade(
                                    carrinho,
                                    item,
                                    item.quantidade + 1,
                                  ),
                                  child: Icon(
                                    Icons.add_circle_outline,
                                    size: 18,
                                    color: theme.textColor,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),

                // Linha de cupom da loja
                Row(
                  children: [
                    Icon(
                      Icons.confirmation_number_outlined,
                      size: 15,
                      color: theme.secondaryTextColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: cupomLoja != null
                          ? Text(
                              'Cupom $cupomLoja (- ${DinheiroCentavosHelper.formatarBrl(descLoja)})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.getTextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: theme.textColor,
                              ),
                            )
                          : Text(
                              'Cupom da loja',
                              style: theme.getTextStyle(
                                fontSize: 11.5,
                                color: theme.secondaryTextColor,
                              ),
                            ),
                    ),
                    TextButton(
                      onPressed: cupomLoja != null
                          ? () => onRemoverCupomLoja(carrinho)
                          : () => onAbrirCupomLoja(carrinho),
                      child: Text(
                        cupomLoja != null ? 'Remover' : 'Adicionar',
                        style: theme.getTextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: cupomLoja != null
                              ? theme.dangerColor
                              : theme.textColor,
                        ),
                      ),
                    ),
                  ],
                ),

                // Botões Limpar (esquerda) + Continuar a compra (direita)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton.icon(
                      onPressed: () => onLimparCarrinho(carrinho),
                      icon: Icon(
                        Icons.delete_outline,
                        size: 16,
                        color: theme.dangerColor,
                      ),
                      label: Text(
                        'Limpar',
                        style: theme.getTextStyle(
                          fontSize: 12,
                          color: theme.dangerColor,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: theme.borderColor),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => onContinuarCompra(carrinho),
                      icon: Icon(
                        Icons.storefront_outlined,
                        size: 15,
                        color: theme.textColor,
                      ),
                      label: Text(
                        'Continuar na loja',
                        style: theme.getTextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }),

        // Rodapé unificado: Cupom Nous + Resumo + Comprar selecionados
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.backgroundColor.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(12),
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
      ],
    );
  }
}
