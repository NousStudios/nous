import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/core/widgets/themed_switch.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/banco/views/widgets/dialog_confirmacao_previo_banco.dart';

class _ContaExternaItem {
  final String instituicao;
  final String tipo;
  final String permissoes;

  const _ContaExternaItem({
    required this.instituicao,
    required this.tipo,
    required this.permissoes,
  });
}

/// Hub de Contas (Open Finance soberano) onde o usuário poderá conectar,
/// visualizar e gerenciar contas de outras instituições financeiras em um só lugar.
class BancoHubContasView extends StatefulWidget {
  const BancoHubContasView({super.key});

  @override
  State<BancoHubContasView> createState() => _BancoHubContasViewState();
}

class _BancoHubContasViewState extends State<BancoHubContasView> {
  final _buscaCtrl = TextEditingController();
  final List<_ContaExternaItem> _conectadas = [];
  String _termo = '';

  static const _instituicoes = [
    'Nubank',
    'Banco do Brasil',
    'Caixa Econômica Federal',
    'Itaú Unibanco',
    'Bradesco',
    'Santander',
    'Banco Inter',
    'PicPay',
    'Mercado Pago',
    'C6 Bank',
    'Sicoob',
    'Sicredi',
    'Cooperativa local',
  ];

  @override
  void dispose() {
    _buscaCtrl.dispose();
    super.dispose();
  }

  Future<void> _abrirConsentimento(AppTheme theme, String instituicao) async {
    bool verSaldo = true;
    bool verExtrato = true;
    bool verCartoes = false;
    bool iniciarPagamentos = false;

    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) => DialogPadraoNous(
          theme: theme,
          maxWidth: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Conectar $instituicao',
                style: theme.getTextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Você controla exatamente quais dados o Hub Nous pode consultar. É possível revogar o acesso a qualquer momento.',
                style: theme.getTextStyle(
                  fontSize: 12,
                  color: theme.secondaryTextColor,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Consultar saldos',
                      style: theme.getTextStyle(color: theme.textColor)),
                  ThemedSwitch(
                    theme: theme,
                    value: verSaldo,
                    onChanged: (v) => setStateDlg(() => verSaldo = v),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Consultar extratos',
                      style: theme.getTextStyle(color: theme.textColor)),
                  ThemedSwitch(
                    theme: theme,
                    value: verExtrato,
                    onChanged: (v) => setStateDlg(() => verExtrato = v),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Consultar cartões e faturas',
                      style: theme.getTextStyle(color: theme.textColor)),
                  ThemedSwitch(
                    theme: theme,
                    value: verCartoes,
                    onChanged: (v) => setStateDlg(() => verCartoes = v),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Iniciar pagamentos via Pix',
                      style: theme.getTextStyle(color: theme.textColor)),
                  ThemedSwitch(
                    theme: theme,
                    value: iniciarPagamentos,
                    onChanged: (v) => setStateDlg(() => iniciarPagamentos = v),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: Text(
                      'Cancelar',
                      style: theme.getTextStyle(color: theme.secondaryTextColor),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.buttonColor,
                      foregroundColor: theme.buttonTextColor,
                    ),
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: Text(
                      'Autorizar conexão',
                      style: theme.getTextStyle(
                        fontWeight: FontWeight.bold,
                        color: theme.buttonTextColor,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmou != true || !mounted) return;

    final perms = [
      if (verSaldo) 'Saldo',
      if (verExtrato) 'Extrato',
      if (verCartoes) 'Cartões',
      if (iniciarPagamentos) 'Pagamentos',
    ].join(', ');

    await DialogConfirmacaoPrevioBanco.exibir(
      context: context,
      theme: theme,
      tituloOperacao: 'Conexão Open Finance',
      valorResumo: instituicao,
      icone: Icons.hub_outlined,
      detalhes: {
        'Instituição': instituicao,
        'Permissões': perms.isNotEmpty ? perms : 'Nenhuma selecionada',
        'Controle': 'Revogação imediata pelo usuário',
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtradas = _instituicoes
        .where((i) => i.toLowerCase().contains(_termo.trim().toLowerCase()))
        .toList();

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Hub de contas',
            showBackButton: true,
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                children: [
                  Text(
                    'Traga suas contas de outras instituições para acompanhar saldos, extratos e pagamentos em um único lugar, sob seu controle.',
                    style: theme.getTextStyle(
                      fontSize: 13.5,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Instituições conectadas',
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_conectadas.isEmpty)
                    EstadoVazioContainer(
                      theme: theme,
                      mensagem: 'Nenhuma instituição externa conectada ainda.',
                    )
                  else
                    ..._conectadas.map(
                      (c) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: theme.cardBackgroundColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: theme.borderColor),
                        ),
                        child: Text(
                          '${c.instituicao} • ${c.tipo} (${c.permissoes})',
                          style: theme.getTextStyle(color: theme.textColor),
                        ),
                      ),
                    ),
                  const SizedBox(height: 20),
                  Text(
                    'Conectar nova instituição',
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ThemedTextField(
                    theme: theme,
                    controller: _buscaCtrl,
                    label: 'Buscar banco, fintech ou cooperativa',
                    onChanged: (v) => setState(() => _termo = v),
                  ),
                  const SizedBox(height: 10),
                  ...filtradas.map(
                    (inst) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: CardHoverNous(
                        theme: theme,
                        padding: const EdgeInsets.all(14),
                        onTap: () => _abrirConsentimento(theme, inst),
                        child: Row(
                          children: [
                            Icon(
                              Icons.account_balance_outlined,
                              size: 20,
                              color: theme.textColor,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                inst,
                                style: theme.getTextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.add_link_rounded,
                              size: 19,
                              color: theme.secondaryTextColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
