import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/banco/services/dinheiro_centavos_helper.dart';
import 'package:nous/src/features/busca/views/busca_mapa_view.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/chat/views/mensageria_view.dart';
import 'package:nous/src/features/compras/views/widgets/linha_tempo_pedido_widget.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';

/// Tela visual de acompanhamento do pedido com linha do tempo de progresso
/// e acesso rápido ao mapa para visualizar a loja e futura rota de entrega.
class AcompanhamentoPedidoView extends StatelessWidget {
  final PedidoLoja pedido;
  final String nomeLoja;
  final Loja? loja;
  final bool ehRetirada;

  const AcompanhamentoPedidoView({
    super.key,
    required this.pedido,
    required this.nomeLoja,
    this.loja,
    this.ehRetirada = false,
  });

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final cpf = auth.contaAtual?.cpf ?? auth.cpf;

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Acompanhar pedido',
            showBackButton: true,
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                children: [
                  // Resumo da loja e valor
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.cardBackgroundColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: theme.borderColor.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: theme.backgroundColor.withValues(alpha: 0.65),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.storefront_outlined,
                            size: 22,
                            color: theme.textColor,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                nomeLoja,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.getTextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                              Text(
                                'Pedido #${pedido.id.length > 8 ? pedido.id.substring(pedido.id.length - 8) : pedido.id}',
                                style: theme.getTextStyle(
                                  fontSize: 12,
                                  color: theme.secondaryTextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          DinheiroCentavosHelper.formatarBrl(
                            DinheiroCentavosHelper.deDouble(pedido.valor),
                          ),
                          style: theme.getTextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Linha do tempo visual de progresso
                  Container(
                    padding: const EdgeInsets.all(18),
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
                          'Progresso da entrega',
                          style: theme.getTextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        const SizedBox(height: 16),
                        LinhaTempoPedidoWidget(
                          theme: theme,
                          status: pedido.status,
                          ehRetirada: ehRetirada,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Ações de rastreamento no mapa e chat
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.buttonColor,
                            foregroundColor: theme.buttonTextColor,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => BuscaMapaView(
                                  lojaDestinoInicial: loja,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.map_outlined, size: 18),
                          label: Text(
                            'Ver no mapa',
                            style: theme.getTextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: theme.buttonTextColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: theme.borderColor),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () {
                            final lojaId = loja?.id ?? '';
                            if (lojaId.isEmpty) return;
                            final convId = ChatService.conversaIdLojaUsuario(
                              lojaId,
                              cpf,
                            );
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => MensageriaView(
                                  modoLoja: false,
                                  conversaInicialId: convId,
                                  mostrarBotaoVoltar: true,
                                ),
                              ),
                            );
                          },
                          icon: Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 17,
                            color: theme.textColor,
                          ),
                          label: Text(
                            'Falar com loja',
                            style: theme.getTextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: theme.textColor,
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
        );
      },
    );
  }
}
