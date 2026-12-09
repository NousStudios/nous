import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';

/// Card compacto exibido na tela Busca e Mapa quando o motorista possui
/// uma corrida/entrega em andamento (etapa 1: coleta -> etapa 2: entrega).
class CardCorridaAtivaMapa extends StatelessWidget {
  final AppTheme theme;
  final CorridaFrete corrida;
  final VoidCallback onAvancarEtapa;
  final VoidCallback onAbrirRotaNoMapa;

  const CardCorridaAtivaMapa({
    super.key,
    required this.theme,
    required this.corrida,
    required this.onAvancarEtapa,
    required this.onAbrirRotaNoMapa,
  });

  @override
  Widget build(BuildContext context) {
    final indoRetirar = corrida.status == StatusCorridaFrete.coletando ||
        corrida.status == StatusCorridaFrete.aceita;
    final tituloEtapa = indoRetirar ? 'Etapa 1 • Retirar em' : 'Etapa 2 • Entregar em';
    final endereco = indoRetirar
        ? '${corrida.origemEndereco}${corrida.origemNumero.isNotEmpty ? ', ${corrida.origemNumero}' : ''}'
        : '${corrida.destinoEndereco}${corrida.destinoNumero.isNotEmpty ? ', ${corrida.destinoNumero}' : ''}';
    final textoBotao = indoRetirar ? 'Cheguei / Retirei' : 'Concluir Entrega';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.textColor, width: 1.4),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Ver rota no mapa',
            onPressed: onAbrirRotaNoMapa,
            icon: Icon(Icons.directions_rounded, color: theme.textColor),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$tituloEtapa (${corrida.codigoExibicao.isNotEmpty ? corrida.codigoExibicao : 'Rota'})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.getTextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: theme.secondaryTextColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  endereco.isNotEmpty ? endereco : 'Endereço no mapa',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.getTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: theme.textColor,
                  ),
                ),
                if (corrida.valorEfetivo > 0) ...[
                  const SizedBox(height: 2),
                  Text(
                    corrida.valorMotoristaLiquido > 0
                        ? 'Você recebe R\$ ${corrida.valorMotoristaLiquido.toStringAsFixed(2).replaceAll('.', ',')} • Taxa Nous (${corrida.taxaPlataformaPercentual.toStringAsFixed(0)}%): R\$ ${corrida.taxaPlataformaValor.toStringAsFixed(2).replaceAll('.', ',')}'
                        : 'Valor: R\$ ${corrida.valorEfetivo.toStringAsFixed(2).replaceAll('.', ',')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.getTextStyle(
                      fontSize: 10.5,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: onAvancarEtapa,
            style: OutlinedButton.styleFrom(
              backgroundColor: theme.buttonColor,
              foregroundColor: theme.buttonTextColor,
              side: BorderSide(color: theme.borderColor),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            child: Text(
              textoBotao,
              style: theme.getTextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: theme.buttonTextColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
