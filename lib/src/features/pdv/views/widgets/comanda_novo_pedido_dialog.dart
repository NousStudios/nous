import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/impressao_service.dart';
import 'package:nous/src/features/pdv/views/dialogs/editar_itens_observacao_pedido_dialog.dart';
import 'package:nous/src/features/pdv/views/widgets/comanda_pedido.dart';

enum AcaoComandaNovoPedido {
  aceitar,
  recusar,
  fechar,
}

String _numeroPedido(int n) => '#${n.toString().padLeft(4, '0')}';

class ComandaNovoPedidoDialog extends StatefulWidget {
  final String lojaId;
  final PedidoLoja pedido;
  final Cliente? cliente;
  final int totalRestantes;

  const ComandaNovoPedidoDialog({
    super.key,
    required this.lojaId,
    required this.pedido,
    this.cliente,
    this.totalRestantes = 1,
  });

  static Future<AcaoComandaNovoPedido?> mostrar(
    BuildContext context, {
    required String lojaId,
    required PedidoLoja pedido,
    Cliente? cliente,
    int totalRestantes = 1,
  }) {
    return showDialog<AcaoComandaNovoPedido>(
      context: context,
      barrierDismissible: true,
      builder: (_) => ComandaNovoPedidoDialog(
        lojaId: lojaId,
        pedido: pedido,
        cliente: cliente,
        totalRestantes: totalRestantes,
      ),
    );
  }

  @override
  State<ComandaNovoPedidoDialog> createState() =>
      _ComandaNovoPedidoDialogState();
}

class _ComandaNovoPedidoDialogState extends State<ComandaNovoPedidoDialog> {
  late PedidoLoja _pedidoAtual;

  @override
  void initState() {
    super.initState();
    _pedidoAtual = widget.pedido;
  }

  Future<void> _editarPedido(AppTheme theme) async {
    final pdv = context.read<PdvProvider>();
    final loja = pdv.buscarPorId(widget.lojaId);
    if (loja == null) return;
    final editado = await EditarItensObservacaoPedidoDialog.mostrar(
      context,
      theme: theme,
      loja: loja,
      pedido: _pedidoAtual,
    );
    if (editado == null || !mounted) return;
    await pdv.editarItensEObservacaoPedido(widget.lojaId, editado);
    if (!mounted) return;
    setState(() => _pedidoAtual = editado);
  }

