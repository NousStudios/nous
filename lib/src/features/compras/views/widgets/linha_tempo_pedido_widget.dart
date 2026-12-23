import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';

/// Etapas visuais de acompanhamento de um pedido no ecossistema Nous.
/// Preparado para refletir eventos futuros de logística e rastreamento em tempo real.
class EtapaLinhaTempoPedido {
  final String titulo;
  final String subtitulo;
  final IconData icone;
  final bool concluida;
  final bool atual;

  const EtapaLinhaTempoPedido({
    required this.titulo,
    required this.subtitulo,
    required this.icone,
    required this.concluida,
    required this.atual,
  });
}

class LinhaTempoPedidoWidget extends StatelessWidget {
  final AppTheme theme;
  final StatusPedido status;
  final bool ehRetirada;
  final String? nomeEntregador;

  const LinhaTempoPedidoWidget({
    super.key,
    required this.theme,
    required this.status,
    this.ehRetirada = false,
    this.nomeEntregador,
  });

  List<EtapaLinhaTempoPedido> _montarEtapas() {
    if (status == StatusPedido.cancelado) {
      return const [
        EtapaLinhaTempoPedido(
          titulo: 'Pedido registrado',
          subtitulo: 'O pedido foi criado na loja',
          icone: Icons.receipt_long_outlined,
          concluida: true,
          atual: false,
        ),
        EtapaLinhaTempoPedido(
          titulo: 'Cancelado ou devolvido',
          subtitulo: 'Consulte a conversa com a loja para detalhes',
          icone: Icons.cancel_outlined,
          concluida: false,
          atual: true,
        ),
      ];
    }

    final passoAtual = switch (status) {
      StatusPedido.novo => 0,
      StatusPedido.aceito => 1,
      StatusPedido.concluido => 3,
      StatusPedido.cancelado => 0,
    };

    return [
      EtapaLinhaTempoPedido(
        titulo: 'Pedido recebido',
        subtitulo: 'A loja recebeu seu pedido com segurança',
        icone: Icons.check_circle_outline_rounded,
        concluida: passoAtual > 0,
        atual: passoAtual == 0,
      ),
      EtapaLinhaTempoPedido(
        titulo: 'Em preparo',
        subtitulo: 'A loja está separando e preparando seus itens',
        icone: Icons.inventory_2_outlined,
        concluida: passoAtual > 1,
        atual: passoAtual == 1,
      ),
      EtapaLinhaTempoPedido(
        titulo: ehRetirada ? 'Pronto para retirada' : 'Em transporte',
        subtitulo: ehRetirada
            ? 'Disponível para retirada no endereço da loja'
            : (nomeEntregador != null && nomeEntregador!.isNotEmpty
                ? 'Entregador: $nomeEntregador'
                : 'Aguardando atribuição de entregador na rede'),
        icone: ehRetirada
            ? Icons.storefront_outlined
            : Icons.local_shipping_outlined,
        concluida: passoAtual > 2,
        atual: passoAtual == 2,
      ),
      EtapaLinhaTempoPedido(
        titulo: ehRetirada ? 'Retirado' : 'Entregue',
        subtitulo: ehRetirada
            ? 'Compra finalizada na loja'
            : 'Pedido entregue ao destino',
        icone: Icons.home_outlined,
        concluida: passoAtual >= 3,
        atual: passoAtual == 3,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final etapas = _montarEtapas();

    return Column(
      children: List.generate(etapas.length, (i) {
        final etapa = etapas[i];
        final ehUltima = i == etapas.length - 1;
        final destaque = etapa.concluida || etapa.atual;
        final ehCancelado =
            status == StatusPedido.cancelado && etapa.atual;
        final corAtiva = ehCancelado ? theme.dangerColor : theme.textColor;

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 34,
                child: Column(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: destaque
                            ? corAtiva
                            : theme.backgroundColor.withValues(alpha: 0.6),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: destaque
                              ? corAtiva
                              : theme.borderColor.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Icon(
                        etapa.icone,
                        size: 15,
                        color: destaque
                            ? theme.buttonTextColor
                            : theme.secondaryTextColor,
                      ),
                    ),
                    if (!ehUltima)
                      Expanded(
                        child: Container(
                          width: 2,
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          color: etapa.concluida
                              ? theme.textColor
                              : theme.borderColor.withValues(alpha: 0.5),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: ehUltima ? 0 : 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 2),
                      Text(
                        etapa.titulo,
                        style: theme.getTextStyle(
                          fontSize: 13.5,
                          fontWeight:
                              destaque ? FontWeight.bold : FontWeight.w600,
                          color: ehCancelado
                              ? theme.dangerColor
                              : (destaque
                                  ? theme.textColor
                                  : theme.secondaryTextColor),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        etapa.subtitulo,
                        style: theme.getTextStyle(
                          fontSize: 11.5,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}
