import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/busca/services/mapa_tile_cache_service.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/services/calculo_tarifa_frete_helper.dart';

enum AcaoOfertaRota { aceitar, negar, negociar }

class ResultadoOfertaRota {
  final AcaoOfertaRota acao;
  final double? valorNegociado;

  const ResultadoOfertaRota({
    required this.acao,
    this.valorNegociado,
  });
}

/// Janela de oferta de nova rota para o motorista/entregador (Print 3).
class DialogNovaRotaMotorista extends StatefulWidget {
  final AppTheme theme;
  final CorridaFrete corrida;

  const DialogNovaRotaMotorista({
    super.key,
    required this.theme,
    required this.corrida,
  });

  static Future<ResultadoOfertaRota?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required CorridaFrete corrida,
  }) {
    return showDialog<ResultadoOfertaRota>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DialogNovaRotaMotorista(
        theme: theme,
        corrida: corrida,
      ),
    );
  }

  @override
  State<DialogNovaRotaMotorista> createState() =>
      _DialogNovaRotaMotoristaState();
}

class _DialogNovaRotaMotoristaState extends State<DialogNovaRotaMotorista> {
  bool _negociando = false;
  late final TextEditingController _valorNegociadoCtrl;

  @override
  void initState() {
    super.initState();
    _valorNegociadoCtrl = TextEditingController(
      text: widget.corrida.valorEfetivo
          .toStringAsFixed(2)
          .replaceAll('.', ','),
    );
  }

