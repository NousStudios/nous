import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/features/banco/models/transacao_pagamento.dart';
import 'package:nous/src/features/banco/services/dinheiro_centavos_helper.dart';
import 'package:nous/src/features/compras/services/checkout_unificado_service.dart';
import 'package:nous/src/features/compras/services/selecao_carrinho_helper.dart';
import 'package:nous/src/features/compras/views/widgets/checkout_etapa_sucesso_widget.dart';
import 'package:nous/src/features/compras/views/widgets/checkout_etapas_compra_widgets.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';

/// Fluxo passo a passo de compra estilo Mercado Livre com `PageView`
/// (slide fluido esquerda ↔ direita) e acompanhamento visual após confirmação.
class CheckoutFluxoView extends StatefulWidget {
  final String cpfComprador;
  final List<GrupoLojaCheckoutInput> grupos;
  final ResumoSelecaoCarrinho resumo;
  final int saldoCarteiraCentavos;
  final String? cupomGlobalCodigo;
  final PdvProvider pdv;

  const CheckoutFluxoView({
    super.key,
    required this.cpfComprador,
    required this.grupos,
    required this.resumo,
    required this.saldoCarteiraCentavos,
    this.cupomGlobalCodigo,
    required this.pdv,
  });

  @override
  State<CheckoutFluxoView> createState() => _CheckoutFluxoViewState();
}

class _CheckoutFluxoViewState extends State<CheckoutFluxoView> {
  final _enderecoCtrl = TextEditingController();
  final _obsCtrl = TextEditingController();
  late final PageController _pageController;
  late final String _chaveIdempotencia;

  int _etapa = 0; // 0: Itens, 1: Entrega, 2: Pagamento, 3: Revisão, 4: Sucesso
  bool _ehRetirada = false;
  MetodoPagamentoCheckout _metodo = MetodoPagamentoCheckout.combinarComLoja;
  bool _processando = false;
  String _erro = '';
  ResultadoCheckoutUnificado? _resultadoFinal;

