import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/banco/models/transacao_pagamento.dart';
import 'package:nous/src/features/banco/services/dinheiro_centavos_helper.dart';
import 'package:nous/src/features/compras/services/checkout_unificado_service.dart';
import 'package:nous/src/features/compras/services/selecao_carrinho_helper.dart';

/// Etapa 1: Conferência dos itens agrupados por loja.
class CheckoutEtapaItensWidget extends StatelessWidget {
  final AppTheme theme;
  final List<GrupoLojaCheckoutInput> grupos;
  final ResumoSelecaoCarrinho resumo;

  const CheckoutEtapaItensWidget({
    super.key,
    required this.theme,
    required this.grupos,
    required this.resumo,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 110),
      children: [
        Text(
          'Confira os itens do seu pedido',
          style: theme.getTextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${resumo.totalItensSelecionados} itens em ${grupos.length} ${grupos.length == 1 ? 'loja' : 'lojas'}',
          style: theme.getTextStyle(
            fontSize: 13,
            color: theme.secondaryTextColor,
          ),
        ),
        const SizedBox(height: 16),
        ...grupos.map((g) {
          final sub = CheckoutUnificadoService.calcularSubtotalItensCentavos(
            g.itens,
          );
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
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
                Row(
                  children: [
                    Icon(
                      Icons.storefront_outlined,
                      size: 18,
                      color: theme.textColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        g.nomeLoja,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.getTextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                    Text(
                      DinheiroCentavosHelper.formatarBrl(sub),
                      style: theme.getTextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 16),
                ...g.itens.map((item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Text(
                            '${item.quantidade}x ',
                            style: theme.getTextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              item.nomeItem,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.getTextStyle(
                                fontSize: 12.5,
                                color: theme.textColor,
                              ),
                            ),
                          ),
                          Text(
                            DinheiroCentavosHelper.formatarBrl(
                              DinheiroCentavosHelper.deDouble(
                                item.precoUnitario * item.quantidade,
                              ),
                            ),
                            style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    )),
                if (g.cupomLojaCodigo != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Cupom aplicado: ${g.cupomLojaCodigo}',
                    style: theme.getTextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ],
              ],
            ),
          );
        }),
      ],
    );
  }
}

/// Etapa 2: Escolha entre entrega no endereço ou retirada na loja.
class CheckoutEtapaEntregaWidget extends StatelessWidget {
  final AppTheme theme;
  final bool ehRetirada;
  final ValueChanged<bool> onAlterarRetirada;
  final TextEditingController enderecoCtrl;
  final TextEditingController obsCtrl;

