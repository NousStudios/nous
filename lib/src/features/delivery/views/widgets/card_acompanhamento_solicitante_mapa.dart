import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';

/// Card de acompanhamento exibido no mapa para o solicitante (cliente/passageiro/loja),
/// incluindo botões de aceitar/recusar quando o motorista envia uma contraproposta.
class CardAcompanhamentoSolicitanteMapa extends StatelessWidget {
  final AppTheme theme;
  final CorridaFrete corrida;
  final ValueChanged<bool> onResponderNegociacao;
  final VoidCallback onCancelarSolicitacao;

  const CardAcompanhamentoSolicitanteMapa({
    super.key,
    required this.theme,
    required this.corrida,
    required this.onResponderNegociacao,
    required this.onCancelarSolicitacao,
  });

  @override
  Widget build(BuildContext context) {
    final emNegociacao = corrida.status == StatusCorridaFrete.negociando;
    final podeCancelar = corrida.status == StatusCorridaFrete.aguardando ||
        corrida.status == StatusCorridaFrete.negociando;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: emNegociacao ? theme.textColor : theme.borderColor,
          width: emNegociacao ? 1.5 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.two_wheeler_rounded,
                size: 20,
                color: theme.textColor,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${corrida.codigoExibicao} • ${corrida.status.rotulo}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.getTextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    Text(
                      corrida.motoristaNome.isNotEmpty
                          ? '${corrida.motoristaNome}${corrida.veiculoResumo.isNotEmpty ? ' • ${corrida.veiculoResumo}' : ''}'
                          : 'Destino: ${corrida.destinoEndereco}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.getTextStyle(
                        fontSize: 11,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (podeCancelar && !emNegociacao)
                IconButton(
                  tooltip: 'Cancelar solicitação',
                  onPressed: onCancelarSolicitacao,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: theme.dangerColor,
                  ),
                ),
            ],
          ),
          if (corrida.codigoConfirmacaoEntrega.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: theme.backgroundColor.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: theme.borderColor.withValues(alpha: 0.7),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Código de segurança (passar ao entregador):',
                    style: theme.getTextStyle(
                      fontSize: 11,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  Text(
                    corrida.codigoConfirmacaoEntrega,
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (emNegociacao) ...[
            const SizedBox(height: 10),
            Text(
              'O motorista propôs R\$ ${(corrida.valorNegociado ?? corrida.valorProposto).toStringAsFixed(2).replaceAll('.', ',')} pela rota:',
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.textColor,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => onResponderNegociacao(false),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: theme.dangerColor),
                    ),
                    child: Text(
                      'Recusar',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.dangerColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => onResponderNegociacao(true),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: theme.buttonColor,
                      foregroundColor: theme.buttonTextColor,
                      side: BorderSide(color: theme.borderColor),
                    ),
                    child: Text(
                      'Aceitar Valor',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: theme.buttonTextColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
