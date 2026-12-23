import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/banco/views/widgets/dialog_confirmacao_previo_banco.dart';

/// Tela para gerar cobranças por link ou QR Code.
class BancoCobrarView extends StatefulWidget {
  const BancoCobrarView({super.key});

  @override
  State<BancoCobrarView> createState() => _BancoCobrarViewState();
}

class _BancoCobrarViewState extends State<BancoCobrarView> {
  final _valorCtrl = TextEditingController();
  final _descricaoCtrl = TextEditingController();

  @override
  void dispose() {
    _valorCtrl.dispose();
    _descricaoCtrl.dispose();
    super.dispose();
  }

  void _gerarCobranca(AppTheme theme) {
    final valor = _valorCtrl.text.trim();
    if (valor.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: theme.dangerColor,
          content: Text(
            'Informe o valor da cobrança.',
            style: theme.getTextStyle(color: theme.buttonTextColor),
          ),
        ),
      );
      return;
    }
    DialogConfirmacaoPrevioBanco.exibir(
      context: context,
      theme: theme,
      tituloOperacao: 'Gerar cobrança',
      valorResumo: 'R\$ $valor',
      icone: Icons.request_quote_outlined,
      detalhes: {
        'Valor': 'R\$ $valor',
        if (_descricaoCtrl.text.trim().isNotEmpty)
          'Descrição': _descricaoCtrl.text.trim(),
        'Formato': 'QR Code e link compartilhável',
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
            title: 'Cobrar',
            showBackButton: true,
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                children: [
                  Text(
                    'Qual valor você quer receber?',
                    style: theme.getTextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Gere uma cobrança rápida para serviços, entregas ou divisão de despesas.',
                    style: theme.getTextStyle(
                      fontSize: 13,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 16),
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
                        ThemedTextField(
                          theme: theme,
                          controller: _valorCtrl,
                          label: 'Valor em R\$ (ex.: 45,00)',
                          tipoDeTeclado: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ThemedTextField(
                          theme: theme,
                          controller: _descricaoCtrl,
                          label: 'Motivo ou descrição (opcional)',
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.buttonColor,
                            foregroundColor: theme.buttonTextColor,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => _gerarCobranca(theme),
                          icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                          label: Text(
                            'Gerar QR Code e link',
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
