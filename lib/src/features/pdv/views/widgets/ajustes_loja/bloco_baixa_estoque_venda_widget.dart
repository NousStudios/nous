import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_switch.dart';

/// Bloco de configuração da pergunta automática de baixa de estoque ao finalizar vendas.
class BlocoBaixaEstoqueVendaWidget extends StatelessWidget {
  final AppTheme theme;
  final BoxDecoration decoracaoBloco;
  final bool podeEditar;
  final bool perguntarBaixaEstoqueAoVender;
  final ValueChanged<bool> onAlterarPerguntarBaixaEstoque;

  const BlocoBaixaEstoqueVendaWidget({
    super.key,
    required this.theme,
    required this.decoracaoBloco,
    required this.podeEditar,
    required this.perguntarBaixaEstoqueAoVender,
    required this.onAlterarPerguntarBaixaEstoque,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: decoracaoBloco,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.inventory_2_outlined,
                  color: theme.buttonColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Baixa de Estoque ao Vender',
                    textAlign: TextAlign.center,
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              'Escolha se o sistema deve abrir a janela perguntando sobre a baixa no estoque toda vez que uma venda for finalizada. Lojas que deixarem desligado não priorizam o controle de estoque dos itens vendidos.',
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: theme.backgroundColor.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: theme.borderColor.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        perguntarBaixaEstoqueAoVender
                            ? 'Perguntar ao finalizar venda'
                            : 'Não perguntar ao finalizar venda',
                        style: theme.getTextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        perguntarBaixaEstoqueAoVender
                            ? 'A janela de sugestão de baixa de estoque será exibida a cada venda.'
                            : 'Desligado — ideal para lojas que não controlam estoque item a item nas vendas.',
                        style: theme.getTextStyle(
                          fontSize: 11,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                ThemedSwitch(
                  theme: theme,
                  value: perguntarBaixaEstoqueAoVender,
                  onChanged:
                      podeEditar ? onAlterarPerguntarBaixaEstoque : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
