import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/banco/views/banco_pix_view.dart';
import 'package:nous/src/features/banco/views/widgets/dialog_confirmacao_previo_banco.dart';

/// Tela de pagamento de boletos, contas de consumo e Pix.
class BancoPagarView extends StatefulWidget {
  const BancoPagarView({super.key});

  @override
  State<BancoPagarView> createState() => _BancoPagarViewState();
}

class _BancoPagarViewState extends State<BancoPagarView> {
  final _codigoBarrasCtrl = TextEditingController();

  @override
  void dispose() {
    _codigoBarrasCtrl.dispose();
    super.dispose();
  }

  void _confirmarBoleto(AppTheme theme) {
    final codigo = _codigoBarrasCtrl.text.trim();
    if (codigo.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: theme.dangerColor,
          content: Text(
            'Digite a linha digitável do boleto para continuar.',
            style: theme.getTextStyle(color: theme.buttonTextColor),
          ),
        ),
      );
      return;
    }
    DialogConfirmacaoPrevioBanco.exibir(
      context: context,
      theme: theme,
      tituloOperacao: 'Pagamento de boleto',
      valorResumo: 'Conferência de título',
      icone: Icons.receipt_long_outlined,
      detalhes: {
        'Linha digitável':
            codigo.length > 30 ? '${codigo.substring(0, 30)}...' : codigo,
        'Forma': 'Saldo da Conta Nous',
        'Tarifa': 'R\$ 0,00',
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Pagar',
            showBackButton: true,
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                children: [
                  Text(
                    'O que você deseja pagar hoje?',
                    style: theme.getTextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 16),

                  CardHoverNous(
                    theme: theme,
                    padding: const EdgeInsets.all(14),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const BancoPixView()),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.pix_rounded, size: 22, color: theme.textColor),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Pagar com Pix',
                                style: theme.getTextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                              Text(
                                'Leia um QR Code ou cole o código Pix',
                                style: theme.getTextStyle(
                                  fontSize: 12,
                                  color: theme.secondaryTextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: theme.secondaryTextColor,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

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
                        Row(
                          children: [
                            Icon(
                              Icons.receipt_long_outlined,
                              size: 20,
                              color: theme.textColor,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Pagar boleto ou conta',
                              style: theme.getTextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: theme.textColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ThemedTextField(
                          theme: theme,
                          controller: _codigoBarrasCtrl,
                          label: 'Digite os números do código de barras',
                          tipoDeTeclado: TextInputType.number,
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.buttonColor,
                            foregroundColor: theme.buttonTextColor,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => _confirmarBoleto(theme),
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: Text(
                            'Continuar pagamento',
                            style: theme.getTextStyle(
                              fontWeight: FontWeight.bold,
                              color: theme.buttonTextColor,
                            ),
                          ),
                        ),
                      ],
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
