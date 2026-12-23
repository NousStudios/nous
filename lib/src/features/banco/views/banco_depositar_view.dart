import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/banco/views/widgets/banco_extrato_item_widget.dart';
import 'package:nous/src/features/banco/views/widgets/dialog_confirmacao_previo_banco.dart';

/// Tela de depósito na Conta Nous (Pix, boleto ou transferência).
class BancoDepositarView extends StatefulWidget {
  final String moedaInicial;

  const BancoDepositarView({super.key, this.moedaInicial = 'BRL'});

  @override
  State<BancoDepositarView> createState() => _BancoDepositarViewState();
}

class _BancoDepositarViewState extends State<BancoDepositarView> {
  final _valorCtrl = TextEditingController();
  String _metodo = 'Pix';

  @override
  void dispose() {
    _valorCtrl.dispose();
    super.dispose();
  }

  void _gerarDeposito(AppTheme theme) {
    final valor = _valorCtrl.text.trim();
    if (valor.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: theme.dangerColor,
          content: Text(
            'Informe o valor que deseja depositar.',
            style: theme.getTextStyle(color: theme.buttonTextColor),
          ),
        ),
      );
      return;
    }
    final simbolo = BancoExtratoItemWidget.simboloMoeda(widget.moedaInicial);
    DialogConfirmacaoPrevioBanco.exibir(
      context: context,
      theme: theme,
      tituloOperacao: 'Depósito via $_metodo',
      valorResumo: '$simbolo$valor',
      icone: Icons.arrow_downward_rounded,
      detalhes: {
        'Moeda': BancoExtratoItemWidget.nomeMoeda(widget.moedaInicial),
        'Método': _metodo,
        'Prazo': _metodo == 'Pix' ? 'Imediato' : 'Até 2 dias úteis',
        'Tarifa': '${simbolo}0,00',
      },
    );
  }

  Widget _opcaoMetodo(AppTheme theme, String titulo, String desc, IconData ic) {
    final ativo = _metodo == titulo;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CardHoverNous(
        theme: theme,
        selecionado: ativo,
        padding: const EdgeInsets.all(14),
        onTap: () => setState(() => _metodo = titulo),
        child: Row(
          children: [
            Icon(ic, size: 22, color: theme.textColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: theme.getTextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  Text(
                    desc,
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              ativo ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 20,
              color: ativo ? theme.textColor : theme.secondaryTextColor,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final simbolo = BancoExtratoItemWidget.simboloMoeda(widget.moedaInicial);
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Depositar',
            showBackButton: true,
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                children: [
                  Text(
                    'Como você prefere depositar?',
                    style: theme.getTextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _opcaoMetodo(
                    theme,
                    'Pix',
                    'Cai na hora, sem custo e a qualquer momento.',
                    Icons.pix_rounded,
                  ),
                  _opcaoMetodo(
                    theme,
                    'Boleto',
                    'Gere um boleto e pague em qualquer banco ou lotérica.',
                    Icons.receipt_long_outlined,
                  ),
                  _opcaoMetodo(
                    theme,
                    'Transferência',
                    'Receba de outra conta usando agência e número.',
                    Icons.account_balance_outlined,
                  ),
                  const SizedBox(height: 10),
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
                          'Valor do depósito ($simbolo)',
                          style: theme.getTextStyle(
                            fontSize: 12.5,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ThemedTextField(
                          theme: theme,
                          controller: _valorCtrl,
                          label: 'Valor ($simbolo)',
                          tipoDeTeclado: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.buttonColor,
                            foregroundColor: theme.buttonTextColor,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => _gerarDeposito(theme),
                          icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                          label: Text(
                            'Gerar instruções de depósito',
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
