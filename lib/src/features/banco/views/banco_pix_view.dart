import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/banco/views/banco_cobrar_view.dart';
import 'package:nous/src/features/banco/views/banco_transferencia_view.dart';
import 'package:nous/src/features/banco/views/widgets/dialog_confirmacao_previo_banco.dart';

/// Área Pix completa estilo Nubank, seguindo o Design System Nous.
class BancoPixView extends StatefulWidget {
  const BancoPixView({super.key});

  @override
  State<BancoPixView> createState() => _BancoPixViewState();
}

class _BancoPixViewState extends State<BancoPixView> {
  final _copiaColaCtrl = TextEditingController();

  @override
  void dispose() {
    _copiaColaCtrl.dispose();
    super.dispose();
  }

  void _abrirCopiaECola(AppTheme theme) {
    final codigo = _copiaColaCtrl.text.trim();
    if (codigo.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: theme.dangerColor,
          content: Text(
            'Cole um código Pix antes de continuar.',
            style: theme.getTextStyle(color: theme.buttonTextColor),
          ),
        ),
      );
      return;
    }
    DialogConfirmacaoPrevioBanco.exibir(
      context: context,
      theme: theme,
      tituloOperacao: 'Pix Copia e Cola',
      valorResumo: 'Pagamento via código Pix',
      icone: Icons.pix_rounded,
      detalhes: {
        'Código': codigo.length > 28 ? '${codigo.substring(0, 28)}...' : codigo,
        'Modalidade': 'Liquidação imediata',
        'Tarifa': 'R\$ 0,00',
      },
    );
  }

  Widget _acaoCircular({
    required AppTheme theme,
    required IconData icone,
    required String titulo,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: CardHoverNous(
        theme: theme,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        onTap: onTap,
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: theme.backgroundColor.withValues(alpha: 0.65),
                shape: BoxShape.circle,
                border: Border.all(
                  color: theme.borderColor.withValues(alpha: 0.7),
                ),
              ),
              child: Icon(icone, size: 22, color: theme.textColor),
            ),
            const SizedBox(height: 8),
            Text(
              titulo,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.getTextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: theme.textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _itemOpcao({
    required AppTheme theme,
    required IconData icone,
    required String titulo,
    required String subtitulo,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CardHoverNous(
        theme: theme,
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Row(
          children: [
            Icon(icone, size: 22, color: theme.textColor),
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
                    subtitulo,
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
              size: 20,
              color: theme.secondaryTextColor,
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
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Área Pix',
            showBackButton: true,
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                children: [
                  Text(
                    'Envie e receba pagamentos a qualquer hora e dia da semana, sem pagar nada por isso.',
                    style: theme.getTextStyle(
                      fontSize: 14,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 18),

                  Text(
                    'Enviar',
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _acaoCircular(
                        theme: theme,
                        icone: Icons.swap_horiz_rounded,
                        titulo: 'Transferir',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const BancoTransferenciaView(
                              tituloCustomizado: 'Transferir com Pix',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _acaoCircular(
                        theme: theme,
                        icone: Icons.qr_code_scanner_rounded,
                        titulo: 'Ler QR Code',
                        onTap: () => DialogConfirmacaoPrevioBanco.exibir(
                          context: context,
                          theme: theme,
                          tituloOperacao: 'Leitura de QR Code Pix',
                          valorResumo: 'Abertura da câmera para leitura',
                          icone: Icons.qr_code_scanner_rounded,
                          detalhes: const {
                            'Modalidade': 'QR Code estático ou dinâmico',
                            'Tarifa': 'R\$ 0,00',
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      _acaoCircular(
                        theme: theme,
                        icone: Icons.calendar_today_outlined,
                        titulo: 'Programar',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const BancoTransferenciaView(
                              tituloCustomizado: 'Programar Pix',
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Pix Copia e Cola inline
                  Container(
                    padding: const EdgeInsets.all(14),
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
                          'Pix Copia e Cola',
                          style: theme.getTextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ThemedTextField(
                          theme: theme,
                          controller: _copiaColaCtrl,
                          label: 'Cole aqui o código Pix recebido',
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.buttonColor,
                            foregroundColor: theme.buttonTextColor,
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => _abrirCopiaECola(theme),
                          child: Text(
                            'Continuar com este código',
                            style: theme.getTextStyle(
                              fontWeight: FontWeight.bold,
                              color: theme.buttonTextColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  Text(
                    'Receber',
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _itemOpcao(
                    theme: theme,
                    icone: Icons.request_quote_outlined,
                    titulo: 'Cobrar',
                    subtitulo: 'Crie um QR Code ou link de pagamento',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const BancoCobrarView(),
                      ),
                    ),
                  ),
                  _itemOpcao(
                    theme: theme,
                    icone: Icons.key_outlined,
                    titulo: 'Registrar ou trazer chaves',
                    subtitulo: 'Gerencie seu CPF, e-mail, telefone ou chave aleatória',
                    onTap: () => DialogConfirmacaoPrevioBanco.exibir(
                      context: context,
                      theme: theme,
                      tituloOperacao: 'Minhas chaves Pix',
                      valorResumo: 'Registro de chave na carteira Nous',
                      icone: Icons.key_outlined,
                      detalhes: const {
                        'Chaves suportadas': 'CPF, e-mail, telefone e aleatória',
                        'Portabilidade': 'Disponível na ativação do arranjo Pix',
                      },
                    ),
                  ),
                  _itemOpcao(
                    theme: theme,
                    icone: Icons.tune_rounded,
                    titulo: 'Configurar Pix',
                    subtitulo: 'Ajuste limites diurnos e noturnos e contatos favoritos',
                    onTap: () => DialogConfirmacaoPrevioBanco.exibir(
                      context: context,
                      theme: theme,
                      tituloOperacao: 'Limites e segurança Pix',
                      valorResumo: 'Configuração de limite diário',
                      icone: Icons.tune_rounded,
                      detalhes: const {
                        'Período diurno': '06h00 às 20h00',
                        'Período noturno': '20h00 às 06h00',
                        'Proteção': 'Confirmação por biometria ou PIN',
                      },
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
