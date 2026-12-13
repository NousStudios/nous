import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';

/// Diálogo isolado para exibir os detalhes de um abatimento de fiado do cliente.
class AbateDetalhesClienteDialog extends StatelessWidget {
  final AppTheme theme;
  final int numeroPedido;
  final PagamentoFiado pagamento;
  final String Function(double) formatarValor;

  const AbateDetalhesClienteDialog({
    super.key,
    required this.theme,
    required this.numeroPedido,
    required this.pagamento,
    required this.formatarValor,
  });

  static Future<void> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required int numeroPedido,
    required PagamentoFiado pagamento,
    required String Function(double) formatarValor,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => AbateDetalhesClienteDialog(
        theme: theme,
        numeroPedido: numeroPedido,
        pagamento: pagamento,
        formatarValor: formatarValor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = pagamento.dataHora;
    final dataStr =
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} às ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final recebedor = pagamento.autorNome.trim().isNotEmpty
        ? pagamento.autorNome.trim()
        : 'Não registrado';
    final comentario = pagamento.comentario.trim();

    return Dialog(
      backgroundColor: theme.cardBackgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.borderColor),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 440,
          maxHeight: MediaQuery.sizeOf(context).height * 0.90,
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Detalhes do Abatimento',
                        style: theme.getTextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: theme.textColor),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.backgroundColor.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: theme.borderColor.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Column(
                    children: [
                      _linhaDetalhe(
                        'Pedido',
                        '#${numeroPedido.toString().padLeft(4, '0')}',
                      ),
                      const SizedBox(height: 6),
                      _linhaDetalhe('Data e hora', dataStr),
                      const SizedBox(height: 6),
                      _linhaDetalhe(
                        'Valor abatido',
                        formatarValor(pagamento.valor),
                        destaque: true,
                      ),
                      const SizedBox(height: 6),
                      _linhaDetalhe('Forma recebida', pagamento.formaPagamento),
                      const SizedBox(height: 6),
                      _linhaDetalhe('Recebido por', recebedor),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.backgroundColor.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: theme.borderColor.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Comentário',
                        style: theme.getTextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        comentario.isNotEmpty
                            ? comentario
                            : 'Sem comentário registrado.',
                        style: theme.getTextStyle(
                          fontSize: 13,
                          color: comentario.isNotEmpty
                              ? theme.textColor
                              : theme.secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Fechar',
                      style: theme.getTextStyle(
                        color: theme.textColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _linhaDetalhe(
    String rotulo,
    String valor, {
    bool destaque = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          rotulo,
          style: theme.getTextStyle(
            fontSize: 12,
            color: theme.secondaryTextColor,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            valor,
            textAlign: TextAlign.end,
            style: theme.getTextStyle(
              fontSize: destaque ? 14 : 12,
              fontWeight: destaque ? FontWeight.bold : FontWeight.w600,
              color: theme.textColor,
            ),
          ),
        ),
      ],
    );
  }
}
