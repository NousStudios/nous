import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/banco/models/lancamento_carteira.dart';
import 'package:nous/src/features/banco/services/carteira_ledger_service.dart';
import 'package:nous/src/features/banco/views/banco_depositar_view.dart';
import 'package:nous/src/features/banco/views/banco_transferencia_view.dart';
import 'package:nous/src/features/banco/views/widgets/banco_extrato_item_widget.dart';
import 'package:nous/src/features/banco/views/widgets/dialog_confirmacao_previo_banco.dart';

/// Tela dedicada para uma moeda específica (Real, Dólar ou Euro).
class BancoContaMoedaView extends StatefulWidget {
  final String moeda;

  const BancoContaMoedaView({
    super.key,
    required this.moeda,
  });

  @override
  State<BancoContaMoedaView> createState() => _BancoContaMoedaViewState();
}

class _BancoContaMoedaViewState extends State<BancoContaMoedaView> {
  bool _ocultarValores = false;
  bool _carregando = true;
  int _saldoCentavos = 0;
  List<LancamentoCarteira> _extrato = const [];

  @override
  void initState() {
    super.initState();
    CarteiraLedgerService.versaoCarteiraNotifier.addListener(_carregarDados);
    WidgetsBinding.instance.addPostFrameCallback((_) => _carregarDados());
  }

  @override
  void dispose() {
    CarteiraLedgerService.versaoCarteiraNotifier.removeListener(_carregarDados);
    super.dispose();
  }

  Future<void> _carregarDados() async {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    if (auth.modoVisitante) {
      setState(() {
        _saldoCentavos = 0;
        _extrato = const [];
        _carregando = false;
      });
      return;
    }
    final cpf = auth.contaAtual?.cpf ?? auth.cpf;
    final saldo = await CarteiraLedgerService.obterSaldoCentavos(
      cpf,
      moeda: widget.moeda,
    );
    final extrato = await CarteiraLedgerService.listarLancamentos(
      cpf,
      moeda: widget.moeda,
      limite: 50,
    );
    if (!mounted) return;
    setState(() {
      _saldoCentavos = saldo;
      _extrato = extrato;
      _carregando = false;
    });
  }

  int get _totalEntradas => _extrato
      .where((l) => l.tipo.ehCredito)
      .fold(0, (soma, l) => soma + l.valorCentavos);

  int get _totalSaidas => _extrato
      .where((l) => !l.tipo.ehCredito)
      .fold(0, (soma, l) => soma + l.valorCentavos);

  Widget _botaoAcao({
    required AppTheme theme,
    required IconData icone,
    required String titulo,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: CardHoverNous(
        theme: theme,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        onTap: onTap,
        child: Column(
          children: [
            Icon(icone, size: 22, color: theme.textColor),
            const SizedBox(height: 6),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: theme.textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nomeMoeda = BancoExtratoItemWidget.nomeMoeda(widget.moeda);

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: CustomAppBar(
            title: 'Saldo em $nomeMoeda',
            showBackButton: true,
            actions: [
              IconButton(
                tooltip: _ocultarValores ? 'Mostrar valores' : 'Ocultar valores',
                onPressed: () =>
                    setState(() => _ocultarValores = !_ocultarValores),
                icon: Icon(
                  _ocultarValores
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: theme.textColor,
                  size: 20,
                ),
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: RefreshIndicator(
                color: theme.textColor,
                onRefresh: _carregarDados,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                  children: [
                    // Card principal do saldo da moeda
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: theme.cardBackgroundColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: theme.borderColor.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Saldo disponível',
                            style: theme.getTextStyle(
                              fontSize: 12.5,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _carregando
                              ? SizedBox(
                                  height: 30,
                                  width: 30,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: theme.textColor,
                                  ),
                                )
                              : Text(
                                  BancoExtratoItemWidget.formatarValor(
                                    _saldoCentavos,
                                    widget.moeda,
                                    ocultar: _ocultarValores,
                                  ),
                                  style: theme.getTextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    color: theme.textColor,
                                  ),
                                ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: theme.backgroundColor
                                        .withValues(alpha: 0.45),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: theme.borderColor
                                          .withValues(alpha: 0.55),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Entradas',
                                        style: theme.getTextStyle(
                                          fontSize: 11,
                                          color: theme.secondaryTextColor,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        BancoExtratoItemWidget.formatarValor(
                                          _totalEntradas,
                                          widget.moeda,
                                          ocultar: _ocultarValores,
                                        ),
                                        style: theme.getTextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.bold,
                                          color: theme.textColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: theme.backgroundColor
                                        .withValues(alpha: 0.45),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: theme.borderColor
                                          .withValues(alpha: 0.55),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Saídas',
                                        style: theme.getTextStyle(
                                          fontSize: 11,
                                          color: theme.secondaryTextColor,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        BancoExtratoItemWidget.formatarValor(
                                          _totalSaidas,
                                          widget.moeda,
                                          ocultar: _ocultarValores,
                                        ),
                                        style: theme.getTextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.bold,
                                          color: theme.dangerColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Ações rápidas da moeda
                    Row(
                      children: [
                        _botaoAcao(
                          theme: theme,
                          icone: Icons.arrow_downward_rounded,
                          titulo: 'Depositar',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => BancoDepositarView(
                                moedaInicial: widget.moeda,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _botaoAcao(
                          theme: theme,
                          icone: Icons.swap_horiz_rounded,
                          titulo: 'Transferir',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => BancoTransferenciaView(
                                moedaInicial: widget.moeda,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _botaoAcao(
                          theme: theme,
                          icone: Icons.currency_exchange_rounded,
                          titulo: 'Converter',
                          onTap: () => DialogConfirmacaoPrevioBanco.exibir(
                            context: context,
                            theme: theme,
                            tituloOperacao: 'Conversão de moeda',
                            valorResumo: 'Câmbio envolvendo $nomeMoeda',
                            icone: Icons.currency_exchange_rounded,
                            detalhes: {
                              'Moeda de origem': nomeMoeda,
                              'Spread transparente': 'Informado antes do aceite',
                              'Liquidação': 'Imediata',
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    Text(
                      'Histórico em $nomeMoeda',
                      style: theme.getTextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_extrato.isEmpty)
                      EstadoVazioContainer(
                        theme: theme,
                        mensagem:
                            'Nenhuma movimentação registrada em $nomeMoeda.',
                      )
                    else
                      ..._extrato.map(
                        (lanc) => BancoExtratoItemWidget(
                          theme: theme,
                          lancamento: lanc,
                          moeda: widget.moeda,
                          ocultarValores: _ocultarValores,
                        ),
                      ),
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
