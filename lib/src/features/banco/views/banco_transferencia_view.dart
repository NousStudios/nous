import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/banco/views/widgets/banco_extrato_item_widget.dart';
import 'package:nous/src/features/banco/views/widgets/dialog_confirmacao_previo_banco.dart';

/// Tela oficial de transferência entre contas Nous, Pix ou CPF.
class BancoTransferenciaView extends StatefulWidget {
  final String moedaInicial;
  final String? tituloCustomizado;

  const BancoTransferenciaView({
    super.key,
    this.moedaInicial = 'BRL',
    this.tituloCustomizado,
  });

  @override
  State<BancoTransferenciaView> createState() => _BancoTransferenciaViewState();
}

class _BancoTransferenciaViewState extends State<BancoTransferenciaView> {
  final _valorCtrl = TextEditingController();
  final _destinoCtrl = TextEditingController();
  final _descricaoCtrl = TextEditingController();
  late String _moeda;
  String _tipoChave = 'CPF';

  static const _valoresSugeridos = ['50,00', '100,00', '250,00', '500,00'];
  static const _tiposChave = ['CPF', 'Telefone', 'E-mail', 'Chave aleatória'];

  @override
  void initState() {
    super.initState();
    _moeda = widget.moedaInicial;
  }

  @override
  void dispose() {
    _valorCtrl.dispose();
    _destinoCtrl.dispose();
    _descricaoCtrl.dispose();
    super.dispose();
  }

  void _confirmarTransferencia(AppTheme theme) {
    final valor = _valorCtrl.text.trim();
    final destino = _destinoCtrl.text.trim();
    if (valor.isEmpty || destino.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: theme.dangerColor,
          content: Text(
            'Informe o valor e o destinatário para continuar.',
            style: theme.getTextStyle(color: theme.buttonTextColor),
          ),
        ),
      );
      return;
    }

    final simbolo = BancoExtratoItemWidget.simboloMoeda(_moeda);
    DialogConfirmacaoPrevioBanco.exibir(
      context: context,
      theme: theme,
      tituloOperacao: 'Confirmar transferência',
      valorResumo: '$simbolo$valor',
      icone: Icons.swap_horiz_rounded,
      detalhes: {
        'Moeda': BancoExtratoItemWidget.nomeMoeda(_moeda),
        'Tipo de chave': _tipoChave,
        'Destinatário': destino,
        if (_descricaoCtrl.text.trim().isNotEmpty)
          'Mensagem': _descricaoCtrl.text.trim(),
        'Quando': 'Agora',
        'Tarifa': '${simbolo}0,00',
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final simbolo = BancoExtratoItemWidget.simboloMoeda(_moeda);
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: CustomAppBar(
            title: widget.tituloCustomizado ?? 'Transferir',
            showBackButton: true,
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                children: [
                  Text(
                    'Qual é o valor da transferência?',
                    style: theme.getTextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Escolha a moeda e digite o valor que deseja enviar.',
                    style: theme.getTextStyle(
                      fontSize: 13,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Seletor de moeda
                  Row(
                    children: ['BRL', 'USD', 'EUR'].map((codigo) {
                      final ativo = _moeda == codigo;
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: codigo == 'EUR' ? 0 : 8,
                          ),
                          child: CardHoverNous(
                            theme: theme,
                            selecionado: ativo,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            onTap: () => setState(() => _moeda = codigo),
                            child: Text(
                              BancoExtratoItemWidget.nomeMoeda(codigo),
                              textAlign: TextAlign.center,
                              style: theme.getTextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: ativo
                                    ? theme.textColor
                                    : theme.secondaryTextColor,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  // Campo de valor grande estilo Nubank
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Valor ($simbolo)',
                          style: theme.getTextStyle(
                            fontSize: 12,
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
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _valoresSugeridos.map((v) {
                            return CardHoverNous(
                              theme: theme,
                              destaqueInterno: true,
                              borderRadius: 20,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              onTap: () => setState(() => _valorCtrl.text = v),
                              child: Text(
                                '$simbolo$v',
                                style: theme.getTextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: theme.textColor,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Destinatário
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Para quem você quer transferir?',
                          style: theme.getTextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _tiposChave.map((tipo) {
                            final ativo = _tipoChave == tipo;
                            return CardHoverNous(
                              theme: theme,
                              destaqueInterno: true,
                              selecionado: ativo,
                              borderRadius: 20,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              onTap: () => setState(() => _tipoChave = tipo),
                              child: Text(
                                tipo,
                                style: theme.getTextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: ativo
                                      ? theme.textColor
                                      : theme.secondaryTextColor,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 12),
                        ThemedTextField(
                          theme: theme,
                          controller: _destinoCtrl,
                          label: 'Digite o $_tipoChave do destinatário',
                        ),
                        const SizedBox(height: 12),
                        ThemedTextField(
                          theme: theme,
                          controller: _descricaoCtrl,
                          label: 'Escreva uma mensagem (opcional)',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.buttonColor,
                        foregroundColor: theme.buttonTextColor,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => _confirmarTransferencia(theme),
                      icon: const Icon(Icons.send_rounded, size: 18),
                      label: Text(
                        'Continuar para revisão',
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
