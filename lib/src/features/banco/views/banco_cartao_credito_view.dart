import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/banco/views/banco_cartoes_view.dart';
import 'package:nous/src/features/banco/views/widgets/dialog_confirmacao_previo_banco.dart';

/// Tela completa do Cartão de Crédito, Faturas e Limite (estilo Nubank).
class BancoCartaoCreditoView extends StatefulWidget {
  const BancoCartaoCreditoView({super.key});

  @override
  State<BancoCartaoCreditoView> createState() => _BancoCartaoCreditoViewState();
}

class _BancoCartaoCreditoViewState extends State<BancoCartaoCreditoView> {
  double _limiteAjustado = 0.0;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Cartão de crédito',
            showBackButton: true,
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                children: [
                  // Resumo da fatura atual
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: theme.cardBackgroundColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: theme.borderColor.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Fatura atual',
                              style: theme.getTextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: theme.secondaryTextColor,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: theme.backgroundColor
                                    .withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color:
                                      theme.borderColor.withValues(alpha: 0.6),
                                ),
                              ),
                              child: Text(
                                'Aberta',
                                style: theme.getTextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'R\$ 0,00',
                          style: theme.getTextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Limite disponível: R\$ ${_limiteAjustado.toStringAsFixed(2).replaceAll('.', ',')}',
                          style: theme.getTextStyle(
                            fontSize: 12.5,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: 0.0,
                            minHeight: 7,
                            backgroundColor:
                                theme.borderColor.withValues(alpha: 0.35),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              theme.textColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Melhor dia: 01',
                              style: theme.getTextStyle(
                                fontSize: 11.5,
                                color: theme.secondaryTextColor,
                              ),
                            ),
                            Text(
                              'Vencimento: dia 08',
                              style: theme.getTextStyle(
                                fontSize: 11.5,
                                color: theme.secondaryTextColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Ações rápidas da fatura
                  Row(
                    children: [
                      Expanded(
                        child: CardHoverNous(
                          theme: theme,
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 8,
                          ),
                          onTap: () => DialogConfirmacaoPrevioBanco.exibir(
                            context: context,
                            theme: theme,
                            tituloOperacao: 'Pagar fatura',
                            valorResumo: 'R\$ 0,00',
                            icone: Icons.payments_outlined,
                            detalhes: const {
                              'Forma': 'Saldo da Conta Nous ou boleto',
                              'Liberação do limite': 'Imediata no saldo',
                            },
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.payments_outlined,
                                size: 22,
                                color: theme.textColor,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Pagar fatura',
                                textAlign: TextAlign.center,
                                style: theme.getTextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: theme.textColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CardHoverNous(
                          theme: theme,
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 8,
                          ),
                          onTap: () => DialogConfirmacaoPrevioBanco.exibir(
                            context: context,
                            theme: theme,
                            tituloOperacao: 'Resumo de faturas',
                            valorResumo: 'Fechadas e próximas',
                            icone: Icons.receipt_long_outlined,
                            detalhes: const {
                              'Fatura atual': 'R\$ 0,00',
                              'Faturas atrasadas': 'Nenhuma',
                            },
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.receipt_long_outlined,
                                size: 22,
                                color: theme.textColor,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Resumo',
                                textAlign: TextAlign.center,
                                style: theme.getTextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: theme.textColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CardHoverNous(
                          theme: theme,
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 8,
                          ),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const BancoCartoesView(),
                            ),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.credit_card_outlined,
                                size: 22,
                                color: theme.textColor,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Meus cartões',
                                textAlign: TextAlign.center,
                                style: theme.getTextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: theme.textColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Ajuste de limite
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.cardBackgroundColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: theme.borderColor.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Ajustar limite',
                          style: theme.getTextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Limite desejado: R\$ ${_limiteAjustado.toStringAsFixed(0)}',
                          style: theme.getTextStyle(
                            fontSize: 12.5,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                        Slider(
                          value: _limiteAjustado,
                          min: 0,
                          max: 10000,
                          divisions: 20,
                          activeColor: theme.buttonColor,
                          inactiveColor:
                              theme.borderColor.withValues(alpha: 0.5),
                          onChanged: (v) =>
                              setState(() => _limiteAjustado = v),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: theme.borderColor),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () => DialogConfirmacaoPrevioBanco.exibir(
                              context: context,
                              theme: theme,
                              tituloOperacao: 'Ajuste de limite',
                              valorResumo:
                                  'R\$ ${_limiteAjustado.toStringAsFixed(2).replaceAll('.', ',')}',
                              icone: Icons.tune_rounded,
                              detalhes: {
                                'Limite solicitado':
                                    'R\$ ${_limiteAjustado.toStringAsFixed(2).replaceAll('.', ',')}',
                                'Tipo': 'Controle pessoal do cartão',
                              },
                            ),
                            child: Text(
                              'Aplicar ajuste',
                              style: theme.getTextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: theme.textColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  Text(
                    'Compras na fatura',
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  EstadoVazioContainer(
                    theme: theme,
                    mensagem: 'Nenhuma compra lançada na fatura atual.',
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
