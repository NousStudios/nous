import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/features/busca/views/busca_mapa_view.dart';
import 'package:nous/src/features/compras/services/checkout_unificado_service.dart';
import 'package:nous/src/features/compras/views/widgets/linha_tempo_pedido_widget.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';

/// Etapa 5: Confirmação visual da compra com linha do tempo e atalho ao mapa.
class CheckoutEtapaSucessoWidget extends StatelessWidget {
  final AppTheme theme;
  final List<GrupoLojaCheckoutInput> grupos;
  final PdvProvider pdv;
  final bool ehRetirada;

  const CheckoutEtapaSucessoWidget({
    super.key,
    required this.theme,
    required this.grupos,
    required this.pdv,
    required this.ehRetirada,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 110),
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: theme.buttonColor,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.check_rounded,
              size: 34,
              color: theme.buttonTextColor,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Compra confirmada!',
          textAlign: TextAlign.center,
          style: theme.getTextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Acompanhe cada etapa do seu pedido abaixo.',
          textAlign: TextAlign.center,
          style: theme.getTextStyle(
            fontSize: 13,
            color: theme.secondaryTextColor,
          ),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.cardBackgroundColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: theme.borderColor.withValues(alpha: 0.7),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Andamento do pedido',
                style: theme.getTextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 14),
              LinhaTempoPedidoWidget(
                theme: theme,
                status: StatusPedido.novo,
                ehRetirada: ehRetirada,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...grupos.map((g) {
          final lojaObj = pdv.lojas.where((l) => l.id == g.lojaId).firstOrNull;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CardHoverNous(
              theme: theme,
              padding: const EdgeInsets.all(14),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BuscaMapaView(lojaDestinoInicial: lojaObj),
                  ),
                );
              },
              child: Row(
                children: [
                  Icon(Icons.map_outlined, size: 22, color: theme.textColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ver ${g.nomeLoja} no mapa',
                          style: theme.getTextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        Text(
                          ehRetirada
                              ? 'Consulte a localização para retirada'
                              : 'Veja a loja e acompanhe a região da entrega',
                          style: theme.getTextStyle(
                            fontSize: 11.5,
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
    );
  }
}
