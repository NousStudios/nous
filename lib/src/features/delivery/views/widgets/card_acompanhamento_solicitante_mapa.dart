import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/delivery/services/calculo_tarifa_frete_helper.dart';
import 'package:nous/src/features/delivery/services/delivery_service.dart';

/// Card expansível de acompanhamento exibido no mapa para o solicitante
/// (cliente/passageiro/loja), mostrando dados da viagem, tempo estimado de
/// chegada do motorista em tempo real, detalhamento de valores e contrapropostas.
class CardAcompanhamentoSolicitanteMapa extends StatefulWidget {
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
  State<CardAcompanhamentoSolicitanteMapa> createState() =>
      _CardAcompanhamentoSolicitanteMapaState();
}

class _CardAcompanhamentoSolicitanteMapaState
    extends State<CardAcompanhamentoSolicitanteMapa> {
  bool _expandido = false;

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final corrida = widget.corrida;
    final emNegociacao = corrida.status == StatusCorridaFrete.negociando;
    final podeCancelar = corrida.status == StatusCorridaFrete.aguardando ||
        corrida.status == StatusCorridaFrete.negociando;

    return ValueListenableBuilder(
      valueListenable: DeliveryService.motoristasOnlineGpsNotifier,
      builder: (context, motoristasGps, _) {
        final infoChegada = _calcularChegadaMotorista(corrida, motoristasGps);

        return AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.bottomCenter,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.cardBackgroundColor.withValues(alpha: 0.97),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: emNegociacao ? theme.textColor : theme.borderColor,
                width: emNegociacao ? 1.5 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.48,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InkWell(
                      onTap: () => setState(() => _expandido = !_expandido),
                      borderRadius: BorderRadius.circular(8),
                      child: Row(
                        children: [
                          Icon(
                            corrida.modalidadeSolicitada?.icone ??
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
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                    color: theme.textColor,
                                  ),
                                ),
                                Text(
                                  infoChegada ??
                                      (corrida.motoristaNome.isNotEmpty
                                          ? '${corrida.motoristaNome}${corrida.veiculoResumo.isNotEmpty ? ' • ${corrida.veiculoResumo}' : ''}'
                                          : 'Destino: ${corrida.destinoEndereco}'),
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
                          if (podeCancelar && !emNegociacao && !_expandido)
                            IconButton(
                              tooltip: 'Cancelar solicitação',
                              onPressed: widget.onCancelarSolicitacao,
                              icon: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: theme.dangerColor,
                              ),
                            ),
                          IconButton(
                            tooltip: _expandido
                                ? 'Recolher detalhes'
                                : 'Expandir detalhes',
                            onPressed: () =>
                                setState(() => _expandido = !_expandido),
                            icon: Icon(
                              _expandido
                                  ? Icons.keyboard_arrow_down_rounded
                                  : Icons.keyboard_arrow_up_rounded,
                              size: 22,
                              color: theme.textColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_expandido) ...[
                      const SizedBox(height: 8),
                      _blocoDetalhesExpandido(theme, corrida, infoChegada),
                    ],
                    if (corrida.codigoConfirmacaoEntrega.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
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
                            Expanded(
                              child: Text(
                                'Código de segurança (passar ao entregador):',
                                style: theme.getTextStyle(
                                  fontSize: 11,
                                  color: theme.secondaryTextColor,
                                ),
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
                    if (_expandido && podeCancelar && !emNegociacao) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 38,
                        child: OutlinedButton(
                          onPressed: widget.onCancelarSolicitacao,
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: theme.dangerColor),
                          ),
                          child: Text(
                            'Cancelar Solicitação',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.getTextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: theme.dangerColor,
                            ),
                          ),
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
                              onPressed: () =>
                                  widget.onResponderNegociacao(false),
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
                              onPressed: () =>
                                  widget.onResponderNegociacao(true),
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
              ),
            ),
          ),
        );
      },
    );
  }

  String? _calcularChegadaMotorista(
    CorridaFrete corrida,
    Map<String, dynamic> motoristasGps,
  ) {
    final cpfMot = corrida.motoristaCpf.replaceAll(RegExp(r'\D'), '');
    double? distKm;
    TipoVeiculo? tipoV = corrida.modalidadeSolicitada;

    if (cpfMot.isNotEmpty &&
        motoristasGps.containsKey(cpfMot) &&
        corrida.origemLat != null &&
        corrida.origemLng != null) {
      final info = motoristasGps[cpfMot];
      final LatLng? coordMot = info.coord as LatLng?;
      tipoV = info.tipoVeiculo as TipoVeiculo?;
      if (coordMot != null) {
        distKm = CalculoTarifaFreteHelper.calcularDistanciaEstimadaUrbanaKm(
          coordMot,
          LatLng(corrida.origemLat!, corrida.origemLng!),
        );
      }
    } else if (corrida.distanciaDeslocamentoKm > 0) {
      distKm = corrida.distanciaDeslocamentoKm;
    }

    if (distKm == null || distKm <= 0) return null;
    if (corrida.status == StatusCorridaFrete.emRota) {
      return 'Em viagem até o destino (${corrida.distanciaKm.toStringAsFixed(1)} km)';
    }
    final minPorKm = tipoV == TipoVeiculo.moto ? 1.8 : 2.5;
    final minutos = math.max(1, (distKm * minPorKm).round());
    return 'Chegada até você em ~$minutos min (${distKm.toStringAsFixed(1)} km)';
  }

  Widget _blocoDetalhesExpandido(
    AppTheme theme,
    CorridaFrete corrida,
    String? infoChegada,
  ) {
    final transporte = corrida.ehTransportePassageiros
        ? [
            '${corrida.quantidadePassageiros} passageiro(s)',
            if (corrida.precisaCapaceteExtra) 'Capacete extra',
            if (corrida.precisaBag) 'Com Bag',
          ].join(' • ')
        : [
            if (corrida.descricaoItemTransportado.isNotEmpty)
              corrida.descricaoItemTransportado
            else
              'Item / Entrega',
            if (corrida.porteItem.isNotEmpty) 'Porte: ${corrida.porteItem}',
            if (corrida.itemFragil) 'Frágil',
            if (corrida.precisaBag) 'Com Bag',
          ].join(' • ');

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (corrida.motoristaNome.isNotEmpty)
            _linhaDetalhe(
              theme,
              Icons.person_pin_circle_outlined,
              'Profissional: ${corrida.motoristaNome}${corrida.veiculoResumo.isNotEmpty ? ' • ${corrida.veiculoResumo}' : ''}',
            ),
          if (infoChegada != null)
            _linhaDetalhe(theme, Icons.schedule_rounded, infoChegada),
          if (corrida.origemEndereco.isNotEmpty)
            _linhaDetalhe(
              theme,
              Icons.my_location_rounded,
              'Origem: ${corrida.origemEndereco}',
            ),
          if (corrida.destinoEndereco.isNotEmpty)
            _linhaDetalhe(
              theme,
              Icons.location_on_outlined,
              'Destino: ${corrida.destinoEndereco}',
            ),
          if (corrida.distanciaKm > 0)
            _linhaDetalhe(
              theme,
              Icons.route_rounded,
              'Viagem: ${corrida.distanciaKm.toStringAsFixed(1)} km'
              '${corrida.duracaoMinutos > 0 ? ' (~${corrida.duracaoMinutos} min)' : ''}',
            ),
          _linhaDetalhe(
            theme,
            corrida.ehTransportePassageiros
                ? Icons.groups_rounded
                : Icons.inventory_2_outlined,
            'Transporte: $transporte',
          ),
          if (corrida.observacoes.isNotEmpty)
            _linhaDetalhe(
              theme,
              Icons.notes_rounded,
              'Obs.: ${corrida.observacoes}',
            ),
          if (corrida.valorEfetivo > 0)
            _linhaDetalhe(
              theme,
              Icons.payments_outlined,
              corrida.taxaPlataformaValor > 0
                  ? 'Total: R\$ ${corrida.valorEfetivo.toStringAsFixed(2).replaceAll('.', ',')} (Profissional: R\$ ${corrida.valorMotoristaLiquido.toStringAsFixed(2).replaceAll('.', ',')} + Taxa Nous ${corrida.taxaPlataformaPercentual.toStringAsFixed(0)}%: R\$ ${corrida.taxaPlataformaValor.toStringAsFixed(2).replaceAll('.', ',')})'
                  : 'Total: R\$ ${corrida.valorEfetivo.toStringAsFixed(2).replaceAll('.', ',')}',
            ),
        ],
      ),
    );
  }

  Widget _linhaDetalhe(AppTheme theme, IconData icone, String texto) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, size: 14, color: theme.secondaryTextColor),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              texto,
              style: theme.getTextStyle(
                fontSize: 11.5,
                color: theme.textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
