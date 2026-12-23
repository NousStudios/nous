import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/themed_switch.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/banco/views/banco_hub_contas_view.dart';
import 'package:nous/src/features/banco/views/banco_moedas_view.dart';
import 'package:nous/src/features/banco/views/widgets/dialog_confirmacao_previo_banco.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';

/// Configurações completas da Conta Bancária Nous: dados da conta (agência,
/// número, instituição), segurança, notificações, informes e encerramento.
class BancoConfiguracoesContaView extends StatefulWidget {
  const BancoConfiguracoesContaView({super.key});

  @override
  State<BancoConfiguracoesContaView> createState() =>
      _BancoConfiguracoesContaViewState();
}

class _BancoConfiguracoesContaViewState
    extends State<BancoConfiguracoesContaView> {
  bool _notificarMovimentacoes = true;
  bool _exigirBiometria = true;
  bool _iniciarSaldoOculto = false;

  String _numeroContaDeterministico(String cpf) {
    final limpo = cpf.replaceAll(RegExp(r'\D'), '');
    if (limpo.length < 7) return '0001234-5';
    final base = limpo.substring(limpo.length - 7);
    final digito = int.parse(limpo[limpo.length - 1]) % 10;
    return '$base-$digito';
  }

  void _copiar(BuildContext context, AppTheme theme, String label, String valor) {
    Clipboard.setData(ClipboardData(text: valor));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copiado para a área de transferência.'),
      ),
    );
  }

  Future<void> _confirmarExclusaoConta(AppTheme theme) async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        title: Text(
          'Encerrar conta bancária?',
          style: theme.getTextStyle(
            fontWeight: FontWeight.bold,
            color: theme.dangerColor,
          ),
        ),
        content: Text(
          'Ao confirmar o encerramento, seus dados bancários deixam de receber transferências e pagamentos. Seu perfil social e seu CPF no Nous continuam ativos.',
          style: theme.getTextStyle(color: theme.secondaryTextColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancelar',
              style: theme.getTextStyle(color: theme.secondaryTextColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Continuar encerramento',
              style: theme.getTextStyle(
                color: theme.dangerColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmou != true || !mounted) return;
    await DialogConfirmacaoPrevioBanco.exibir(
      context: context,
      theme: theme,
      tituloOperacao: 'Encerramento da conta',
      valorResumo: 'Solicitação registrada para revisão',
      icone: Icons.delete_outline,
      detalhes: const {
        'Saldo restante': 'R\$ 0,00',
        'Faturas abertas': 'Nenhuma',
        'Perfil social Nous': 'Mantido normalmente',
      },
    );
  }

  Widget _linhaDado(
    BuildContext context,
    AppTheme theme,
    String rotulo,
    String valor,
  ) {
    return InkWell(
      onTap: () => _copiar(context, theme, rotulo, valor),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rotulo,
                    style: theme.getTextStyle(
                      fontSize: 11.5,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    valor,
                    style: theme.getTextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.copy_rounded,
              size: 16,
              color: theme.secondaryTextColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _itemMenu(
    AppTheme theme, {
    required IconData icone,
    required String titulo,
    required String subtitulo,
    required VoidCallback onTap,
    bool destrutivo = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CardHoverNous(
        theme: theme,
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Row(
          children: [
            Icon(
              icone,
              size: 21,
              color: destrutivo ? theme.dangerColor : theme.textColor,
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
                      color: destrutivo ? theme.dangerColor : theme.textColor,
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
              color: destrutivo ? theme.dangerColor : theme.secondaryTextColor,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final conta = auth.contaAtual;
    final nome = conta?.nome ?? 'Cidadão Nous';
    final cpf = conta?.cpf ?? auth.cpf;
    final foto = conta?.fotoExibicao ?? '';
    final numeroConta = _numeroContaDeterministico(cpf);

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Configurações da conta',
            showBackButton: true,
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                children: [
                  // Cabeçalho do titular com foto do perfil público
                  Row(
                    children: [
                      ClipOval(
                        child: SizedBox(
                          width: 52,
                          height: 52,
                          child: ImagemService.construirImagem(
                            foto,
                            fit: BoxFit.cover,
                            cacheWidth: 140,
                            fallback: Container(
                              color: theme.cardBackgroundColor,
                              child: Icon(
                                Icons.person_outline_rounded,
                                size: 26,
                                color: theme.textColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              nome,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.getTextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: theme.textColor,
                              ),
                            ),
                            Text(
                              'Agência 0001 • Conta $numeroConta',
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
                  const SizedBox(height: 18),

                  // Dados da conta (copiáveis)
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
                        Text(
                          'Dados da conta',
                          style: theme.getTextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        _linhaDado(context, theme, 'Instituição', 'Nous Pagamentos (000)'),
                        const Divider(height: 1),
                        _linhaDado(context, theme, 'Agência', '0001'),
                        const Divider(height: 1),
                        _linhaDado(context, theme, 'Número da conta', numeroConta),
                        const Divider(height: 1),
                        _linhaDado(context, theme, 'Tipo', 'Conta de pagamento individual'),
                        if (cpf.isNotEmpty) ...[
                          const Divider(height: 1),
                          _linhaDado(context, theme, 'CPF do titular', cpf),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Preferências e segurança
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
                        Text(
                          'Segurança e preferências',
                          style: theme.getTextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Notificar movimentações',
                                style: theme.getTextStyle(
                                  fontSize: 13,
                                  color: theme.textColor,
                                ),
                              ),
                            ),
                            ThemedSwitch(
                              theme: theme,
                              value: _notificarMovimentacoes,
                              onChanged: (v) =>
                                  setState(() => _notificarMovimentacoes = v),
                            ),
                          ],
                        ),
                        const Divider(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Exigir biometria ou PIN para transferir',
                                style: theme.getTextStyle(
                                  fontSize: 13,
                                  color: theme.textColor,
                                ),
                              ),
                            ),
                            ThemedSwitch(
                              theme: theme,
                              value: _exigirBiometria,
                              onChanged: (v) =>
                                  setState(() => _exigirBiometria = v),
                            ),
                          ],
                        ),
                        const Divider(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Iniciar carteira com valores ocultos',
                                style: theme.getTextStyle(
                                  fontSize: 13,
                                  color: theme.textColor,
                                ),
                              ),
                            ),
                            ThemedSwitch(
                              theme: theme,
                              value: _iniciarSaldoOculto,
                              onChanged: (v) =>
                                  setState(() => _iniciarSaldoOculto = v),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  _itemMenu(
                    theme,
                    icone: Icons.account_balance_outlined,
                    titulo: 'Hub de contas e instituições',
                    subtitulo: 'Conecte e gerencie contas de outros bancos',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const BancoHubContasView(),
                      ),
                    ),
                  ),
                  _itemMenu(
                    theme,
                    icone: Icons.currency_exchange_rounded,
                    titulo: 'Moedas da carteira',
                    subtitulo: 'Adicione, remova ou crie moedas comunitárias',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const BancoMoedasView(),
                      ),
                    ),
                  ),
                  _itemMenu(
                    theme,
                    icone: Icons.description_outlined,
                    titulo: 'Informes e documentos',
                    subtitulo: 'Informe de rendimentos, comprovantes e extrato anual',
                    onTap: () => DialogConfirmacaoPrevioBanco.exibir(
                      context: context,
                      theme: theme,
                      tituloOperacao: 'Informes e documentos',
                      valorResumo: 'Exportação anual e mensal',
                      icone: Icons.description_outlined,
                      detalhes: const {
                        'Formato': 'PDF e planilha CSV',
                        'Período': 'Ano fiscal atual e anteriores',
                      },
                    ),
                  ),
                  _itemMenu(
                    theme,
                    icone: Icons.delete_outline,
                    titulo: 'Encerrar conta bancária',
                    subtitulo: 'Encerra apenas a conta de pagamento; seu perfil social permanece',
                    destrutivo: true,
                    onTap: () => _confirmarExclusaoConta(theme),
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
