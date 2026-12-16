import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

String _formatarReais(double valor) =>
    'R\$ ${valor.toStringAsFixed(2).replaceAll('.', ',')}';

/// Painel compacto para informar valor recebido em dinheiro e exibir troco
/// no fechamento de conta da mesa.
class PainelTrocoMesaWidget extends StatelessWidget {
  final AppTheme theme;
  final TextEditingController valorRecebidoController;
  final double totalFinal;
  final double troco;
  final VoidCallback onAlterado;

  const PainelTrocoMesaWidget({
    super.key,
    required this.theme,
    required this.valorRecebidoController,
    required this.totalFinal,
    required this.troco,
    required this.onAlterado,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: theme.borderColor.withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: TextField(
              controller: valorRecebidoController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]')),
              ],
              style: theme.getTextStyle(fontSize: 13, color: theme.textColor),
              decoration: InputDecoration(
                labelText: 'Valor recebido (opcional)',
                hintText: _formatarReais(totalFinal),
                labelStyle: theme.getTextStyle(
                  fontSize: 11,
                  color: theme.secondaryTextColor,
                ),
                hintStyle: theme.getTextStyle(
                  fontSize: 12,
                  color: theme.secondaryTextColor.withValues(alpha: 0.7),
                ),
                prefixText: 'R\$ ',
                prefixStyle: theme.getTextStyle(
                  fontSize: 13,
                  color: theme.secondaryTextColor,
                ),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: theme.borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(
                    color: theme.borderColor.withValues(alpha: 0.7),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: theme.textColor),
                ),
              ),
              onChanged: (_) => onAlterado(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'Troco',
                  style: theme.getTextStyle(
                    fontSize: 11,
                    color: theme.secondaryTextColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _formatarReais(troco),
                  style: theme.getTextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