  static const _rotulosEtapas = ['Itens', 'Entrega', 'Pagamento', 'Revisão'];

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
    _chaveIdempotencia =
        'ui_${DateTime.now().microsecondsSinceEpoch}_${widget.cpfComprador.hashCode.abs()}';
  }

  @override
  void dispose() {
    _pageController.dispose();
    _enderecoCtrl.dispose();
    _obsCtrl.dispose();
    super.dispose();
  }

  bool get _saldoSuficiente =>
      widget.saldoCarteiraCentavos >= widget.resumo.totalFinalCentavos;

  void _irParaEtapa(int nova) {
    setState(() {
      _etapa = nova;
      _erro = '';
    });
    _pageController.animateToPage(
      nova,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _confirmarCompra() async {
    if (_processando) return;
    setState(() {
      _processando = true;
      _erro = '';
    });

    final enderecoFinal =
        _ehRetirada ? 'Retirada na loja' : _enderecoCtrl.text.trim();

    final resultado = await CheckoutUnificadoService.finalizarCheckout(
      cpfComprador: widget.cpfComprador,
      grupos: widget.grupos,
      metodoPagamento: _metodo,
      chaveIdempotencia: _chaveIdempotencia,
      cupomGlobalCodigo: widget.cupomGlobalCodigo,
      enderecoEntrega: enderecoFinal,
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

    setState(() {
      _processando = false;
      _resultadoFinal = resultado;
      _etapa = 4;
    });
    _pageController.animateToPage(
      4,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _barraProgresso(AppTheme theme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        border: Border(
          bottom: BorderSide(color: theme.borderColor.withValues(alpha: 0.6)),
        ),
      ),
      child: Row(
        children: List.generate(_rotulosEtapas.length, (i) {
          final concluida = _etapa > i;
          final ativa = _etapa == i;
          final destaque = concluida || ativa;
          return Expanded(
            child: Row(
              children: [
                if (i > 0)
                  Expanded(
                    child: Container(
                      height: 2,
                      color: _etapa >= i
                          ? theme.textColor
                          : theme.borderColor.withValues(alpha: 0.45),
                    ),
                  ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: destaque
                            ? theme.buttonColor
                            : theme.backgroundColor.withValues(alpha: 0.6),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: destaque
                              ? theme.buttonColor
                              : theme.borderColor.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Center(
                        child: concluida
                            ? Icon(
                                Icons.check_rounded,
                                size: 14,
                                color: theme.buttonTextColor,
                              )
                            : Text(
                                '${i + 1}',
                                style: theme.getTextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: destaque
                                      ? theme.buttonTextColor
                                      : theme.secondaryTextColor,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _rotulosEtapas[i],
                      style: theme.getTextStyle(
                        fontSize: 10.5,
                        fontWeight: ativa ? FontWeight.bold : FontWeight.w500,
                        color:
                            ativa ? theme.textColor : theme.secondaryTextColor,
                      ),
                    ),
                  ],
                ),
                if (i < _rotulosEtapas.length - 1)
                  Expanded(
                    child: Container(
                      height: 2,
                      color: _etapa > i
                          ? theme.textColor
                          : theme.borderColor.withValues(alpha: 0.45),
                    ),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _rodape(AppTheme theme) {
    final ehSucesso = _etapa == 4;
    final ehRevisao = _etapa == 3;
    final totalFmt =
        DinheiroCentavosHelper.formatarBrl(widget.resumo.totalFinalCentavos);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        border: Border(
          top: BorderSide(color: theme.borderColor.withValues(alpha: 0.7)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (!ehSucesso) ...[
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total',
                      style: theme.getTextStyle(
                        fontSize: 11.5,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                    Text(
                      totalFmt,
                      style: theme.getTextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.buttonColor,
                  foregroundColor: theme.buttonTextColor,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _processando
                    ? null
                    : () {
                        if (ehSucesso) {
                          Navigator.of(context).pop(_resultadoFinal);
                        } else if (ehRevisao) {
                          _confirmarCompra();
                        } else {
                          _irParaEtapa(_etapa + 1);
                        }
                      },
                child: _processando
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: theme.buttonTextColor,
                        ),
                      )
                    : Text(
                        ehSucesso
                            ? 'Concluir e ver compras'
                            : (ehRevisao ? 'Confirmar compra' : 'Continuar'),
                        style: theme.getTextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: theme.buttonTextColor,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return PopScope(
          canPop: _etapa == 0 || _etapa == 4,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _etapa > 0 && _etapa < 4) {
              _irParaEtapa(_etapa - 1);
            }
          },
          child: Scaffold(
            backgroundColor: theme.backgroundColor,
            appBar: CustomAppBar(
              title: _etapa == 4 ? 'Pedido confirmado' : 'Finalizar compra',
              showBackButton: true,
              onBackPressed: () {
                if (_etapa > 0 && _etapa < 4) {
                  _irParaEtapa(_etapa - 1);
                } else {
                  Navigator.of(context).pop(_resultadoFinal);
                }
              },
            ),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Column(
                  children: [
                    if (_etapa < 4) _barraProgresso(theme),
                    Expanded(
                      child: PageView(
                        controller: _pageController,
                        physics: const NeverScrollableScrollPhysics(),
                        children: [
                          CheckoutEtapaItensWidget(
                            theme: theme,
                            grupos: widget.grupos,
                            resumo: widget.resumo,
                          ),
                          CheckoutEtapaEntregaWidget(
                            theme: theme,
                            ehRetirada: _ehRetirada,
                            onAlterarRetirada: (v) =>
                                setState(() => _ehRetirada = v),
                            enderecoCtrl: _enderecoCtrl,
                            obsCtrl: _obsCtrl,
                          ),
                          CheckoutEtapaPagamentoWidget(
                            theme: theme,
                            metodo: _metodo,
                            saldoCarteiraCentavos: widget.saldoCarteiraCentavos,
                            saldoSuficiente: _saldoSuficiente,
                            onSelecionar: (m) => setState(() {
                              _metodo = m;
                              _erro = '';
                            }),
                          ),
                          CheckoutEtapaRevisaoWidget(
                            theme: theme,
                            ehRetirada: _ehRetirada,
                            enderecoTexto: _enderecoCtrl.text,
                            metodo: _metodo,
                            totalLojas: widget.grupos.length,
                            resumo: widget.resumo,
                            cupomGlobalCodigo: widget.cupomGlobalCodigo,
                            erro: _erro,
                          ),
                          CheckoutEtapaSucessoWidget(
                            theme: theme,
                            grupos: widget.grupos,
                            pdv: widget.pdv,
                            ehRetirada: _ehRetirada,
                          ),
                        ],
                      ),
                    ),
                    _rodape(theme),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
