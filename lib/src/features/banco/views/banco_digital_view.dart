import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/banco/models/lancamento_carteira.dart';
import 'package:nous/src/features/banco/services/banco_moedas_service.dart';
import 'package:nous/src/features/banco/services/carteira_ledger_service.dart';
import 'package:nous/src/features/banco/services/dinheiro_centavos_helper.dart';
import 'package:nous/src/features/banco/views/banco_caixinhas_view.dart';
import 'package:nous/src/features/banco/views/banco_cartao_credito_view.dart';
import 'package:nous/src/features/banco/views/banco_cartoes_view.dart';
import 'package:nous/src/features/banco/views/banco_cobrar_view.dart';
import 'package:nous/src/features/banco/views/banco_configuracoes_conta_view.dart';
import 'package:nous/src/features/banco/views/banco_conta_moeda_view.dart';
import 'package:nous/src/features/banco/views/banco_credito_view.dart';
import 'package:nous/src/features/banco/views/banco_depositar_view.dart';
import 'package:nous/src/features/banco/views/banco_hub_contas_view.dart';
import 'package:nous/src/features/banco/views/banco_moedas_view.dart';
import 'package:nous/src/features/banco/views/banco_pagar_view.dart';
import 'package:nous/src/features/banco/views/banco_pix_view.dart';
import 'package:nous/src/features/banco/views/banco_recarga_view.dart';
import 'package:nous/src/features/banco/views/banco_transferencia_view.dart';
import 'package:nous/src/features/banco/views/widgets/banco_acoes_rapidas_widget.dart';
import 'package:nous/src/features/banco/views/widgets/banco_extrato_item_widget.dart';
import 'package:nous/src/features/banco/views/widgets/dialog_confirmacao_previo_banco.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';

/// Hub oficial da Carteira e Banco Digital Nous (clareza estilo Nubank)
/// seguindo integralmente o Design System do Nous.
class BancoDigitalView extends StatefulWidget {
  final String moedaInicial;

  const BancoDigitalView({
    super.key,
    this.moedaInicial = 'BRL',
  });

  @override
  State<BancoDigitalView> createState() => _BancoDigitalViewState();
}

