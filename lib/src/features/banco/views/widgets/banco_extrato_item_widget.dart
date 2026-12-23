import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/features/banco/models/lancamento_carteira.dart';
import 'package:nous/src/features/banco/services/dinheiro_centavos_helper.dart';

/// Item reutilizável de extrato bancário com visualização de comprovante.
class BancoExtratoItemWidget extends StatelessWidget {
  final AppTheme theme;
  final LancamentoCarteira lancamento;
  final String moeda;
  final bool ocultarValores;

  const BancoExtratoItemWidget({
    super.key,
    required this.theme,
    required this.lancamento,
    required this.moeda,
    this.ocultarValores = false,
  });

  static String simboloMoeda(String moeda) {
    switch (moeda) {
      case 'USD':
        return '\$ ';
      case 'EUR':
        return '€ ';
      default:
        return 'R\$ ';
    }
  }

  static String nomeMoeda(String moeda) {
    switch (moeda) {
      case 'USD':
        return 'Dólar';
      case 'EUR':
        return 'Euro';
      default:
        return 'Real';
    }
  }

  static String formatarValor(
    int centavos,
    String moeda, {
    bool ocultar = false,
  }) {
    if (ocultar) return '••••••';
    final numero = DinheiroCentavosHelper.formatarBrl(
      centavos,
      incluirSimbolo: false,
    );
    return '${simboloMoeda(moeda)}$numero';
  }

  static String formatarData(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} às $h:$min';
  }

  void _abrirComprovante(BuildContext context) {
    final ehCredito = lancamento.tipo.ehCredito;
    showDialog<void>(
      context: context,
      builder: (ctx) => DialogPadraoNous(
        theme: theme,
        maxWidth: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: theme.backgroundColor.withValues(alpha: 0.6),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    ehCredito
                        ? Icons.arrow_downward_rounded
                        : Icons.arrow_upward_rounded,
                    size: 20,
                    color: ehCredito ? theme.textColor : theme.dangerColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Comprovante',
                    style: theme.getTextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              '${ehCredito ? '+' : '-'} ${formatarValor(lancamento.valorCentavos, moeda)}',
              style: theme.getTextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: ehCredito ? theme.textColor : theme.dangerColor,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.backgroundColor.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: theme.borderColor.withValues(alpha: 0.6),
                ),
              ),
              child: Column(
                children: [
                  _linha(
                    'Descrição',
                    lancamento.descricao.isNotEmpty
                        ? lancamento.descricao
                        : (ehCredito ? 'Entrada na conta' : 'Saída da conta'),
                  ),
                  _linha('Tipo', ehCredito ? 'Crédito' : 'Débito'),
                  _linha('Moeda', nomeMoeda(moeda)),
                  _linha('Data e hora', formatarData(lancamento.criadaEm)),
                  _linha('Identificador', lancamento.id),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.buttonColor,
                  foregroundColor: theme.buttonTextColor,
                ),
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  'Fechar',
                  style: theme.getTextStyle(
                    fontWeight: FontWeight.bold,
                    color: theme.buttonTextColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _linha(String rotulo, String valor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              rotulo,
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Text(
              valor,
              textAlign: TextAlign.right,
              style: theme.getTextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: theme.textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ehCredito = lancamento.tipo.ehCredito;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: CardHoverNous(
        theme: theme,
        padding: const EdgeInsets.all(12),
        onTap: () => _abrirComprovante(context),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: theme.backgroundColor.withValues(alpha: 0.6),
                shape: BoxShape.circle,
              ),
              child: Icon(
                ehCredito
                    ? Icons.arrow_downward_rounded
                    : Icons.arrow_upward_rounded,
                size: 18,
                color: ehCredito ? theme.textColor : theme.dangerColor,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lancamento.descricao.isNotEmpty
                        ? lancamento.descricao
                        : (ehCredito ? 'Entrada na conta' : 'Saída da conta'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.getTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  Text(
                    formatarData(lancamento.criadaEm),
                    style: theme.getTextStyle(
                      fontSize: 11,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '${ehCredito ? '+' : '-'} ${formatarValor(lancamento.valorCentavos, moeda, ocultar: ocultarValores)}',
              style: theme.getTextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: ehCredito ? theme.textColor : theme.dangerColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
