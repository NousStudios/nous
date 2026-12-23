import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/banco/models/transacao_pagamento.dart';
import 'package:nous/src/features/banco/services/dinheiro_centavos_helper.dart';
import 'package:nous/src/features/compras/services/checkout_unificado_service.dart';
import 'package:nous/src/features/compras/services/selecao_carrinho_helper.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';

/// Diálogo centralizado de revisão e confirmação do Checkout Unificado Multi-Loja.
class DialogCheckoutUnificado extends StatefulWidget {
  final AppTheme theme;
  final String cpfComprador;
  final List<GrupoLojaCheckoutInput> grupos;
  final ResumoSelecaoCarrinho resumo;
  final int saldoCarteiraCentavos;
  final String? cupomGlobalCodigo;
  final PdvProvider pdv;

  const DialogCheckoutUnificado({
    super.key,
    required this.theme,
    required this.cpfComprador,
    required this.grupos,
    required this.resumo,
    required this.saldoCarteiraCentavos,
    this.cupomGlobalCodigo,
    required this.pdv,
  });

  @override
  State<DialogCheckoutUnificado> createState() =>
      _DialogCheckoutUnificadoState();
}

class _DialogCheckoutUnificadoState extends State<DialogCheckoutUnificado> {
  final _enderecoCtrl = TextEditingController();
  final _obsCtrl = TextEditingController();
  late final String _chaveIdempotencia;
  MetodoPagamentoCheckout _metodo = MetodoPagamentoCheckout.combinarComLoja;
  bool _processando = false;
  String _erro = '';

  @override
  void initState() {
    super.initState();
    _chaveIdempotencia =
        'ui_${DateTime.now().microsecondsSinceEpoch}_${widget.cpfComprador.hashCode.abs()}';
  }

  @override
  void dispose() {
    _enderecoCtrl.dispose();
    _obsCtrl.dispose();
    super.dispose();
  }

  bool get _saldoSuficiente =>
      widget.saldoCarteiraCentavos >= widget.resumo.totalFinalCentavos;

  Future<void> _confirmarCompra() async {
    if (_processando) return;
    setState(() {
      _processando = true;
      _erro = '';
    });

    final resultado = await CheckoutUnificadoService.finalizarCheckout(
      cpfComprador: widget.cpfComprador,
      grupos: widget.grupos,
      metodoPagamento: _metodo,
      chaveIdempotencia: _chaveIdempotencia,
      cupomGlobalCodigo: widget.cupomGlobalCodigo,
      enderecoEntrega: _enderecoCtrl.text,
      observacao: _obsCtrl.text,
      pdvParaLimparCarrinho: widget.pdv,
    );

    if (!mounted) return;
    if (!resultado.sucesso) {
      setState(() {
        _processando = false;
        _erro = resultado.erro;
      });
      return;
    }

    Navigator.of(context).pop(resultado);
  }

