import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/banco/models/lancamento_carteira.dart';
import 'package:nous/src/features/banco/services/carteira_ledger_service.dart';
import 'package:nous/src/features/banco/services/dinheiro_centavos_helper.dart';
import 'package:nous/src/features/banco/views/widgets/banco_acoes_rapidas_widget.dart';

/// Carcaça visual completa do Banco Digital Nous (clareza estilo Nubank)
/// seguindo integralmente o Design System do Nous.
/// Exibe o saldo real do ledger local (Sandbox) e prepara a experiência
/// para a ativação futura do Servidor Mãe + parceiro bancário regulado (BaaS).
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

  static const _acoesRapidas = <AcaoBancoItem>[
    AcaoBancoItem(
      titulo: 'Área Pix',
      icone: Icons.pix_rounded,
      descricao:
          'Envie, receba e pague por QR Code ou copia e cola com transparência total.',
      detalhesFuturo:
          'Será ativada com o Servidor Mãe integrado a uma instituição de pagamento autorizada pelo Banco Central (BaaS).',
    ),
    AcaoBancoItem(
      titulo: 'Pagar',
      icone: Icons.qr_code_scanner_rounded,
      descricao:
          'Pague boletos, contas de consumo e pedidos de lojas Nous diretamente da sua carteira.',
      detalhesFuturo:
          'O pagamento entre lojas e usuários já possui fundação em centavos inteiros e chave de idempotência no ledger local.',
    ),
    AcaoBancoItem(
      titulo: 'Transferir',
      icone: Icons.swap_horiz_rounded,
      descricao:
          'Transfira valores para outro CPF ou loja da rede Nous sem tarifas escondidas.',
      detalhesFuturo:
          'Exigirá confirmação forte (biometria/PIN) e assinatura digital Ed25519 no Servidor Mãe.',
    ),
    AcaoBancoItem(
      titulo: 'Depositar',
      icone: Icons.arrow_downward_rounded,
      descricao:
          'Adicione saldo na sua carteira via Pix ou boleto para comprar em qualquer loja.',
      detalhesFuturo:
          'No modo real, todo depósito gera automaticamente um lançamento imutável no razão contábil.',
    ),
    AcaoBancoItem(
      titulo: 'Cobrar',
      icone: Icons.request_quote_outlined,
      descricao:
          'Gere um link ou QR Code rápido para cobrar serviços, entregas ou rachas entre amigos.',
      detalhesFuturo:
          'Integrará direto com o PDV, Fretes e Mensageria do Nous.',
    ),
    AcaoBancoItem(
      titulo: 'Caixinhas',
      icone: Icons.savings_outlined,
      badge: 'Em breve',
      descricao:
          'Separe dinheiro por objetivo (reserva de emergência, reforma, estudos ou fundo coletivo).',
      detalhesFuturo:
          'Permitirá também metas compartilhadas com transparência radical na Ágora.',
    ),
    AcaoBancoItem(
      titulo: 'Crédito',
      icone: Icons.volunteer_activism_outlined,
      descricao:
          'Acesso a crédito solidário com regras transparentes e sem juros abusivos.',
      detalhesFuturo:
          'Será deliberado coletivamente e auditável, longe da especulação financeira tradicional.',
    ),
    AcaoBancoItem(
      titulo: 'Recarga',
      icone: Icons.phone_android_rounded,
      descricao:
          'Recarregue seu celular ou bilhete de transporte diretamente pelo saldo.',
      detalhesFuturo:
          'Depende da integração do Servidor Mãe com convênios e parceiros regulados.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _moedaAtiva = widget.moedaInicial;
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

  String _simboloMoeda(String moeda) {
    switch (moeda) {
      case 'USD':
        return '\$ ';
      case 'EUR':
        return '€ ';
      default:
        return 'R\$ ';
    }
  }

  String _formatarValor(int centavos) {
    if (_ocultarValores) return '••••••';
    final numFmt = DinheiroCentavosHelper.formatarBrl(
      centavos,
      incluirSimbolo: false,
    );
    return '${_simboloMoeda(_moedaAtiva)}$numFmt';
  }

  void _abrirDetalheRecurso(AppTheme theme, AcaoBancoItem item) {
    showDialog<void>(
      context: context,
      builder: (ctx) => DialogPadraoNous(
        theme: theme,
        maxWidth: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: theme.backgroundColor.withValues(alpha: 0.6),
                    shape: BoxShape.circle,
                    border: Border.all(color: theme.borderColor),
                  ),
                  child: Icon(item.icone, size: 22, color: theme.textColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.titulo,
                    style: theme.getTextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              item.descricao,
              style: theme.getTextStyle(
                fontSize: 13,
                color: theme.textColor,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.backgroundColor.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: theme.borderColor.withValues(alpha: 0.6),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: theme.secondaryTextColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Prévia visual (Pré-Servidor Mãe): ${item.detalhesFuturo}',
                      style: theme.getTextStyle(
                        fontSize: 11.5,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.buttonColor,
                  foregroundColor: theme.buttonTextColor,
                ),
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  'Entendi',
                  style: theme.getTextStyle(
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

  Widget _chipMoeda(AppTheme theme, String codigo, String rotulo) {
    final ativo = _moedaAtiva == codigo;
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() {
            _moedaAtiva = codigo;
            _carregando = true;
          });
          _carregarDados();
        },
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: ativo
                ? theme.buttonColor
                : theme.backgroundColor.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: ativo
                  ? theme.buttonColor
                  : theme.borderColor.withValues(alpha: 0.6),
            ),
          ),
          child: Text(
            rotulo,
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: ativo ? theme.buttonTextColor : theme.secondaryTextColor,
            ),
          ),
        ),
      ),
    );
  }

  String _formatarData(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} • $h:$min';
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final nomeUsuario = auth.contaAtual?.nome ?? 'Cidadão Nous';
    final primeiroNome = nomeUsuario.trim().split(' ').first;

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
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: RefreshIndicator(
                color: theme.textColor,
                onRefresh: _carregarDados,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                  children: [
                    // Saudação + Selo de transparência
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Olá, $primeiroNome',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.getTextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: theme.cardBackgroundColor,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: theme.borderColor.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Text(
                            'Prévia • Sandbox',
                            style: theme.getTextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Seletor de moeda (Real / Dólar / Euro)
                    Row(
                      children: [
                        _chipMoeda(theme, 'BRL', 'R\$ Real'),
                        const SizedBox(width: 8),
                        _chipMoeda(theme, 'USD', '\$ Dólar'),
                        const SizedBox(width: 8),
                        _chipMoeda(theme, 'EUR', '€ Euro'),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Bloco principal "Conta" (estilo Nubank)
                    CardHoverNous(
                      theme: theme,
                      padding: const EdgeInsets.all(16),
                      onTap: () => _abrirDetalheRecurso(
                        theme,
                        const AcaoBancoItem(
                          titulo: 'Conta Digital Nous',
                          icone: Icons.account_balance_wallet_outlined,
                          descricao:
                              'Sua conta soberana mostra o saldo real calculado diretamente do livro-caixa imutável (Ledger).',
                          detalhesFuturo:
                              'Quando o Servidor Mãe for ativado com parceiro BaaS, o saldo terá lastro bancário real e rendimento transparente.',
                        ),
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
                                  fontSize: 15,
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
                                  _formatarValor(_saldoCentavos),
                                  style: theme.getTextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.bold,
                                    color: theme.textColor,
                                  ),
                                ),
                          const SizedBox(height: 4),
                          Text(
                            _moedaAtiva == 'BRL'
                                ? 'Saldo calculado pelo Razão Contábil imutável'
                                : 'Carcaça pronta para operação multi-moeda',
                            style: theme.getTextStyle(
                              fontSize: 11.5,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Carrossel horizontal circular de ações rápidas (estilo Nubank)
                    BancoAcoesRapidasWidget(
                      theme: theme,
                      acoes: _acoesRapidas,
                      onTapAcao: (acao) => _abrirDetalheRecurso(theme, acao),
                    ),
                    const SizedBox(height: 12),

                    // Meus cartões (barra compacta igual Nubank)
                    CardHoverNous(
                      theme: theme,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      onTap: () => _abrirDetalheRecurso(
                        theme,
                        const AcaoBancoItem(
                          titulo: 'Meus Cartões',
                          icone: Icons.credit_card_outlined,
                          descricao:
                              'Gerencie cartões físicos e virtuais com bloqueio instantâneo e limite controlado por você.',
                          detalhesFuturo:
                              'Por segurança (PCI-DSS), dados completos de cartão nunca são salvos no SQLite do celular — serão tokenizados pelo parceiro bancário.',
                        ),
                      ),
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
                            size: 18,
                            color: theme.secondaryTextColor,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Card Cartão de Crédito
                    CardHoverNous(
                      theme: theme,
                      padding: const EdgeInsets.all(16),
                      onTap: () => _abrirDetalheRecurso(
                        theme,
                        const AcaoBancoItem(
                          titulo: 'Cartão de Crédito',
                          icone: Icons.credit_score_outlined,
                          descricao:
                              'Acompanhe fatura aberta, limite disponível e histórico de compras em tempo real, sem taxas surpresa.',
                          detalhesFuturo:
                              'Disponível na fase de Banco Digital junto ao Servidor Mãe e parceiro emissor autorizado.',
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Cartão de crédito',
                                style: theme.getTextStyle(
                                  fontSize: 15,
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
                            _formatarValor(0),
                            style: theme.getTextStyle(
                              fontSize: 18,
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
                                : 'Limite disponível: ${DinheiroCentavosHelper.formatarBrl(0)} (aguardando ativação)',
                            style: theme.getTextStyle(
                              fontSize: 11.5,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Card Caixinhas & Empréstimo Solidário
                    Row(
                      children: [
                        Expanded(
                          child: CardHoverNous(
                            theme: theme,
                            padding: const EdgeInsets.all(14),
                            onTap: () => _abrirDetalheRecurso(
                              theme,
                              _acoesRapidas[5],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.savings_outlined,
                                  size: 20,
                                  color: theme.textColor,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Caixinhas',
                                  style: theme.getTextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.bold,
                                    color: theme.textColor,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Organize metas e reservas',
                                  style: theme.getTextStyle(
                                    fontSize: 11,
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
                            onTap: () => _abrirDetalheRecurso(
                              theme,
                              _acoesRapidas[6],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.volunteer_activism_outlined,
                                  size: 20,
                                  color: theme.textColor,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Crédito solidário',
                                  style: theme.getTextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.bold,
                                    color: theme.textColor,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Sem juros abusivos',
                                  style: theme.getTextStyle(
                                    fontSize: 11,
                                    color: theme.secondaryTextColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Extrato / Histórico do Ledger
                    Text(
                      'Movimentações recentes',
                      style: theme.getTextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_extrato.isEmpty)
                      EstadoVazioContainer(
                        theme: theme,
                        mensagem:
                            'Nenhuma movimentação registrada neste ledger ainda.',
                      )
                    else
                      ..._extrato.map((lanc) {
                        final ehCredito = lanc.tipo.ehCredito;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.cardBackgroundColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: theme.borderColor.withValues(alpha: 0.6),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: theme.backgroundColor
                                      .withValues(alpha: 0.6),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  ehCredito
                                      ? Icons.arrow_downward_rounded
                                      : Icons.arrow_upward_rounded,
                                  size: 18,
                                  color: ehCredito
                                      ? theme.textColor
                                      : theme.dangerColor,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      lanc.descricao.isNotEmpty
                                          ? lanc.descricao
                                          : (ehCredito ? 'Entrada' : 'Saída'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.getTextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                        color: theme.textColor,
                                      ),
                                    ),
                                    Text(
                                      '${_formatarData(lanc.criadaEm)}${lanc.sandbox ? ' • Sandbox' : ''}',
                                      style: theme.getTextStyle(
                                        fontSize: 10.5,
                                        color: theme.secondaryTextColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '${ehCredito ? '+' : '-'} ${_formatarValor(lanc.valorCentavos)}',
                                style: theme.getTextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: ehCredito
                                      ? theme.textColor
                                      : theme.dangerColor,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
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
