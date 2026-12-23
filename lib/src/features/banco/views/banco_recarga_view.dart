import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/banco/views/widgets/dialog_confirmacao_previo_banco.dart';

/// Tela de recarga de celular e bilhete de transporte.
class BancoRecargaView extends StatefulWidget {
  const BancoRecargaView({super.key});

  @override
  State<BancoRecargaView> createState() => _BancoRecargaViewState();
}

class _BancoRecargaViewState extends State<BancoRecargaView> {
  final _numeroCtrl = TextEditingController();
  String _operadora = 'Vivo';
  String _valorSelecionado = '20,00';

  static const _operadoras = ['Vivo', 'Claro', 'TIM', 'Oi', 'Transporte'];
  static const _valores = ['15,00', '20,00', '30,00', '50,00', '100,00'];

  @override
  void dispose() {
    _numeroCtrl.dispose();
    super.dispose();
  }

  void _confirmarRecarga(AppTheme theme) {
    final numero = _numeroCtrl.text.trim();
    if (numero.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: theme.dangerColor,
          content: Text(
            'Informe o número com DDD ou código do cartão.',
            style: theme.getTextStyle(color: theme.buttonTextColor),
          ),
        ),
      );
      return;
    }
    DialogConfirmacaoPrevioBanco.exibir(
      context: context,
      theme: theme,
      tituloOperacao: 'Confirmar recarga',
      valorResumo: 'R\$ $_valorSelecionado',
      icone: Icons.phone_android_rounded,
      detalhes: {
        'Operadora': _operadora,
        'Número': numero,
        'Pagamento': 'Saldo da Conta Nous',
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
            title: 'Recarga',
            showBackButton: true,
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                children: [
                  Text(
                    'Qual número você quer recarregar?',
                    style: theme.getTextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ThemedTextField(
                    theme: theme,
                    controller: _numeroCtrl,
                    label: '(DDD) 99999-9999 ou código do bilhete',
                    tipoDeTeclado: TextInputType.phone,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Operadora ou serviço',
                    style: theme.getTextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _operadoras.map((op) {
                      final ativo = _operadora == op;
                      return CardHoverNous(
                        theme: theme,
                        selecionado: ativo,
                        borderRadius: 20,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        onTap: () => setState(() => _operadora = op),
                        child: Text(
                          op,
                          style: theme.getTextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: ativo
                                ? theme.textColor
                                : theme.secondaryTextColor,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Valor da recarga',
                    style: theme.getTextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _valores.map((v) {
                      final ativo = _valorSelecionado == v;
                      return CardHoverNous(
                        theme: theme,
                        selecionado: ativo,
                        borderRadius: 12,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        onTap: () => setState(() => _valorSelecionado = v),
                        child: Text(
                          'R\$ $v',
                          style: theme.getTextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: ativo
                                ? theme.textColor
                                : theme.secondaryTextColor,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 22),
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
                      onPressed: () => _confirmarRecarga(theme),
                      child: Text(
                        'Continuar recarga de R\$ $_valorSelecionado',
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