  @override
  void dispose() {
    _valorNegociadoCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final c = widget.corrida;
    final origem = (c.origemLat != null && c.origemLng != null)
        ? LatLng(c.origemLat!, c.origemLng!)
        : null;
    final destino = (c.destinoLat != null && c.destinoLng != null)
        ? LatLng(c.destinoLat!, c.destinoLng!)
        : null;
    final centro = origem ?? destino ?? const LatLng(-15.793889, -47.882778);

    return Dialog(
      backgroundColor: theme.cardBackgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.borderColor),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 430,
          maxHeight: MediaQuery.sizeOf(context).height * 0.90,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Nova Rota',
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 12),
              _miniMapa(theme, centro, origem, destino),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.backgroundColor.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: theme.borderColor.withValues(alpha: 0.7),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      'Dados da Rota',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _infoQuadrado(
                            theme,
                            titulo: c.pagoOnline ? 'Pedido' : 'Pagamento',
                            valor: c.pagoOnline
                                ? 'Pago Online'
                                : (c.formaPagamento.isNotEmpty
                                    ? c.formaPagamento
                                    : 'Na entrega'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _infoQuadrado(
                            theme,
                            titulo: c.lojaSolicitanteNome.isNotEmpty
                                ? c.lojaSolicitanteNome
                                : 'Solicitação',
                            valor: c.codigoExibicao.isNotEmpty
                                ? c.codigoExibicao
                                : '#ROTA',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _infoQuadrado(
                            theme,
                            titulo: 'Total Cliente',
                            valor:
                                'R\$ ${c.valorEfetivo.toStringAsFixed(2).replaceAll('.', ',')}',
                            destaque: true,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _infoQuadrado(
                            theme,
                            titulo: c.distanciaDeslocamentoKm > 0
                                ? 'Desloc. + Viagem'
                                : 'Distância da Rota',
                            valor: c.distanciaDeslocamentoKm > 0
                                ? '${c.distanciaDeslocamentoKm.toStringAsFixed(1)} + ${c.distanciaKm.toStringAsFixed(1)} KM'
                                : '${c.distanciaKm.toStringAsFixed(1)} KM',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Builder(
                      builder: (_) {
                        final dec = (c.valorMotoristaLiquido > 0 &&
                                c.taxaPlataformaValor > 0)
                            ? ResumoTarifaFrete(
                                distanciaDeslocamentoKm:
                                    c.distanciaDeslocamentoKm,
                                distanciaViagemKm: c.distanciaKm,
                                valorMotoristaLiquido: c.valorMotoristaLiquido,
                                taxaPlataformaPercentual:
                                    c.taxaPlataformaPercentual,
                                taxaPlataformaValor: c.taxaPlataformaValor,
                                valorTotalCliente: c.valorEfetivo,
                              )
                            : CalculoTarifaFreteHelper.decomporValorTotal(
                                valorTotalCliente: c.valorEfetivo,
                                distanciaViagemKm: c.distanciaKm,
                                distanciaDeslocamentoKm:
                                    c.distanciaDeslocamentoKm,
                              );
                        return Row(
                          children: [
                            Expanded(
                              child: _infoQuadrado(
                                theme,
                                titulo: 'Você Recebe',
                                valor:
                                    'R\$ ${dec.valorMotoristaLiquido.toStringAsFixed(2).replaceAll('.', ',')}',
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _infoQuadrado(
                                theme,
                                titulo:
                                    'Taxa Nous (${dec.taxaPlataformaPercentual.toStringAsFixed(0)}%)',
                                valor:
                                    'R\$ ${dec.taxaPlataformaValor.toStringAsFixed(2).replaceAll('.', ',')}',
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    _blocoPonto(
                      theme,
                      titulo: 'Retirar em:',
                      texto: [
                        if (c.origemEndereco.isNotEmpty)
                          '${c.origemEndereco}${c.origemNumero.isNotEmpty ? ', ${c.origemNumero}' : ''}',
                        if (c.lojaSolicitanteNome.isNotEmpty)
                          c.lojaSolicitanteNome,
                        if (c.origemReferencia.isNotEmpty) c.origemReferencia,
                      ].join(' - '),
                    ),
                    const SizedBox(height: 8),
                    _blocoPonto(
                      theme,
                      titulo: c.ehTransportePassageiros
                          ? 'Transporte de Passageiros:'
                          : 'Transporte de Itens / Frete:',
                      texto: c.ehTransportePassageiros
                          ? [
                              '${c.quantidadePassageiros} passageiro(s)',
                              if (c.precisaCapaceteExtra) 'Capacete extra',
                              if (c.precisaBag) 'Com Bag',
                              if (c.observacoes.isNotEmpty) c.observacoes,
                            ].join(' • ')
                          : [
                              if (c.descricaoItemTransportado.isNotEmpty)
                                c.descricaoItemTransportado
                              else
                                'Item avulso',
                              if (c.porteItem.isNotEmpty)
                                'Porte: ${c.porteItem}',
                              if (c.itemFragil) 'Frágil',
                              if (c.precisaBag) 'Com Bag',
                              if (c.observacoes.isNotEmpty) c.observacoes,
                            ].join(' • '),
                    ),
                    const SizedBox(height: 8),
                    _blocoPonto(
                      theme,
                      titulo: 'Entregar em:',
                      texto: [
                        if (c.destinoEndereco.isNotEmpty)
                          '${c.destinoEndereco}${c.destinoNumero.isNotEmpty ? ', ${c.destinoNumero}' : ''}',
                        if (c.solicitanteNome.isNotEmpty) c.solicitanteNome,
                        if (c.destinoReferencia.isNotEmpty) c.destinoReferencia,
                      ].join(' - '),
                    ),
                  ],
                ),
              ),
              if (_negociando) ...[
                const SizedBox(height: 12),
                ThemedTextField(
                  theme: theme,
                  controller: _valorNegociadoCtrl,
                  label: 'Sua proposta de valor (R\$)',
                  tipoDeTeclado:
                      const TextInputType.numberWithOptions(decimal: true),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setState(() => _negociando = false),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: theme.borderColor),
                        ),
                        child: Text(
                          'Voltar',
                          style: theme.getTextStyle(
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          final val = double.tryParse(
                            _valorNegociadoCtrl.text
                                .trim()
                                .replaceAll(',', '.'),
                          );
                          if (val == null || val <= 0) return;
                          Navigator.of(context).pop(
                            ResultadoOfertaRota(
                              acao: AcaoOfertaRota.negociar,
                              valorNegociado: val,
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: theme.buttonColor,
                          foregroundColor: theme.buttonTextColor,
                          side: BorderSide(color: theme.borderColor),
                        ),
                        child: Text(
                          'Enviar Proposta',
                          style: theme.getTextStyle(
                            color: theme.buttonTextColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                const SizedBox(height: 14),
                OutlinedButton(
                  onPressed: () => setState(() => _negociando = true),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: theme.borderColor),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  child: Text(
                    'Negociar Valor da Rota',
                    style: theme.getTextStyle(
                      fontSize: 13,
                      color: theme.textColor,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(
                          const ResultadoOfertaRota(
                            acao: AcaoOfertaRota.negar,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: theme.dangerColor),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: Text(
                          'Negar Rota',
                          style: theme.getTextStyle(
                            color: theme.dangerColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(
                          const ResultadoOfertaRota(
                            acao: AcaoOfertaRota.aceitar,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: theme.buttonColor,
                          foregroundColor: theme.buttonTextColor,
                          side: BorderSide(color: theme.borderColor),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: Text(
                          'Aceitar Rota',
                          style: theme.getTextStyle(
                            color: theme.buttonTextColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniMapa(
    AppTheme theme,
    LatLng centro,
    LatLng? origem,
    LatLng? destino,
  ) {
    final pontos = <LatLng>[
      ?origem,
      ?destino,
    ];
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 135,
        decoration: BoxDecoration(
          border: Border.all(color: theme.borderColor),
          borderRadius: BorderRadius.circular(12),
        ),
        child: IgnorePointer(
          child: FlutterMap(
            options: MapOptions(
              initialCenter: centro,
              initialZoom: 13.5,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.nous.app',
                tileProvider: NousCachedTileProvider(),
              ),
              if (pontos.length == 2)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: pontos,
                      strokeWidth: 4,
                      color: theme.textColor,
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  if (origem != null)
                    Marker(
                      point: origem,
                      width: 24,
                      height: 24,
                      child: Icon(
                        Icons.storefront_rounded,
                        size: 20,
                        color: theme.textColor,
                      ),
                    ),
                  if (destino != null)
                    Marker(
                      point: destino,
                      width: 24,
                      height: 24,
                      child: Icon(
                        Icons.location_on_rounded,
                        size: 22,
                        color: theme.dangerColor,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoQuadrado(
    AppTheme theme, {
    required String titulo,
    required String valor,
    bool destaque = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.7)),
      ),
      child: Column(
        children: [
          Text(
            titulo,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.getTextStyle(
              fontSize: 11,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            valor,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.getTextStyle(
              fontSize: destaque ? 14 : 12,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _blocoPonto(
    AppTheme theme, {
    required String titulo,
    required String texto,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: theme.getTextStyle(
              fontSize: 11,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            texto.isNotEmpty ? texto : 'Endereço não informado',
            style: theme.getTextStyle(
              fontSize: 12,
              color: theme.textColor,
            ),
          ),
        ],
      ),
    );
  }
}
