import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/busca/controllers/busca_mapa_controller.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/services/delivery_service.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';

/// Helper para traçar rotas de corridas ativas, avançar etapas (retirada -> entrega)
/// e validar o código de confirmação de 4 dígitos no mapa.
class BuscaMapaCorridasHelper {
  const BuscaMapaCorridasHelper._();

  static void tracarRotaCorridaAtiva(
    BuscaMapaController controller,
    CorridaFrete corrida,
  ) {
    final indoRetirar = corrida.status == StatusCorridaFrete.coletando ||
        corrida.status == StatusCorridaFrete.aceita;
    final lat = indoRetirar ? corrida.origemLat : corrida.destinoLat;
    final lng = indoRetirar ? corrida.origemLng : corrida.destinoLng;
    final endereco = indoRetirar
        ? '${corrida.origemEndereco}${corrida.origemNumero.isNotEmpty ? ', ${corrida.origemNumero}' : ''}'
        : '${corrida.destinoEndereco}${corrida.destinoNumero.isNotEmpty ? ', ${corrida.destinoNumero}' : ''}';
    if (lat != null && lng != null) {
      controller.tracarRotaPara(
        destino: LatLng(lat, lng),
        destinoLabel: endereco.isNotEmpty ? endereco : 'Destino da Rota',
      );
    }
  }

  static Future<void> avancarEtapaCorrida(
    BuildContext context, {
    required BuscaMapaController controller,
    required CorridaFrete corrida,
    required AppTheme theme,
    required bool Function() estaMontado,
  }) async {
    final indoRetirar = corrida.status == StatusCorridaFrete.coletando ||
        corrida.status == StatusCorridaFrete.aceita;
    if (indoRetirar) {
      final atualizada = await DeliveryService.marcarRetirada(corrida);
      if (!estaMontado() || !context.mounted) return;
      tracarRotaCorridaAtiva(controller, atualizada);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: theme.cardBackgroundColor,
          content: Text(
            'Retirada confirmada! Rota para entrega traçada.',
            style: theme.getTextStyle(color: theme.textColor),
          ),
        ),
      );
      return;
    }

    if (corrida.codigoConfirmacaoEntrega.isNotEmpty) {
      final confirmado = await confirmarCodigoEntrega(context, corrida, theme);
      if (!confirmado || !estaMontado() || !context.mounted) return;
    }

    await DeliveryService.concluirEntrega(
      corrida,
      pdv: context.read<PdvProvider>(),
    );
    if (!estaMontado() || !context.mounted) return;
    controller.fecharModoRota();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: theme.cardBackgroundColor,
        content: Text(
          'Entrega concluída com sucesso!',
          style: theme.getTextStyle(color: theme.textColor),
        ),
      ),
    );
  }

  static Future<bool> confirmarCodigoEntrega(
    BuildContext context,
    CorridaFrete corrida,
    AppTheme theme,
  ) async {
    final codigoCtrl = TextEditingController();
    String? erro;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Dialog(
          backgroundColor: theme.cardBackgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: theme.borderColor),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 360, maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Código de Entrega',
                    textAlign: TextAlign.center,
                    style: theme.getTextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Peça ao recebedor o código de 4 dígitos para confirmar a entrega.',
                    textAlign: TextAlign.center,
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: codigoCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    textAlign: TextAlign.center,
                    style: theme.getTextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: '0000',
                      errorText: erro,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: theme.borderColor),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: theme.borderColor),
                          ),
                          child: Text(
                            'Cancelar',
                            style: theme.getTextStyle(
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            if (codigoCtrl.text.trim() !=
                                corrida.codigoConfirmacaoEntrega) {
                              setModalState(
                                () => erro = 'Código incorreto. Tente novamente.',
                              );
                              return;
                            }
                            Navigator.of(ctx).pop(true);
                          },
                          style: OutlinedButton.styleFrom(
                            backgroundColor: theme.buttonColor,
                            foregroundColor: theme.buttonTextColor,
                            side: BorderSide(color: theme.borderColor),
                          ),
                          child: Text(
                            'Confirmar',
                            style: theme.getTextStyle(
                              fontWeight: FontWeight.bold,
                              color: theme.buttonTextColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    codigoCtrl.dispose();
    return ok ?? false;
  }
}
