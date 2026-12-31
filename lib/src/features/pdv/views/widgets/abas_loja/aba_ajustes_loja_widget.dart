import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/services/bateria_android_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_switch.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/servidor_auto_start_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:nous/src/features/pdv/views/widgets/sincronizacao_rede/tunel_cloudflare_card.dart';
import 'package:nous/src/features/pdv/views/widgets/abas_loja/bloco_pedido_minimo_entrega_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/ajustes_loja/bloco_agendamento_web_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/ajustes_loja/bloco_atalhos_teclado_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/ajustes_loja/bloco_baixa_estoque_venda_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/ajustes_loja/bloco_sons_alertas_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/ajustes_loja/bloco_tabela_frete_km_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/ajustes_loja/bloco_tempo_conclusao_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/seletor_layouts_desktop_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/sincronizacao_rede_dialog.dart';

/// Aba de Ajustes e Configurações Globais da Loja (Layout, Rede Wi-Fi, Atalhos, Sons e Financeiro).
class AbaAjustesLojaWidget extends StatelessWidget {
  final AppTheme theme;
  final String lojaId;
  final bool possoEditarDados;
  final bool expandido;
  final double larguraDaTela;
  final bool tecladoFisicoDetectado;
  final Map<String, String> atalhosTeclado;
  final int tempoConclusaoMinutos;
  final bool perguntarBaixaEstoqueAoVender;
  final Map<String, String> sonsAlertas;
  final List<String> arquivosAudio;
  final Map<String, String> descricoesAnexos;
  final BoxDecoration decoracaoBloco;
  final List<String> acoesAtalhosDisponiveis;
  final List<String> teclasFuncao;
  final String Function(String tecla)? onObterAcaoPorTecla;
  final VoidCallback onAlternarLayout;
  final void Function(String tecla, String? acao) onSalvarAtalho;
  final void Function(int minutos) onSalvarTempoConclusao;
  final ValueChanged<bool> onSalvarPerguntarBaixaEstoqueAoVender;
  final void Function(String chave, String valor) onSalvarSomAlerta;
  final void Function(BuildContext context, AppTheme theme)
      onConfirmarResetTransacoes;

  const AbaAjustesLojaWidget({
    super.key,
    required this.theme,
    required this.lojaId,
    required this.possoEditarDados,
    required this.expandido,
    required this.larguraDaTela,
    required this.tecladoFisicoDetectado,
    required this.atalhosTeclado,
    required this.tempoConclusaoMinutos,
    this.perguntarBaixaEstoqueAoVender = true,
    required this.sonsAlertas,
    required this.arquivosAudio,
    required this.descricoesAnexos,
    required this.decoracaoBloco,
    required this.acoesAtalhosDisponiveis,
    required this.teclasFuncao,
    this.onObterAcaoPorTecla,
    required this.onAlternarLayout,
    required this.onSalvarAtalho,
    required this.onSalvarTempoConclusao,
    required this.onSalvarPerguntarBaixaEstoqueAoVender,
    required this.onSalvarSomAlerta,
    required this.onConfirmarResetTransacoes,
  });