class _BancoDigitalViewState extends State<BancoDigitalView> {
  bool _ocultarValores = false;
  late String _moedaAtiva;
  int _saldoCentavos = 0;
  List<LancamentoCarteira> _extrato = const [];
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _moedaAtiva = widget.moedaInicial;
    BancoMoedasService.garantirCarregado();
    BancoMoedasService.moedasNotifier.addListener(_aoAtualizarMoedas);
    CarteiraLedgerService.versaoCarteiraNotifier.addListener(_carregarDados);
    WidgetsBinding.instance.addPostFrameCallback((_) => _carregarDados());
  }

  @override
  void dispose() {
    BancoMoedasService.moedasNotifier.removeListener(_aoAtualizarMoedas);
    CarteiraLedgerService.versaoCarteiraNotifier.removeListener(_carregarDados);
    super.dispose();
  }

  void _aoAtualizarMoedas() {
    if (!mounted) return;
    final ativas = BancoMoedasService.moedasAtivas;
    if (!ativas.any((m) => m.codigo == _moedaAtiva)) {
      _moedaAtiva = 'BRL';
      _carregarDados();
    } else {
      setState(() {});
    }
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
      moeda: _moedaAtiva,
    );
    final extrato = await CarteiraLedgerService.listarLancamentos(
      cpf,
      moeda: _moedaAtiva,
      limite: 15,
    );
    if (!mounted) return;
    setState(() {
      _saldoCentavos = saldo;
      _extrato = extrato;
      _carregando = false;
    });
  }

  void _abrir(Widget tela) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => tela));
  }

  Widget _chipMoeda(AppTheme theme, String codigo, String rotulo) {
    final ativo = _moedaAtiva == codigo;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: CardHoverNous(
        theme: theme,
        selecionado: ativo,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        borderRadius: 10,
        onTap: () {
          setState(() {
            _moedaAtiva = codigo;
            _carregando = true;
          });
          _carregarDados();
        },
        child: Text(
          rotulo,
          textAlign: TextAlign.center,
          style: theme.getTextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
            color: ativo ? theme.textColor : theme.secondaryTextColor,
          ),
        ),
      ),
    );
  }

  Widget _cardAcompanhe(
    AppTheme theme, {
    required IconData icone,
    required String titulo,
    required String subtitulo,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CardHoverNous(
        theme: theme,
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: theme.backgroundColor.withValues(alpha: 0.6),
                shape: BoxShape.circle,
              ),
              child: Icon(icone, size: 19, color: theme.textColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: theme.getTextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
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
            Icon(
              Icons.chevron_right_rounded,
              size: 19,
              color: theme.secondaryTextColor,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final nomeUsuario = auth.contaAtual?.nome ?? 'Cidadão Nous';
    final primeiroNome = nomeUsuario.trim().split(' ').first;

    final acoesRapidas = <AcaoBancoItem>[
      AcaoBancoItem(
        titulo: 'Área Pix',
        icone: Icons.pix_rounded,
        onTap: () => _abrir(const BancoPixView()),
      ),
      AcaoBancoItem(
        titulo: 'Pagar',
        icone: Icons.qr_code_scanner_rounded,
        onTap: () => _abrir(const BancoPagarView()),
      ),
      AcaoBancoItem(
        titulo: 'Transferir',
        icone: Icons.swap_horiz_rounded,
        onTap: () => _abrir(BancoTransferenciaView(moedaInicial: _moedaAtiva)),
      ),
      AcaoBancoItem(
        titulo: 'Depositar',
        icone: Icons.arrow_downward_rounded,
        onTap: () => _abrir(BancoDepositarView(moedaInicial: _moedaAtiva)),
      ),
      AcaoBancoItem(
        titulo: 'Cobrar',
        icone: Icons.request_quote_outlined,
        onTap: () => _abrir(const BancoCobrarView()),
      ),
      AcaoBancoItem(
        titulo: 'Caixinhas',
        icone: Icons.savings_outlined,
        onTap: () => _abrir(const BancoCaixinhasView()),
      ),
      AcaoBancoItem(
        titulo: 'Crédito',
        icone: Icons.volunteer_activism_outlined,
        onTap: () => _abrir(const BancoCreditoView()),
      ),
      AcaoBancoItem(
        titulo: 'Recarga',
        icone: Icons.phone_android_rounded,
        onTap: () => _abrir(const BancoRecargaView()),
      ),
    ];

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: CustomAppBar(
            title: 'Carteira Nous',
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
              IconButton(
                tooltip: 'Configurações da conta',
                onPressed: () => _abrir(const BancoConfiguracoesContaView()),
                icon: Icon(
                  Icons.settings_outlined,
                  color: theme.textColor,
                  size: 20,
                ),
              ),
              IconButton(
                tooltip: 'Segurança',
                onPressed: () => DialogConfirmacaoPrevioBanco.exibir(
                  context: context,
                  theme: theme,
                  tituloOperacao: 'Central de segurança',
                  valorResumo: 'Proteção da sua conta Nous',
                  icone: Icons.shield_outlined,
                  detalhes: const {
                    'Identidade': 'Vinculada ao seu CPF',
                    'Confirmação': 'Biometria e PIN do dispositivo',
                    'Auditoria': 'Razão contábil imutável',
                  },
                ),
                icon: Icon(
                  Icons.shield_outlined,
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
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
                  children: [
                    // Cabeçalho estilo Nubank com miniatura do perfil público
                    CardHoverNous(
                      theme: theme,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      borderRadius: 12,
                      onTap: () => _abrir(const BancoConfiguracoesContaView()),
                      child: Row(
                        children: [
                          ClipOval(
                            child: SizedBox(
                              width: 42,
                              height: 42,
                              child: ImagemService.construirImagem(
                                auth.contaAtual?.fotoExibicao ?? '',
                                fit: BoxFit.cover,
                                cacheWidth: 120,
                                fallback: Container(
                                  color: theme.cardBackgroundColor,
                                  child: Icon(
                                    Icons.person_outline_rounded,
                                    color: theme.textColor,
                                    size: 22,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Olá, $primeiroNome',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.getTextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                                color: theme.textColor,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: theme.secondaryTextColor,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Seletor dinâmico de moedas + botão para gerenciar
                    ValueListenableBuilder<List<MoedaCarteiraConfig>>(
                      valueListenable: BancoMoedasService.moedasNotifier,
                      builder: (context, _, _) {
                        final ativas = BancoMoedasService.moedasAtivas;
                        return Row(
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: ativas.map((m) {
                                    final curto = m.nome.split(' ').first;
                                    return _chipMoeda(
                                      theme,
                                      m.codigo,
                                      '${m.simbolo} $curto',
                                    );
                                  }).toList(),
                                ),
                              ),
                            ),
                            CardHoverNous(
                              theme: theme,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 9,
                              ),
                              borderRadius: 10,
                              onTap: () => _abrir(const BancoMoedasView()),
                              child: Icon(
                                Icons.add_rounded,
                                size: 18,
                                color: theme.textColor,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 14),

                    // Card principal Conta
                    CardHoverNous(
                      theme: theme,
                      padding: const EdgeInsets.all(18),
                      onTap: () => _abrir(
                        BancoContaMoedaView(moeda: _moedaAtiva),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Conta',
                                style: theme.getTextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: theme.secondaryTextColor,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _carregando
                              ? SizedBox(
                                  height: 28,
                                  width: 28,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: theme.textColor,
                                  ),
                                )
                              : Text(
                                  BancoExtratoItemWidget.formatarValor(
                                    _saldoCentavos,
                                    _moedaAtiva,
                                    ocultar: _ocultarValores,
                                  ),
                                  style: theme.getTextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    color: theme.textColor,
                                  ),
                                ),
                          const SizedBox(height: 4),
                          Text(
                            'Toque para ver extrato completo e opções da moeda',
                            style: theme.getTextStyle(
                              fontSize: 11.5,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Carrossel circular de ações rápidas
                    BancoAcoesRapidasWidget(
                      theme: theme,
                      acoes: acoesRapidas,
                    ),
                    const SizedBox(height: 12),

                    // Meus cartões
                    CardHoverNous(
                      theme: theme,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      onTap: () => _abrir(const BancoCartoesView()),
                      child: Row(
                        children: [
                          Icon(
                            Icons.credit_card_outlined,
                            size: 20,
                            color: theme.textColor,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Meus cartões',
                              style: theme.getTextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: theme.textColor,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 19,
                            color: theme.secondaryTextColor,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Card Cartão de crédito
                    CardHoverNous(
                      theme: theme,
                      padding: const EdgeInsets.all(18),
                      onTap: () => _abrir(const BancoCartaoCreditoView()),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Cartão de crédito',
                                style: theme.getTextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: theme.secondaryTextColor,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Fatura atual',
                            style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            BancoExtratoItemWidget.formatarValor(
                              0,
                              'BRL',
                              ocultar: _ocultarValores,
                            ),
                            style: theme.getTextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: 0.0,
                              minHeight: 6,
                              backgroundColor:
                                  theme.borderColor.withValues(alpha: 0.35),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                theme.textColor,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _ocultarValores
                                ? 'Limite disponível oculto'
                                : 'Limite disponível de ${DinheiroCentavosHelper.formatarBrl(0)}',
                            style: theme.getTextStyle(
                              fontSize: 11.5,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Grade Caixinhas e Crédito solidário
                    Row(
                      children: [
                        Expanded(
                          child: CardHoverNous(
                            theme: theme,
                            padding: const EdgeInsets.all(14),
                            onTap: () => _abrir(const BancoCaixinhasView()),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.savings_outlined,
                                  size: 22,
                                  color: theme.textColor,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Caixinhas',
                                  style: theme.getTextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: theme.textColor,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Organize metas e reservas',
                                  style: theme.getTextStyle(
                                    fontSize: 11.5,
                                    color: theme.secondaryTextColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: CardHoverNous(
                            theme: theme,
                            padding: const EdgeInsets.all(14),
                            onTap: () => _abrir(const BancoCreditoView()),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.volunteer_activism_outlined,
                                  size: 22,
                                  color: theme.textColor,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Crédito solidário',
                                  style: theme.getTextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: theme.textColor,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Regras claras e justas',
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
                    const SizedBox(height: 20),

                    // Acompanhe também
                    Text(
                      'Acompanhe também',
                      style: theme.getTextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _cardAcompanhe(
                      theme,
                      icone: Icons.calendar_month_outlined,
                      titulo: 'Assistente de pagamentos',
                      subtitulo: 'Organize boletos, contas e pagamentos recorrentes',
                      onTap: () => _abrir(const BancoPagarView()),
                    ),
                    _cardAcompanhe(
                      theme,
                      icone: Icons.tune_rounded,
                      titulo: 'Meus limites',
                      subtitulo: 'Controle limites de Pix, transferência e cartão',
                      onTap: () => _abrir(const BancoCartaoCreditoView()),
                    ),
                    _cardAcompanhe(
                      theme,
                      icone: Icons.account_balance_outlined,
                      titulo: 'Hub de contas e instituições',
                      subtitulo: 'Conecte e gerencie contas de outros bancos em um só lugar',
                      onTap: () => _abrir(const BancoHubContasView()),
                    ),
                    _cardAcompanhe(
                      theme,
                      icone: Icons.currency_exchange_rounded,
                      titulo: 'Minhas moedas',
                      subtitulo: 'Ative moedas, deixe de aceitar ou adicione moedas comunitárias locais',
                      onTap: () => _abrir(const BancoMoedasView()),
                    ),
                    const SizedBox(height: 14),

                    // Extrato recente
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Movimentações recentes',
                          style: theme.getTextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        TextButton(
                          onPressed: () => _abrir(
                            BancoContaMoedaView(moeda: _moedaAtiva),
                          ),
                          child: Text(
                            'Ver tudo',
                            style: theme.getTextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (_extrato.isEmpty)
                      EstadoVazioContainer(
                        theme: theme,
                        mensagem: 'Nenhuma movimentação registrada ainda.',
                      )
                    else
                      ..._extrato.map(
                        (lanc) => BancoExtratoItemWidget(
                          theme: theme,
                          lancamento: lanc,
                          moeda: _moedaAtiva,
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
