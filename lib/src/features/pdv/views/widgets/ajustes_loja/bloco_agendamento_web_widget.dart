import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_switch.dart';

/// Bloco de configuração que libera ou bloqueia o agendamento de pedidos no Catálogo Web.
class BlocoAgendamentoWebWidget extends StatelessWidget {
  final AppTheme theme;
  final BoxDecoration decoracaoBloco;
  final bool podeEditar;
  final bool permitirAgendamentoWeb;
  final ValueChanged<bool> onAlterar;

  const BlocoAgendamentoWebWidget({
    super.key,
    required this.theme,
    required this.decoracaoBloco,
    required this.podeEditar,
    required this.permitirAgendamentoWeb,
    required this.onAlterar,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: decoracaoBloco,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.event_available_outlined,
                  color: theme.buttonColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Agendamento de Pedidos Web',
                    textAlign: TextAlign.center,
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              'Permite que clientes do catálogo web escolham uma data e horário futuros para receber ou retirar o pedido.',
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: theme.backgroundColor.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: theme.borderColor.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        permitirAgendamentoWeb
                            ? 'Permitir agendar pedidos na web'
                            : 'Agendamento web desativado',
                        style: theme.getTextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        permitirAgendamentoWeb
                            ? 'O cliente poderá escolher data e hora ao finalizar o pedido no link público.'
                            : 'O cliente só poderá enviar pedidos imediatos enquanto a loja estiver aberta.',
                        style: theme.getTextStyle(
                          fontSize: 11,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                ThemedSwitch(
                  theme: theme,
                  value: permitirAgendamentoWeb,
                  onChanged: podeEditar ? onAlterar : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
