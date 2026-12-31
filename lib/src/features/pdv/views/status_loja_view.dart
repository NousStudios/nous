import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/services/janela_windows_service.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/themed_switch.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/servidor_auto_start_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:nous/src/features/pdv/views/dialogs/dialog_agendamento_funcionamento.dart';
import 'package:nous/src/features/pdv/views/widgets/sincronizacao_rede/tunel_cloudflare_card.dart';
import 'package:nous/src/features/pdv/views/widgets/status_loja/bloco_resumo_operacional_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/status_loja/bloco_trabalhadores_status_widget.dart';

class StatusLojaView extends StatefulWidget {
  final String lojaId;
  final bool lojaOnlineInicial;
  final ValueChanged<bool> aoAlterarOnline;
  final List<MembroLoja> membros;
  final String cpfLogado;
  final bool podeSair;
  final VoidCallback onSair;

  const StatusLojaView({
    super.key,
    required this.lojaId,
    required this.lojaOnlineInicial,
    required this.aoAlterarOnline,
    required this.membros,
    required this.cpfLogado,
    required this.podeSair,
    required this.onSair,
  });

  @override
  State<StatusLojaView> createState() => _StatusLojaViewState();
}

class _StatusLojaViewState extends State<StatusLojaView> {
  late bool _online;

  @override
  void initState() {
    super.initState();
    _online = widget.lojaOnlineInicial;
  }

  void _alternarOnline(bool valor) {
    widget.aoAlterarOnline(valor);
    final lojaAtual = context.read<PdvProvider>().buscarPorId(widget.lojaId);
    setState(() => _online = lojaAtual?.aberta ?? valor);
  }

