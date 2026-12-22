import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

/// Bloco de configuração do pedido mínimo para entregas (Catálogo Web).
class BlocoPedidoMinimoEntregaWidget extends StatefulWidget {
  final AppTheme theme;
  final BoxDecoration decoracaoBloco;
  final bool podeEditar;
  final double pedidoMinimoEntrega;
  final Future<void> Function(double valor) onSalvar;

  const BlocoPedidoMinimoEntregaWidget({
    super.key,
    required this.theme,
    required this.decoracaoBloco,
    required this.podeEditar,
    required this.pedidoMinimoEntrega,
    required this.onSalvar,
  });

  @override
  State<BlocoPedidoMinimoEntregaWidget> createState() =>
      _BlocoPedidoMinimoEntregaWidgetState();
}

class _BlocoPedidoMinimoEntregaWidgetState
    extends State<BlocoPedidoMinimoEntregaWidget> {
  late final TextEditingController _ctrl;
  bool _salvando = false;

  String _formatar(double v) =>
      v <= 0 ? '' : v.toStringAsFixed(2).replaceAll('.', ',');

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: _formatar(widget.pedidoMinimoEntrega));
  }

  @override
  void didUpdateWidget(covariant BlocoPedidoMinimoEntregaWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pedidoMinimoEntrega != widget.pedidoMinimoEntrega &&
        !_salvando) {
      final novo = _formatar(widget.pedidoMinimoEntrega);
      if (_ctrl.text != novo) _ctrl.text = novo;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    final limpo = _ctrl.text.trim().replaceAll('.', '').replaceAll(',', '.');
    final valor = (double.tryParse(limpo) ?? 0.0).clamp(0.0, 999999.0);
    setState(() => _salvando = true);
    try {
      await widget.onSalvar(valor);
      if (!mounted) return;
      _ctrl.text = _formatar(valor);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: widget.theme.cardBackgroundColor,
          duration: const Duration(seconds: 2),
          content: Text(
            valor <= 0
                ? 'Pedido mínimo para entrega desativado.'
                : 'Pedido mínimo salvo: R\$ ${valor.toStringAsFixed(2).replaceAll('.', ',')}',
            style: widget.theme.getTextStyle(color: widget.theme.textColor),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: widget.decoracaoBloco,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.shopping_bag_outlined,
                color: theme.textColor,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pedido Mínimo (Entrega)',
                  style: theme.getTextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: theme.textColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Define um valor mínimo de itens para pedidos de entrega no Catálogo Web (deixe vazio ou 0 para desativar). Retirada no balcão não tem mínimo.',
            style: theme.getTextStyle(
              fontSize: 12,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  enabled: widget.podeEditar && !_salvando,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  style: theme.getTextStyle(color: theme.textColor),
                  decoration: InputDecoration(
                    prefixText: 'R\$ ',
                    prefixStyle:
                        theme.getTextStyle(color: theme.secondaryTextColor),
                    hintText: '0,00',
                    hintStyle:
                        theme.getTextStyle(color: theme.secondaryTextColor),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: theme.borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: theme.textColor),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.buttonColor,
                  foregroundColor: theme.textColor,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: widget.podeEditar && !_salvando ? _salvar : null,
                child: Text(
                  'Salvar',
                  style: theme.getTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
