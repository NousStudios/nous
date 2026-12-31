import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/views/dialogs/dialog_solicitar_motorista_mapa.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/impressao_service.dart';
import 'package:nous/src/features/pdv/views/widgets/comanda_pedido.dart';

String _numero(int n) => '#${n.toString().padLeft(4, '0')}';

class PedidoAceitoDialog {
  static Future<void> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required PedidoLoja pedido,
    String? lojaId,
    required VoidCallback aoConcluir,
    VoidCallback? aoCancelar,
  }) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: theme.cardBackgroundColor,
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: theme.borderColor),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 500,
              maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.90,
            ),
            child: _PedidoAceitoConteudo(
              theme: theme,
              pedido: pedido,
              lojaId: lojaId,
              aoConcluir: () {
                Navigator.of(dialogContext).pop();
                aoConcluir();
              },
              aoCancelar: aoCancelar == null
                  ? null
                  : () {
                      Navigator.of(dialogContext).pop();
                      aoCancelar();
                    },
            ),
          ),
        );
      },
    );
  }
}

class _PedidoAceitoConteudo extends StatelessWidget {
  final AppTheme theme;
  final PedidoLoja pedido;
  final String? lojaId;
  final VoidCallback aoConcluir;
  final VoidCallback? aoCancelar;

  const _PedidoAceitoConteudo({
    required this.theme,
    required this.pedido,
    this.lojaId,
    required this.aoConcluir,
    this.aoCancelar,
  });

  Widget _blocoComanda(BuildContext context) {
    final loja = lojaId != null
        ? context.read<PdvProvider>().buscarPorId(lojaId!)
        : null;
    final config =
        loja?.configuracoesImpressora ?? const ConfiguracoesImpressora();
    Cliente? cliente;
    if (pedido.clienteId != null && loja != null) {
      for (final c in loja.clientesLoja) {
        if (c.id == pedido.clienteId) {
          cliente = c;
          break;
        }
      }
    }
    final dividaCliente = (cliente != null && loja != null)
        ? PedidoLoja.calcularDividaCliente(
            loja.pedidosLoja,
            clienteId: cliente.id,
            clienteNome: cliente.nome,
            pedidoAtual: pedido,
          )
        : null;

    return ComandaPedido(
      theme: theme,
      pedido: pedido,
      largura: 360,
      cliente: cliente,
      camposClienteComanda: config.resolverCamposClienteComanda(
        camposPedido: pedido.camposClienteComanda,
        camposCliente: cliente?.camposClienteComanda,
      ),
      configuracoesImpressora: config,
      dividaCliente: dividaCliente,
    );
  }


  Future<void> _imprimir(BuildContext context) async {
    final pdv = context.read<PdvProvider>();
    final loja = lojaId != null ? pdv.buscarPorId(lojaId!) : null;
    final config =
        loja?.configuracoesImpressora ?? const ConfiguracoesImpressora();
    Cliente? cliente;
    if (pedido.clienteId != null && loja != null) {
      try {
        cliente = loja.clientesLoja.firstWhere((c) => c.id == pedido.clienteId);
      } catch (_) {}
    }
    final dividaCliente = (loja != null && cliente != null)
        ? PedidoLoja.calcularDividaCliente(
            loja.pedidosLoja,
            clienteId: cliente.id,
            clienteNome: cliente.nome,
            pedidoAtual: pedido,
          )
        : null;
    try {
      await ImpressaoService.imprimirComanda(
        config: config,
        pedido: pedido,
        cliente: cliente,
        camposClienteComanda: config.resolverCamposClienteComanda(
          camposPedido: pedido.camposClienteComanda,
          camposCliente: cliente?.camposClienteComanda,
        ),
        dividaCliente: dividaCliente,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: theme.cardBackgroundColor,
            content: Text(
              'Comanda enviada para a impressora.',
              style: theme.getTextStyle(color: theme.textColor),
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: theme.cardBackgroundColor,
            content: Text(
              'Falha ao imprimir: $e',
              style: theme.getTextStyle(color: theme.textColor),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Row(
            children: [
              IconButton(
                icon: Icon(Icons.arrow_back, color: theme.textColor),
                onPressed: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: Text(
                  'Pedido Aceito',
                  textAlign: TextAlign.center,
                  style: theme.getTextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(
              children: [
                _blocoComanda(context),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final pdv = context.read<PdvProvider>();
                          final loja = lojaId != null
                              ? pdv.buscarPorId(lojaId!)
                              : null;
                          final origem = loja != null
                              ? '${loja.endereco}${loja.numero.isNotEmpty ? ', ${loja.numero}' : ''}'
                              : 'Endereço da Loja';
                          final destino = pedido.enderecoEntrega.isNotEmpty
                              ? pedido.enderecoEntrega
                              : 'Endereço de ${pedido.clienteNome}';
                          final criada =
                              await DialogSolicitarMotoristaMapa.mostrar(
                            context,
                            theme: theme,
                            titulo:
                                'Solicitar Entregador (${_numero(pedido.numero)})',
                            tipoCorrida: TipoCorridaFrete.entregaLoja,
                            origemLabel: origem,
                            destinoLabel: destino,
                            origemCoord: (loja?.latitude != null &&
                                    loja?.longitude != null)
                                ? LatLng(loja!.latitude!, loja.longitude!)
                                : null,
                            lojaSolicitanteId: loja?.id ?? '',
                            lojaSolicitanteNome: loja?.nome ?? '',
                            pedidoId: pedido.id,
                          );
                          if (criada != null && context.mounted) {
                            if (loja != null) {
                              await pdv.vincularCorridaAoPedido(
                                loja.id,
                                pedido.id,
                                corridaFreteId: criada.id,
                                entregadorNome: criada.motoristaNome,
                              );
                            }
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: theme.cardBackgroundColor,
                                content: Text(
                                  'Entregador solicitado (${criada.codigoExibicao})! Código: ${criada.codigoConfirmacaoEntrega}',
                                  style: theme.getTextStyle(
                                    color: theme.textColor,
                                  ),
                                ),
                              ),
                            );
                          }
                        },
                        icon: Icon(
                          Icons.two_wheeler_rounded,
                          size: 16,
                          color: theme.textColor,
                        ),
                        label: Text(
                          'Solicitar Entregador',
                          style: theme.getTextStyle(
                            fontSize: 12,
                            color: theme.textColor,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: theme.borderColor),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Imprimir Comanda',
                        icon: Icon(
                          Icons.print_outlined,
                          size: 20,
                          color: theme.textColor,
                        ),
                        onPressed: () => _imprimir(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                if (aoCancelar != null)
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.redAccent),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: aoCancelar,
                          child: Text(
                            'Cancelar Pedido',
                            style: theme.getTextStyle(
                              fontSize: 14,
                              color: Colors.redAccent,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: theme.buttonColor,
                            foregroundColor: theme.buttonTextColor,
                            side: BorderSide(color: theme.borderColor),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: aoConcluir,
                          child: Text(
                            'Concluir',
                            style: theme.getTextStyle(
                              fontSize: 14,
                              color: theme.buttonTextColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: theme.buttonColor,
                        foregroundColor: theme.buttonTextColor,
                        side: BorderSide(color: theme.borderColor),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: aoConcluir,
                      child: Text(
                        'Concluir',
                        style: theme.getTextStyle(
                          fontSize: 14,
                          color: theme.buttonTextColor,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