  BoxDecoration _decoracaoDoBloco(AppTheme theme) => BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
      );

  Widget _tituloDoBloco(AppTheme theme, String texto) {
    return Text(
      texto,
      textAlign: TextAlign.center,
      style: theme.getTextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: theme.textColor,
      ),
    );
  }

  void _confirmarSaida() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final theme = ThemeController.currentTheme.value;
        return AlertDialog(
          backgroundColor: theme.cardBackgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.0),
            side: BorderSide(color: theme.borderColor),
          ),
          title: Text(
            'Sair da loja',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          content: Text(
            'Tem certeza que deseja sair desta loja?',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(fontSize: 14),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                'Cancelar',
                style: theme.getTextStyle(color: theme.secondaryTextColor),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                widget.onSair();
              },
              child: Text(
                'Sair',
                style: theme.getTextStyle(color: theme.dangerColor),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _blocoStatus(BuildContext context, AppTheme theme, Loja? loja) {
    final ehColetiva = widget.lojaId == PdvProvider.idLojaColetivaNous;
    final cpfsAtivos = ehColetiva
        ? context.select<AuthProvider, Set<String>>(
            (a) => a.contasCache
                .map((c) => c.cpf.replaceAll(RegExp(r'\D'), ''))
                .toSet(),
          )
        : const <String>{};
    final listaMembros = loja?.membros ?? widget.membros;
    final totalMembros = ehColetiva && cpfsAtivos.isNotEmpty
        ? listaMembros
            .where(
              (m) => cpfsAtivos.contains(m.cpf.replaceAll(RegExp(r'\D'), '')),
            )
            .length
        : listaMembros.length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _decoracaoDoBloco(theme),
      child: Column(
        children: [
          _tituloDoBloco(
            theme,
            widget.lojaId == PdvProvider.idLojaColetivaNous
                ? 'Usuários Nous'
                : 'Status da Loja',
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.only(left: 20, right: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: theme.borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _online ? 'Online' : 'Offline',
                  style: theme.getTextStyle(
                    fontSize: 14,
                    color: theme.textColor,
                  ),
                ),
                const SizedBox(width: 4),
                ThemedSwitch(
                  theme: theme,
                  value: _online,
                  onChanged: _alternarOnline,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '$totalMembros ${totalMembros == 1 ? 'membro' : 'membros'}',
            style: theme.getTextStyle(fontSize: 13),
          ),
          if (!ehColetiva && loja != null) ...[
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                final pdv = context.read<PdvProvider>();
                final novo = await DialogAgendamentoFuncionamento.mostrar(
                  context,
                  theme: theme,
                  titulo: 'Horário de Funcionamento da Loja',
                  subtitulo:
                      'Configure dias/datas e horários para a loja abrir e fechar automaticamente.',
                  rotuloInicio: 'Abrir às',
                  rotuloFim: 'Fechar às',
                  inicial: loja.agendamento,
                );
                if (novo == null || !mounted) return;
                await pdv.atualizarAgendamentoLoja(widget.lojaId, novo);
                if (mounted && novo.ativo) {
                  setState(() {
                    _online = novo.estaNoPeriodoAtivo(DateTime.now());
                  });
                }
              },
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: theme.backgroundColor.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: loja.agendamento.ativo
                        ? theme.buttonColor
                        : theme.borderColor.withValues(alpha: 0.7),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 18,
                      color: loja.agendamento.ativo
                          ? theme.buttonColor
                          : theme.secondaryTextColor,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Funcionamento Automático',
                            style: theme.getTextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: theme.textColor,
                            ),
                          ),
                          Text(
                            loja.agendamento.ativo
                                ? loja.agendamento.resumoLegivel
                                : 'Desativado (controle manual)',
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
                      size: 18,
                      color: theme.secondaryTextColor,
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Divider(color: theme.borderColor.withValues(alpha: 0.5)),
          const SizedBox(height: 10),
          Text(
            'Servidor da Loja (Wi-Fi Local)',
            style: theme.getTextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 10),
          ListenableBuilder(
            listenable: Listenable.merge([
              ServidorRedeLocal().estaAtivo,
              ServidorRedeLocal().totalConectados,
            ]),
            builder: (context, _) {
              final servidor = ServidorRedeLocal();
              final ativo = servidor.ativo;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: theme.backgroundColor.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: ativo
                            ? Colors.greenAccent.withValues(alpha: 0.5)
                            : theme.borderColor.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          ativo
                              ? Icons.wifi_tethering_rounded
                              : Icons.wifi_tethering_off_rounded,
                          color: ativo
                              ? Colors.greenAccent
                              : theme.secondaryTextColor,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ativo
                                    ? 'Servidor Ligado'
                                    : 'Servidor Desligado',
                                style: theme.getTextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                ativo
                                    ? '${servidor.ipServidor}:${servidor.porta} • ${servidor.totalConectados.value} conectados'
                                    : 'Ligue para operar celulares e outros nós no balcão',
                                style: theme.getTextStyle(
                                  fontSize: 10,
                                  color: ativo
                                      ? Colors.greenAccent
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
                            final lojaAtual = pdv.buscarPorId(widget.lojaId) ??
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
                          },
                        ),
                      ],
                    ),
                  ),
                  if (ativo) ...[
                    const SizedBox(height: 12),
                    TunelCloudflareCard(
                      theme: theme,
                      servidor: servidor,
                      lojaAtiva: servidor.lojaAtiva ?? loja,
                    ),
                  ],
                ],
              );
            },
          ),
          if (widget.podeSair) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.dangerColor,
                  side: BorderSide(color: theme.dangerColor),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _confirmarSaida,
                child: Text(
                  'Sair da loja',
                  style: theme.getTextStyle(
                    fontSize: 13,
                    color: theme.dangerColor,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.f11): () {
          JanelaWindowsService.alternarTelaCheia();
        },
      },
      child: Focus(
        autofocus: true,
        child: ValueListenableBuilder<AppTheme>(
          valueListenable: ThemeController.currentTheme,
          builder: (context, theme, child) {
            final loja = context.select<PdvProvider, Loja?>(
              (p) => p.buscarPorId(widget.lojaId),
            );
            if (loja != null && loja.aberta != _online) {
              _online = loja.aberta;
            }
            final larguraDaTela = MediaQuery.sizeOf(context).width;
            final expandido =
                (loja?.layoutExpandido ?? false) && larguraDaTela > 850;
            final ehLojaColetivaNous =
                widget.lojaId == PdvProvider.idLojaColetivaNous ||
                widget.lojaId == ChatService.idLojaColetivaNous;

            final conteudoColuna1 = ehLojaColetivaNous
                ? const <Widget>[]
                : [
                    BlocoResumoOperacionalWidget(
                      lojaId: widget.lojaId,
                      theme: theme,
                    ),
                    const SizedBox(height: 16),
                    _blocoStatus(context, theme, loja),
                  ];

            final conteudoColuna2 = [
              BlocoTrabalhadoresStatusWidget(
                lojaId: widget.lojaId,
                membrosFallback: widget.membros,
                cpfLogado: widget.cpfLogado,
                theme: theme,
              ),
            ];

            return Scaffold(
              backgroundColor: theme.backgroundColor,
              appBar: CustomAppBar(
                title: ehLojaColetivaNous ? 'Usuários Nous' : 'Status da Loja',
                lojaId: widget.lojaId,
              ),
              body: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: ehLojaColetivaNous
                          ? 700
                          : (expandido ? 1200 : 500),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: ehLojaColetivaNous
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: conteudoColuna2,
                            )
                          : (expandido
                              ? Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      flex: 5,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: conteudoColuna1,
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      flex: 5,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: conteudoColuna2,
                                      ),
                                    ),
                                  ],
                                )
                              : Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    ...conteudoColuna1,
                                    const SizedBox(height: 16),
                                    ...conteudoColuna2,
                                  ],
                                )),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}