  Widget _opcaoPagamento({
    required MetodoPagamentoCheckout metodo,
    required IconData icone,
    required String subtitulo,
    bool desabilitado = false,
  }) {
    final theme = widget.theme;
    final selecionado = _metodo == metodo;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: desabilitado
            ? null
            : () => setState(() {
                  _metodo = metodo;
                  _erro = '';
                }),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: selecionado
                ? theme.borderColor.withValues(alpha: 0.22)
                : theme.backgroundColor.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selecionado
                  ? theme.textColor
                  : theme.borderColor.withValues(alpha: 0.6),
              width: selecionado ? 1.2 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selecionado
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                size: 18,
                color: desabilitado
                    ? theme.secondaryTextColor.withValues(alpha: 0.5)
                    : theme.textColor,
              ),
              const SizedBox(width: 8),
              Icon(
                icone,
                size: 18,
                color: desabilitado
                    ? theme.secondaryTextColor.withValues(alpha: 0.5)
                    : theme.textColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      metodo.rotulo,
                      style: theme.getTextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: desabilitado
                            ? theme.secondaryTextColor.withValues(alpha: 0.6)
                            : theme.textColor,
                      ),
                    ),
                    Text(
                      subtitulo,
                      style: theme.getTextStyle(
                        fontSize: 11,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _linhaValor(String rotulo, String valor, {bool destaque = false}) {
    final theme = widget.theme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            rotulo,
            style: theme.getTextStyle(
              fontSize: destaque ? 13.5 : 12,
              fontWeight: destaque ? FontWeight.bold : FontWeight.normal,
              color: destaque ? theme.textColor : theme.secondaryTextColor,
            ),
          ),
          Text(
            valor,
            style: theme.getTextStyle(
              fontSize: destaque ? 14 : 12,
              fontWeight: destaque ? FontWeight.bold : FontWeight.w600,
              color: theme.textColor,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final saldoFmt =
        DinheiroCentavosHelper.formatarBrl(widget.saldoCarteiraCentavos);

    return DialogPadraoNous(
      theme: theme,
      maxWidth: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.shopping_bag_outlined,
                  size: 20, color: theme.textColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Revisão da Compra (${widget.grupos.length} ${widget.grupos.length == 1 ? 'loja' : 'lojas'})',
                  style: theme.getTextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
              IconButton(
                onPressed:
                    _processando ? null : () => Navigator.of(context).pop(),
                icon: Icon(Icons.close, size: 18, color: theme.secondaryTextColor),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Lojas incluídas
          ...widget.grupos.map((g) {
            final sub = CheckoutUnificadoService.calcularSubtotalItensCentavos(
              g.itens,
            );
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.backgroundColor.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(10),
                border:
                    Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
              ),
              child: Row(
                children: [
                  Icon(Icons.storefront_outlined,
                      size: 16, color: theme.textColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          g.nomeLoja,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.getTextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        Text(
                          '${g.itens.fold<int>(0, (s, i) => s + i.quantidade)} itens'
                          '${g.cupomLojaCodigo != null ? ' • Cupom: ${g.cupomLojaCodigo}' : ''}',
                          style: theme.getTextStyle(
                            fontSize: 11,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    DinheiroCentavosHelper.formatarBrl(sub),
                    style: theme.getTextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 10),

          Text(
            'Forma de pagamento',
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 6),
          _opcaoPagamento(
            metodo: MetodoPagamentoCheckout.combinarComLoja,
            icone: Icons.handshake_outlined,
            subtitulo: 'Fluxo local-first: gera o pedido para combinar direto com cada loja.',
          ),
          _opcaoPagamento(
            metodo: MetodoPagamentoCheckout.carteiraNous,
            icone: Icons.account_balance_wallet_outlined,
            subtitulo: _saldoSuficiente
                ? 'Saldo disponível: $saldoFmt (modo Sandbox)'
                : 'Saldo insuficiente ($saldoFmt).',
            desabilitado: !_saldoSuficiente,
          ),
          _opcaoPagamento(
            metodo: MetodoPagamentoCheckout.pixOnline,
            icone: Icons.qr_code_2_rounded,
            subtitulo: 'Gera intenção segura pronta para o futuro Servidor Mãe.',
          ),
          const SizedBox(height: 8),

          ThemedTextField(
            controller: _enderecoCtrl,
            theme: theme,
            label: 'Endereço de entrega (opcional)',
          ),
          const SizedBox(height: 8),
          ThemedTextField(
            controller: _obsCtrl,
            theme: theme,
            label: 'Observação para as lojas (opcional)',
          ),
          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.backgroundColor.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(10),
              border:
                  Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
            ),
            child: Column(
              children: [
                _linhaValor(
                  'Subtotal (${widget.resumo.totalItensSelecionados} itens)',
                  DinheiroCentavosHelper.formatarBrl(
                    widget.resumo.subtotalCentavos,
                  ),
                ),
                if (widget.resumo.descontosLojaCentavos > 0)
                  _linhaValor(
                    'Desconto das lojas',
                    '- ${DinheiroCentavosHelper.formatarBrl(widget.resumo.descontosLojaCentavos)}',
                  ),
                if (widget.resumo.descontoGlobalCentavos > 0)
                  _linhaValor(
                    'Cupom Nous${widget.cupomGlobalCodigo != null ? ' (${widget.cupomGlobalCodigo})' : ''}',
                    '- ${DinheiroCentavosHelper.formatarBrl(widget.resumo.descontoGlobalCentavos)}',
                  ),
                const Divider(height: 14),
                _linhaValor(
                  'Total',
                  DinheiroCentavosHelper.formatarBrl(
                    widget.resumo.totalFinalCentavos,
                  ),
                  destaque: true,
                ),
              ],
            ),
          ),

          if (_erro.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              _erro,
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.dangerColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 14),

          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.buttonColor,
              foregroundColor: theme.buttonTextColor,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: _processando ? null : _confirmarCompra,
            icon: _processando
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: theme.buttonTextColor,
                    ),
                  )
                : const Icon(Icons.check_circle_outline, size: 18),
            label: Text(
              _processando
                  ? 'Processando com segurança...'
                  : 'Confirmar compra (${DinheiroCentavosHelper.formatarBrl(widget.resumo.totalFinalCentavos)})',
              style: theme.getTextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: theme.buttonTextColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
