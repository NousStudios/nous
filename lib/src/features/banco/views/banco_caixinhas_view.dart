import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/features/banco/views/widgets/dialog_confirmacao_previo_banco.dart';

/// Tela de Caixinhas e organização de metas financeiras.
class BancoCaixinhasView extends StatelessWidget {
  const BancoCaixinhasView({super.key});

  static const _sugestoes = <(String, String, IconData)>[
    (
      'Reserva de emergência',
      'Segurança financeira para imprevistos do dia a dia',
      Icons.shield_outlined,
    ),
    (
      'Meu objetivo',
      'Viagem, reforma, equipamento ou projeto pessoal',
      Icons.flag_outlined,
    ),
    (
      'Fundo coletivo',
      'Meta compartilhada com transparência total para o grupo',
      Icons.groups_outlined,
    ),
    (
      'Estudos',
      'Cursos, livros e formação continuada',
      Icons.school_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Caixinhas',
            showBackButton: true,
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                children: [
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
                        Text(
                          'Total guardado',
                          style: theme.getTextStyle(
                            fontSize: 12.5,
                            color: theme.secondaryTextColor,
                          ),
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
                          'Separe dinheiro por objetivo sem misturar com o saldo do dia a dia.',
                          style: theme.getTextStyle(
                            fontSize: 12,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Criar uma caixinha',
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ..._sugestoes.map((item) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: CardHoverNous(
                        theme: theme,
                        padding: const EdgeInsets.all(14),
                        onTap: () => DialogConfirmacaoPrevioBanco.exibir(
                          context: context,
                          theme: theme,
                          tituloOperacao: 'Nova caixinha',
                          valorResumo: item.$1,
                          icone: item.$3,
                          detalhes: {
                            'Objetivo': item.$1,
                            'Descrição': item.$2,
                            'Liquidez': 'Resgate conforme regra escolhida',
                          },
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: theme.backgroundColor
                                    .withValues(alpha: 0.6),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                item.$3,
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
                                    item.$1,
                                    style: theme.getTextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: theme.textColor,
                                    ),
                                  ),
                                  Text(
                                    item.$2,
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
                    );
                  }),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
