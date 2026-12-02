import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/views/widgets/estado_vazio_container.dart';

/// Bloco de solicitações de rota disponíveis na rede para o motorista,
/// destacando automaticamente as corridas em bairros preferenciais.
class BlocoSolicitacoesRotaWidget extends StatelessWidget {
  final AppTheme theme;
  final Loja? loja;
  final List<CorridaFrete> corridasAbertas;
  final bool carregando;
  final VoidCallback onAtualizar;
  final ValueChanged<CorridaFrete> onAbrirOferta;

  const BlocoSolicitacoesRotaWidget({
    super.key,
    required this.theme,
    required this.loja,
    required this.corridasAbertas,
    required this.carregando,
    required this.onAtualizar,
    required this.onAbrirOferta,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Solicitações de Rota (${corridasAbertas.length})',
                style: theme.getTextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: theme.textColor,
                ),
              ),
              IconButton(
                tooltip: 'Atualizar',
                onPressed: onAtualizar,
                icon: Icon(
                  Icons.refresh_rounded,
                  size: 18,
                  color: theme.secondaryTextColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (carregando)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            )
          else if (corridasAbertas.isEmpty)
            EstadoVazioContainer(
              theme: theme,
              mensagem: (loja?.configuracaoMotorista?.online ?? false)
                  ? 'Aguardando novas solicitações de frete ou viagem...'
                  : 'Fique online para começar a receber solicitações.',
            )
          else
            ...() {
              final bairrosPref =
                  (loja?.configuracaoMotorista?.bairrosPreferenciais ??
                          const <String>[])
                      .map((b) => b.trim().toLowerCase())
                      .where((b) => b.isNotEmpty)
                      .toList();
              bool ehPreferencial(CorridaFrete c) {
                if (bairrosPref.isEmpty) return false;
                final texto =
                    '${c.origemEndereco} ${c.origemBairro} ${c.destinoEndereco} ${c.destinoBairro}'
                        .toLowerCase();
                return bairrosPref.any(texto.contains);
              }

              final ordenadas = List<CorridaFrete>.from(corridasAbertas)
                ..sort((a, b) {
                  final pa = ehPreferencial(a) ? 0 : 1;
                  final pb = ehPreferencial(b) ? 0 : 1;
                  return pa.compareTo(pb);
                });

              return ordenadas.map((corrida) {
                final pref = ehPreferencial(corrida);
                return InkWell(
                  onTap: () => onAbrirOferta(corrida),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.backgroundColor.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: pref ? theme.textColor : theme.borderColor,
                        width: pref ? 1.3 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.local_shipping_outlined,
                          color: theme.textColor,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      '${corrida.codigoExibicao.isNotEmpty ? corrida.codigoExibicao : 'Nova Rota'} • ${corrida.distanciaKm.toStringAsFixed(1)} km',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.getTextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: theme.textColor,
                                      ),
                                    ),
                                  ),
                                  if (pref) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: theme.buttonColor,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'Preferencial',
                                        style: theme.getTextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: theme.buttonTextColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              Text(
                                '${corrida.origemEndereco} → ${corrida.destinoEndereco}',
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
                        Text(
                          'R\$ ${corrida.valorEfetivo.toStringAsFixed(2).replaceAll('.', ',')}',
                          style: theme.getTextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList();
            }(),
        ],
      ),
    );
  }
}
