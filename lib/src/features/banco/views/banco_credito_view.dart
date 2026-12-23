import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/features/banco/views/widgets/dialog_confirmacao_previo_banco.dart';

/// Simulador transparente de crédito solidário.
class BancoCreditoView extends StatefulWidget {
  const BancoCreditoView({super.key});

  @override
  State<BancoCreditoView> createState() => _BancoCreditoViewState();
}

class _BancoCreditoViewState extends State<BancoCreditoView> {
  double _valor = 1000;
  int _parcelas = 6;

  @override
  Widget build(BuildContext context) {
    final valorParcela = _valor / _parcelas;

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Crédito solidário',
            showBackButton: true,
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                children: [
                  Text(
                    'Simule o crédito que faz sentido para você',
                    style: theme.getTextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Regras claras, sem tarifas escondidas e com total transparência sobre parcelas.',
                    style: theme.getTextStyle(
                      fontSize: 13,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 18),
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
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Valor desejado',
                          style: theme.getTextStyle(
                            fontSize: 12.5,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'R\$ ${_valor.toStringAsFixed(2).replaceAll('.', ',')}',
                          style: theme.getTextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        Slider(
                          value: _valor,
                          min: 200,
                          max: 10000,
                          divisions: 49,
                          activeColor: theme.buttonColor,
                          inactiveColor:
                              theme.borderColor.withValues(alpha: 0.5),
                          onChanged: (v) => setState(() => _valor = v),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Número de parcelas: ${_parcelas}x',
                          style: theme.getTextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        Slider(
                          value: _parcelas.toDouble(),
                          min: 2,
                          max: 24,
                          divisions: 22,
                          activeColor: theme.buttonColor,
                          inactiveColor:
                              theme.borderColor.withValues(alpha: 0.5),
                          onChanged: (v) =>
                              setState(() => _parcelas = v.round()),
                        ),
                        const Divider(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Estimativa por parcela',
                              style: theme.getTextStyle(
                                fontSize: 13,
                                color: theme.secondaryTextColor,
                              ),
                            ),
                            Text(
                              '${_parcelas}x de R\$ ${valorParcela.toStringAsFixed(2).replaceAll('.', ',')}',
                              style: theme.getTextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: theme.textColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.buttonColor,
                        foregroundColor: theme.buttonTextColor,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => DialogConfirmacaoPrevioBanco.exibir(
                        context: context,
                        theme: theme,
                        tituloOperacao: 'Solicitação de crédito',
                        valorResumo:
                            'R\$ ${_valor.toStringAsFixed(2).replaceAll('.', ',')}',
                        icone: Icons.volunteer_activism_outlined,
                        detalhes: {
                          'Valor':
                              'R\$ ${_valor.toStringAsFixed(2).replaceAll('.', ',')}',
                          'Parcelamento':
                              '${_parcelas}x de R\$ ${valorParcela.toStringAsFixed(2).replaceAll('.', ',')}',
                          'Modalidade': 'Crédito solidário transparente',
                        },
                      ),
                      child: Text(
                        'Solicitar simulação',
                        style: theme.getTextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: theme.buttonTextColor,
                        ),
                      ),
                    ),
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