  const CheckoutEtapaEntregaWidget({
    super.key,
    required this.theme,
    required this.ehRetirada,
    required this.onAlterarRetirada,
    required this.enderecoCtrl,
    required this.obsCtrl,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 110),
      children: [
        Text(
          'Como você quer receber?',
          style: theme.getTextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        const SizedBox(height: 14),
        CardHoverNous(
          theme: theme,
          selecionado: !ehRetirada,
          padding: const EdgeInsets.all(14),
          onTap: () => onAlterarRetirada(false),
          child: Row(
            children: [
              Icon(
                !ehRetirada
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                size: 20,
                color: theme.textColor,
              ),
              const SizedBox(width: 10),
              Icon(Icons.local_shipping_outlined, color: theme.textColor),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Receber no meu endereço',
                      style: theme.getTextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    Text(
                      'Acompanhe a entrega e veja a rota no mapa',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        CardHoverNous(
          theme: theme,
          selecionado: ehRetirada,
          padding: const EdgeInsets.all(14),
          onTap: () => onAlterarRetirada(true),
          child: Row(
            children: [
              Icon(
                ehRetirada
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                size: 20,
                color: theme.textColor,
              ),
              const SizedBox(width: 10),
              Icon(Icons.storefront_outlined, color: theme.textColor),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Retirar na loja',
                      style: theme.getTextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    Text(
                      'Combine o horário direto com a loja, sem taxa de frete',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (!ehRetirada) ...[
          ThemedTextField(
            theme: theme,
            controller: enderecoCtrl,
            label: 'Endereço completo de entrega',
          ),
          const SizedBox(height: 12),
        ],
        ThemedTextField(
          theme: theme,
          controller: obsCtrl,
          label: 'Observação para as lojas (opcional)',
          linhas: 2,
        ),
      ],
    );
  }
}

/// Etapa 3: Escolha da forma de pagamento.
class CheckoutEtapaPagamentoWidget extends StatelessWidget {
  final AppTheme theme;
  final MetodoPagamentoCheckout metodo;
  final int saldoCarteiraCentavos;
  final bool saldoSuficiente;
  final ValueChanged<MetodoPagamentoCheckout> onSelecionar;

  const CheckoutEtapaPagamentoWidget({
    super.key,
    required this.theme,
    required this.metodo,
    required this.saldoCarteiraCentavos,
    required this.saldoSuficiente,
    required this.onSelecionar,
  });

  Widget _opcao({
    required MetodoPagamentoCheckout item,
    required IconData icone,
    required String subtitulo,
    bool desabilitado = false,
  }) {
    final selecionado = metodo == item;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CardHoverNous(
        theme: theme,
        selecionado: selecionado,
        padding: const EdgeInsets.all(14),
        onTap: desabilitado ? null : () => onSelecionar(item),
        child: Row(
          children: [
            Icon(
              selecionado
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
              size: 20,
              color: desabilitado
                  ? theme.secondaryTextColor.withValues(alpha: 0.5)
                  : theme.textColor,
            ),
            const SizedBox(width: 10),
            Icon(
              icone,
              size: 22,
              color: desabilitado
                  ? theme.secondaryTextColor.withValues(alpha: 0.5)
                  : theme.textColor,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.rotulo,
                    style: theme.getTextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: desabilitado
                          ? theme.secondaryTextColor.withValues(alpha: 0.6)
                          : theme.textColor,
                    ),
                  ),
                  Text(
                    subtitulo,
                    style: theme.getTextStyle(
                      fontSize: 11.5,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final saldoFmt = DinheiroCentavosHelper.formatarBrl(saldoCarteiraCentavos);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 110),
      children: [
        Text(
          'Escolha como pagar',
          style: theme.getTextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        const SizedBox(height: 14),
        _opcao(
          item: MetodoPagamentoCheckout.combinarComLoja,
          icone: Icons.handshake_outlined,
          subtitulo:
              'Gera o pedido e você combina o pagamento direto com cada loja.',
        ),
        _opcao(
          item: MetodoPagamentoCheckout.carteiraNous,
          icone: Icons.account_balance_wallet_outlined,
          subtitulo: saldoSuficiente
              ? 'Saldo disponível: $saldoFmt'
              : 'Saldo insuficiente ($saldoFmt).',
          desabilitado: !saldoSuficiente,
        ),
        _opcao(
          item: MetodoPagamentoCheckout.pixOnline,
          icone: Icons.qr_code_2_rounded,
          subtitulo: 'Gera intenção segura de pagamento via Pix.',
        ),
      ],
    );
  }
}

/// Etapa 4: Revisão final antes da confirmação da compra.
class CheckoutEtapaRevisaoWidget extends StatelessWidget {
  final AppTheme theme;
  final bool ehRetirada;
  final String enderecoTexto;
  final MetodoPagamentoCheckout metodo;
  final int totalLojas;
  final ResumoSelecaoCarrinho resumo;
  final String? cupomGlobalCodigo;
  final String erro;

  const CheckoutEtapaRevisaoWidget({
    super.key,
    required this.theme,
    required this.ehRetirada,
    required this.enderecoTexto,
    required this.metodo,
    required this.totalLojas,
    required this.resumo,
    this.cupomGlobalCodigo,
    required this.erro,
  });

  Widget _linha(String rotulo, String valor, {bool destaque = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            rotulo,
            style: theme.getTextStyle(
              fontSize: destaque ? 14.5 : 12.5,
              fontWeight: destaque ? FontWeight.bold : FontWeight.normal,
              color: destaque ? theme.textColor : theme.secondaryTextColor,
            ),
          ),
          Text(
            valor,
            style: theme.getTextStyle(
              fontSize: destaque ? 16 : 12.5,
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 110),
      children: [
        Text(
          'Revise e confirme sua compra',
          style: theme.getTextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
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
              _linha(
                'Entrega',
                ehRetirada
                    ? 'Retirar na loja'
                    : (enderecoTexto.trim().isNotEmpty
                        ? enderecoTexto.trim()
                        : 'A combinar com a loja'),
              ),
              _linha('Pagamento', metodo.rotulo),
              _linha(
                'Lojas',
                '$totalLojas ${totalLojas == 1 ? 'loja' : 'lojas'}',
              ),
              const Divider(height: 18),
              _linha(
                'Subtotal (${resumo.totalItensSelecionados} itens)',
                DinheiroCentavosHelper.formatarBrl(resumo.subtotalCentavos),
              ),
              if (resumo.descontosLojaCentavos > 0)
                _linha(
                  'Descontos das lojas',
                  '- ${DinheiroCentavosHelper.formatarBrl(resumo.descontosLojaCentavos)}',
                ),
              if (resumo.descontoGlobalCentavos > 0)
                _linha(
                  'Cupom Nous${cupomGlobalCodigo != null ? ' ($cupomGlobalCodigo)' : ''}',
                  '- ${DinheiroCentavosHelper.formatarBrl(resumo.descontoGlobalCentavos)}',
                ),
              const Divider(height: 18),
              _linha(
                'Total a pagar',
                DinheiroCentavosHelper.formatarBrl(resumo.totalFinalCentavos),
                destaque: true,
              ),
            ],
          ),
        ),
        if (erro.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            erro,
            style: theme.getTextStyle(
              fontSize: 12.5,
              color: theme.dangerColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}