  void _abrirSincronizacaoRede(BuildContext context) {
    final pdv = context.read<PdvProvider>();
    final lojaAtual = pdv.buscarPorId(lojaId);
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => SincronizacaoRedeDialog(
        theme: theme,
        loja: lojaAtual,
      ),
    );
  }

  Widget _buildContainerModoLayout(
    BuildContext context,
    AppTheme theme,
    bool podeEditar,
  ) {
    return SeletorLayoutsDesktopWidget(
      theme: theme,
      podeEditar: podeEditar,
      layoutExpandido: expandido,
      tipoLayoutSelecionado: 'classico',
      onAlternarLayout: onAlternarLayout,
      onSelecionarTipo: (_) {},
    );
  }

  Widget _buildContainerFinanceiro(
    BuildContext context,
    AppTheme theme,
    bool podeResetar,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: decoracaoBloco,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.account_balance_wallet_outlined,
                  color: theme.buttonColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  'Financeiro do Perfil',
                  style: theme.getTextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              'Gerencie ajustes financeiros, histórico contábil e operações do perfil profissional.',
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Opacity(
            opacity: podeResetar ? 1.0 : 0.5,
            child: Tooltip(
              message: podeResetar
                  ? 'Limpa histórico de vendas, caixas e pagamentos da loja'
                  : 'Apenas Dono, Sócios ou usuários com permissão podem resetar transações',
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.dangerColor,
                  side: BorderSide(
                    color: theme.dangerColor.withValues(alpha: 0.6),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: podeResetar
                    ? () => onConfirmarResetTransacoes(context, theme)
                    : null,
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: const Text(
                  'Resetar registros de transações da loja',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContainerSincronizacaoRede(
    BuildContext context,
    AppTheme theme,
  ) {
    final servidor = ServidorRedeLocal();
    final cliente = ClienteRedeLocal();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: decoracaoBloco,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.wifi_rounded, size: 20, color: theme.buttonColor),
                const SizedBox(width: 8),
                Text(
                  'Sincronização em Rede',
                  style: theme.getTextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              'Conecte computadores e celulares no mesmo Wi-Fi para operar a mesma loja em tempo real sem internet.',
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ),
            ),
          ),
          const SizedBox(height: 14),
          StatefulBuilder(
            builder: (context, setSubstate) {
              final ativo = servidor.ativo;
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: theme.backgroundColor.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: theme.borderColor.withValues(alpha: 0.5),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.dns_rounded,
                          size: 18,
                          color: ativo ? theme.textColor : theme.secondaryTextColor,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Computador Central (Balcão)',
                                style: theme.getTextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                              Text(
                                ativo
                                    ? 'Servidor ativo na porta ${servidor.porta}'
                                    : 'Desativado nesta máquina',
                                style: theme.getTextStyle(
                                  fontSize: 11,
                                  color: ativo
                                      ? theme.textColor
                                      : theme.secondaryTextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        ThemedSwitch(
                          theme: theme,
                          value: ativo,
                          onChanged: (ligar) async {
                            final pdv = context.read<PdvProvider>();
                            final auth = context.read<AuthProvider>();
                            final lojaAtual = pdv.buscarPorId(lojaId) ??
                                (pdv.lojas.isNotEmpty ? pdv.lojas.first : null);
                            if (ligar) {
                              if (lojaAtual != null) {
                                final ok = await servidor.iniciar(
                                  loja: lojaAtual,
                                  pdv: pdv,
                                  auth: auth,
                                );
                                if (ok) {
                                  await ServidorAutoStartService
                                      .registrarServidorLocal(
                                    ativo: true,
                                    lojaId: lojaAtual.id,
                                  );
                                }
                              }
                            } else {
                              await ServidorAutoStartService
                                  .registrarServidorLocal(ativo: false);
                              await servidor.parar();
                            }
                            setSubstate(() {});
                          },
                        ),
                      ],
                    ),
                    if (ativo) ...[
                      const SizedBox(height: 12),
                      TunelCloudflareCard(
                        theme: theme,
                        servidor: servidor,
                        lojaAtiva: servidor.lojaAtiva ??
                            context.read<PdvProvider>().buscarPorId(lojaId),
                      ),
                    ],
                    if (cliente.conectado) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: theme.backgroundColor.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: theme.borderColor.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.link_rounded,
                              size: 14,
                              color: theme.textColor,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Conectado ao Balcão: ${cliente.enderecoServidor}',
                              style: theme.getTextStyle(
                                fontSize: 11,
                                color: theme.textColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
          if (Platform.isAndroid) ...[
            const SizedBox(height: 10),
            FutureBuilder<bool>(
              future: BateriaAndroidService.estaIgnorandoOtimizacao(),
              builder: (context, snap) {
                final semRestricao = snap.data == true;
                return OutlinedButton.icon(
                  icon: Icon(
                    semRestricao
                        ? Icons.battery_saver_rounded
                        : Icons.battery_alert_rounded,
                    size: 16,
                    color: semRestricao ? theme.textColor : theme.dangerColor,
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.textColor,
                    side: BorderSide(color: theme.borderColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: semRestricao
                      ? null
                      : () async {
                          await BateriaAndroidService.solicitarIgnorarOtimizacao();
                        },
                  label: Text(
                    semRestricao
                        ? 'Rede ativa em segundo plano (bateria sem restrição)'
                        : 'Manter Wi-Fi ativo em segundo plano (liberar bateria)',
                    textAlign: TextAlign.center,
                    style: theme.getTextStyle(
                      fontSize: 11.5,
                      color: semRestricao
                          ? theme.secondaryTextColor
                          : theme.textColor,
                    ),
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 14),
          Center(
            child: OutlinedButton.icon(
              onPressed: () => _abrirSincronizacaoRede(context),
              icon: Icon(
                Icons.settings_ethernet_rounded,
                size: 16,
                color: theme.textColor,
              ),
              label: Text(
                'Gerenciar Conexões Wi-Fi',
                style: theme.getTextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.textColor,
                side: BorderSide(color: theme.borderColor),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pdv = context.watch<PdvProvider>();
    final avisoSomenteLeitura = !possoEditarDados
        ? Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: theme.cardBackgroundColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: theme.borderColor.withValues(alpha: 0.6),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 20,
                  color: theme.secondaryTextColor,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Modo somente leitura: você pode visualizar as configurações da loja, mas apenas Donos e Sócios podem alterar comandos, tempo de conclusão e alertas.',
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ),
              ],
            ),
          )
        : null;

    final lojaAtual = pdv.buscarPorId(lojaId);
    final bool ehEducacao = lojaAtual?.ehEducacao ?? false;
    final possoResetar = !ehEducacao && pdv.possoResetarTransacoes(lojaId);
    final bool ehMobile = Platform.isAndroid || Platform.isIOS;
    final bool podeMostrarComandos =
        !ehEducacao && ((!ehMobile) || tecladoFisicoDetectado);
    final bool podeMostrarModoLayout = (!ehMobile) || tecladoFisicoDetectado;

    final blocoAtalhos = BlocoAtalhosTecladoWidget(
      theme: theme,
      decoracaoBloco: decoracaoBloco,
      teclasFuncao: teclasFuncao,
      acoesAtalhosDisponiveis: acoesAtalhosDisponiveis,
      podeEditar: possoEditarDados,
      onObterAcaoPorTecla: onObterAcaoPorTecla,
      onSalvarAtalho: onSalvarAtalho,
    );

    final blocoBaixaEstoque = BlocoBaixaEstoqueVendaWidget(
      theme: theme,
      decoracaoBloco: decoracaoBloco,
      podeEditar: possoEditarDados,
      perguntarBaixaEstoqueAoVender: perguntarBaixaEstoqueAoVender,
      onAlterarPerguntarBaixaEstoque: onSalvarPerguntarBaixaEstoqueAoVender,
    );

    final blocoTempo = BlocoTempoConclusaoWidget(
      theme: theme,
      decoracaoBloco: decoracaoBloco,
      podeEditar: possoEditarDados,
      tempoConclusaoMinutos: tempoConclusaoMinutos,
      onSalvarTempoConclusao: onSalvarTempoConclusao,
    );

    final lojaObs = context.watch<PdvProvider>().buscarPorId(lojaId);
    final blocoAgendamentoWeb = BlocoAgendamentoWebWidget(
      theme: theme,
      decoracaoBloco: decoracaoBloco,
      podeEditar: possoEditarDados,
      permitirAgendamentoWeb: lojaObs?.permitirAgendamentoWeb ?? false,
      onAlterar: (v) =>
          context.read<PdvProvider>().atualizarPermitirAgendamentoWeb(lojaId, v),
    );
    final blocoTabelaFreteKm = BlocoTabelaFreteKmWidget(
      theme: theme,
      decoracaoBloco: decoracaoBloco,
      podeEditar: possoEditarDados,
      faixas: lojaObs?.faixasFreteKm ?? const [],
      onSalvarFaixas: (faixas) =>
          context.read<PdvProvider>().atualizarFaixasFreteKm(lojaId, faixas),
    );
    final blocoPedidoMinimo = BlocoPedidoMinimoEntregaWidget(
      theme: theme,
      decoracaoBloco: decoracaoBloco,
      podeEditar: possoEditarDados,
      pedidoMinimoEntrega: lojaObs?.pedidoMinimoEntrega ?? 0.0,
      onSalvar: (valor) => context
          .read<PdvProvider>()
          .atualizarPedidoMinimoEntrega(lojaId, valor),
    );

    final blocoSons = BlocoSonsAlertasWidget(
      theme: theme,
      decoracaoBloco: decoracaoBloco,
      podeEditar: possoEditarDados,
      sonsAlertas: sonsAlertas,
      arquivosAudio: arquivosAudio,
      descricoesAnexos: descricoesAnexos,
      onSalvarSomAlerta: onSalvarSomAlerta,
    );

    if (expandido && larguraDaTela > 850) {
      return Column(
        children: [
          ?avisoSomenteLeitura,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    _buildContainerSincronizacaoRede(context, theme),
                    if (podeMostrarModoLayout) ...[
                      const SizedBox(height: 16),
                      _buildContainerModoLayout(
                        context,
                        theme,
                        possoEditarDados,
                      ),
                    ],
                    if (podeMostrarComandos) ...[
                      const SizedBox(height: 16),
                      blocoAtalhos,
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    if (!ehEducacao) ...[
                      blocoBaixaEstoque,
                      const SizedBox(height: 16),
                      blocoTabelaFreteKm,
                      const SizedBox(height: 16),
                      blocoPedidoMinimo,
                      const SizedBox(height: 16),
                      blocoAgendamentoWeb,
                      const SizedBox(height: 16),
                      blocoTempo,
                      const SizedBox(height: 16),
                    ],
                    blocoSons,
                    if (!ehEducacao) ...[
                      const SizedBox(height: 16),
                      _buildContainerFinanceiro(context, theme, possoResetar),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Column(
      children: [
        ?avisoSomenteLeitura,
        _buildContainerSincronizacaoRede(context, theme),
        if (podeMostrarModoLayout) ...[
          const SizedBox(height: 16),
          _buildContainerModoLayout(context, theme, possoEditarDados),
        ],
        if (podeMostrarComandos) ...[
          const SizedBox(height: 16),
          blocoAtalhos,
        ],
        if (!ehEducacao) ...[
          const SizedBox(height: 16),
          blocoBaixaEstoque,
          const SizedBox(height: 16),
          blocoTabelaFreteKm,
          const SizedBox(height: 16),
          blocoPedidoMinimo,
          const SizedBox(height: 16),
          blocoAgendamentoWeb,
          const SizedBox(height: 16),
          blocoTempo,
        ],
        const SizedBox(height: 16),
        blocoSons,
        if (!ehEducacao) ...[
          const SizedBox(height: 16),
          _buildContainerFinanceiro(context, theme, possoResetar),
        ],
      ],
    );
  }
}
