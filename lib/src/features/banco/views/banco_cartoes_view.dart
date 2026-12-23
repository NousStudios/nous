import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/themed_switch.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/banco/views/widgets/banco_cartao_visual_widget.dart';
import 'package:nous/src/features/banco/views/widgets/dialog_confirmacao_previo_banco.dart';

/// Gestão de cartões físicos e virtuais com bloqueio instantâneo.
class BancoCartoesView extends StatefulWidget {
  const BancoCartoesView({super.key});

  @override
  State<BancoCartoesView> createState() => _BancoCartoesViewState();
}

class _BancoCartoesViewState extends State<BancoCartoesView> {
  bool _fisicoBloqueado = false;
  bool _aproximacaoAtiva = true;
  bool _comprasOnlineAtivas = true;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final titular = auth.contaAtual?.nome ?? 'Titular Nous';

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Meus cartões',
            showBackButton: true,
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                children: [
                  Text(
                    'Cartão físico',
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  BancoCartaoVisualWidget(
                    theme: theme,
                    titular: titular,
                    finalCartao: '4821',
                    bloqueado: _fisicoBloqueado,
                  ),
                  const SizedBox(height: 14),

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
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Bloquear cartão',
                                    style: theme.getTextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.bold,
                                      color: theme.textColor,
                                    ),
                                  ),
                                  Text(
                                    'Impede novas compras temporariamente',
                                    style: theme.getTextStyle(
                                      fontSize: 11.5,
                                      color: theme.secondaryTextColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ThemedSwitch(
                              theme: theme,
                              value: _fisicoBloqueado,
                              onChanged: (v) =>
                                  setState(() => _fisicoBloqueado = v),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Pagamento por aproximação',
                                style: theme.getTextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: theme.textColor,
                                ),
                              ),
                            ),
                            ThemedSwitch(
                              theme: theme,
                              value: _aproximacaoAtiva,
                              onChanged: (v) =>
                                  setState(() => _aproximacaoAtiva = v),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Compras pela internet',
                                style: theme.getTextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: theme.textColor,
                                ),
                              ),
                            ),
                            ThemedSwitch(
                              theme: theme,
                              value: _comprasOnlineAtivas,
                              onChanged: (v) =>
                                  setState(() => _comprasOnlineAtivas = v),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  Text(
                    'Cartão virtual',
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  CardHoverNous(
                    theme: theme,
                    padding: const EdgeInsets.all(14),
                    onTap: () => DialogConfirmacaoPrevioBanco.exibir(
                      context: context,
                      theme: theme,
                      tituloOperacao: 'Criar cartão virtual',
                      valorResumo: 'Proteção extra para assinaturas e compras online',
                      icone: Icons.add_card_rounded,
                      detalhes: const {
                        'Tipo': 'Virtual recorrente ou temporário',
                        'Segurança': 'Dados tokenizados no emissor',
                      },
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: theme.backgroundColor.withValues(alpha: 0.6),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.add_card_rounded,
                            size: 20,
                            color: theme.textColor,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Criar cartão virtual',
                                style: theme.getTextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                              Text(
                                'Ideal para compras online com limite separado',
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
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