  Widget _badgeFila(AppTheme theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: theme.textColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.borderColor.withValues(alpha: 0.5),
        ),
      ),
      child: Text(
        'Fila: ${widget.totalRestantes}',
        style: theme.getTextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: theme.textColor,
        ),
      ),
    );
  }

  Widget _botaoRecusar(AppTheme theme) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: theme.dangerColor,
        side: BorderSide(
          color: theme.dangerColor.withValues(alpha: 0.8),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      icon: const Icon(Icons.close, size: 18),
      label: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          'Recusar',
          maxLines: 1,
          style: theme.getTextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: theme.dangerColor,
          ),
        ),
      ),
      onPressed: () =>
          Navigator.of(context).pop(AcaoComandaNovoPedido.recusar),
    );
  }

  Widget _botaoImprimir({
    required AppTheme theme,
    required ConfiguracoesImpressora? configImpressora,
    required PedidoLoja pedido,
    required List<String> camposClienteComanda,
    required double? dividaCliente,
  }) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: theme.textColor,
        side: BorderSide(color: theme.borderColor),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      icon: const Icon(Icons.print, size: 18),
      label: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          'Imprimir',
          maxLines: 1,
          style: theme.getTextStyle(
            fontSize: 12,
            color: theme.textColor,
          ),
        ),
      ),
      onPressed: () async {
        if (configImpressora == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: theme.cardBackgroundColor,
              content: Text(
                'Impressora não configurada em Ajustes da Loja.',
                style: theme.getTextStyle(color: theme.textColor),
              ),
            ),
          );
          return;
        }
        await ImpressaoService.imprimirComanda(
          config: configImpressora,
          pedido: pedido,
          cliente: widget.cliente,
          camposClienteComanda: camposClienteComanda,
          dividaCliente: dividaCliente,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: theme.cardBackgroundColor,
              content: Text(
                'Comanda #${pedido.numero} enviada para impressão.',
                style: theme.getTextStyle(color: theme.textColor),
              ),
            ),
          );
        }
      },
    );
  }

  Widget _botaoAceitar(AppTheme theme) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: theme.buttonColor,
        foregroundColor: theme.textColor,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        elevation: 0,
      ),
      icon: const Icon(Icons.check, size: 18),
      label: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          'Aceitar',
          maxLines: 1,
          style: theme.getTextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
      ),
      onPressed: () =>
          Navigator.of(context).pop(AcaoComandaNovoPedido.aceitar),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final pdv = context.watch<PdvProvider>();
        final loja = pdv.buscarPorId(widget.lojaId);
        final configImpressora = loja?.configuracoesImpressora;
        final pedido = _pedidoAtual;
        final camposClienteComanda =
            configImpressora?.resolverCamposClienteComanda(
                  camposPedido: pedido.camposClienteComanda,
                  camposCliente: widget.cliente?.camposClienteComanda,
                ) ??
                pedido.camposClienteComanda ??
                widget.cliente?.camposClienteComanda ??
                kCamposClienteComandaPadrao;
        final dividaCliente = (loja != null && widget.cliente != null)
            ? PedidoLoja.calcularDividaCliente(
                loja.pedidosLoja,
                clienteId: widget.cliente!.id,
                clienteNome: widget.cliente!.nome,
                pedidoAtual: pedido,
              )
            : null;

        return Dialog(
          backgroundColor: theme.cardBackgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: theme.borderColor.withValues(alpha: 0.6),
            ),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 440,
              maxHeight: MediaQuery.sizeOf(context).height * 0.90 < 720
                  ? MediaQuery.sizeOf(context).height * 0.90
                  : 720,
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: LayoutBuilder(
                builder: (ctx, constraints) {
                  final compacto = constraints.maxWidth < 380;
                  final iconeSino = Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: theme.textColor.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.notifications_active_outlined,
                      color: theme.textColor,
                      size: 20,
                    ),
                  );
                  final botaoEditar = loja != null
                      ? IconButton(
                          icon: Icon(
                            Icons.edit_outlined,
                            color: theme.textColor,
                            size: 20,
                          ),
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          padding: const EdgeInsets.all(4),
                          tooltip: 'Editar itens / observação',
                          onPressed: () => _editarPedido(theme),
                        )
                      : null;
                  final botaoFechar = IconButton(
                    icon: Icon(
                      Icons.close,
                      color: theme.secondaryTextColor,
                      size: 20,
                    ),
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    padding: const EdgeInsets.all(4),
                    tooltip: 'Fechar / Ver depois',
                    onPressed: () => Navigator.of(context)
                        .pop(AcaoComandaNovoPedido.fechar),
                  );

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Cabeçalho com identificação do novo pedido e contador
                      if (compacto) ...[
                        Row(
                          children: [
                            iconeSino,
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Novo Pedido ${_numeroPedido(pedido.numero)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.getTextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                            ),
                            ?botaoEditar,
                            botaoFechar,
                          ],
                        ),
                        if (widget.totalRestantes > 1) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              _badgeFila(theme),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${widget.totalRestantes} novos pedidos pendentes',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.getTextStyle(
                                    fontSize: 11,
                                    color: theme.secondaryTextColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ] else
                        Row(
                          children: [
                            iconeSino,
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Novo Pedido ${_numeroPedido(pedido.numero)}',
                                    style: theme.getTextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: theme.textColor,
                                    ),
                                  ),
                                  if (widget.totalRestantes > 1)
                                    Text(
                                      '${widget.totalRestantes} novos pedidos pendentes',
                                      style: theme.getTextStyle(
                                        fontSize: 11,
                                        color: theme.secondaryTextColor,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (widget.totalRestantes > 1)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: _badgeFila(theme),
                              ),
                            ?botaoEditar,
                            botaoFechar,
                          ],
                        ),
                      const SizedBox(height: 12),

                      // Visualização rica e completa da comanda
                      Flexible(
                        child: SingleChildScrollView(
                          child: ComandaPedido(
                            theme: theme,
                            pedido: pedido,
                            cliente: widget.cliente,
                            largura: 380,
                            mostrarTitulo: false,
                            camposClienteComanda: camposClienteComanda,
                            configuracoesImpressora: configImpressora,
                            dividaCliente: dividaCliente,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Botões de ação solicitados: Recusar, Imprimir e Aceitar
                      if (compacto)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(child: _botaoRecusar(theme)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _botaoImprimir(
                                    theme: theme,
                                    configImpressora: configImpressora,
                                    pedido: pedido,
                                    camposClienteComanda: camposClienteComanda,
                                    dividaCliente: dividaCliente,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            _botaoAceitar(theme),
                          ],
                        )
                      else
                        Row(
                          children: [
                            Expanded(child: _botaoRecusar(theme)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _botaoImprimir(
                                theme: theme,
                                configImpressora: configImpressora,
                                pedido: pedido,
                                camposClienteComanda: camposClienteComanda,
                                dividaCliente: dividaCliente,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: _botaoAceitar(theme)),
                          ],
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
