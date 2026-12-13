import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/chat/controllers/helpers/mensageria_solicitacoes_helper.dart';
import 'package:nous/src/features/chat/models/chamada_sessao.dart';
import 'package:nous/src/features/chat/models/conversa_chat.dart';
import 'package:nous/src/features/chat/services/chamada_webrtc_service.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/chat/services/resolvedor_foto_chat.dart';
import 'package:nous/src/features/chat/views/chamada_ativa_view.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Cabeçalho da conversa ativa com visualização do contato, status,
/// chamadas WebRTC de vídeo/voz e ações rápidas.
class CabecalhoConversaAtivaWidget extends StatelessWidget {
  final ConversaChat conversa;
  final AppTheme theme;
  final bool desktop;
  final VoidCallback onVoltarMobile;
  final void Function(ConversaChat) onAbrirDetalhes;
  final VoidCallback onAlternarPesquisa;
  final bool pesquisaAtiva;
  final int quantidadeSelecionadas;
  final bool podeEditarSelecionada;
  final VoidCallback? onLimparSelecao;
  final VoidCallback? onResponderSelecionada;
  final VoidCallback? onEditarSelecionada;
  final VoidCallback? onCopiarSelecionada;
  final VoidCallback? onEncaminharSelecionada;
  final VoidCallback? onExcluirSelecionada;

  const CabecalhoConversaAtivaWidget({
    super.key,
    required this.conversa,
    required this.theme,
    required this.desktop,
    required this.onVoltarMobile,
    required this.onAbrirDetalhes,
    required this.onAlternarPesquisa,
    this.pesquisaAtiva = false,
    this.quantidadeSelecionadas = 0,
    this.podeEditarSelecionada = false,
    this.onLimparSelecao,
    this.onResponderSelecionada,
    this.onEditarSelecionada,
    this.onCopiarSelecionada,
    this.onEncaminharSelecionada,
    this.onExcluirSelecionada,
  });

  void _iniciarChamada(BuildContext context, ConversaChat conversa, TipoChamada tipo) async {
    final auth = context.read<AuthProvider>();
    final meuCpf = auth.cpf.replaceAll(RegExp(r'\D'), '');
    final meuNome = auth.contaAtual?.nomeExibicao.isNotEmpty == true
        ? auth.contaAtual!.nomeExibicao
        : (auth.contaAtual?.nome.isNotEmpty == true
            ? auth.contaAtual!.nome
            : 'Usuário Nous');
    final minhaFoto = auth.contaAtual?.foto ?? '';

    String destId = '';
    String destNome = conversa.titulo;
    String destFoto = conversa.foto;
    final participantes = <String>{...conversa.participantesIds};

    if (conversa.ehGrupo) {
      destId = conversa.id;
    } else if (conversa.ehLoja) {
      final pdv = context.read<PdvProvider?>();
      final idLoja = PdvProvider.normalizarIdLoja(
        conversa.lojaId != null && conversa.lojaId!.isNotEmpty
            ? conversa.lojaId!
            : conversa.identificador,
      );
      destId = idLoja;
      final loja = pdv?.buscarPorId(idLoja) ??
          (ClienteRedeLocal().lojaSincronizada?.id == idLoja
              ? ClienteRedeLocal().lojaSincronizada
              : null);
      if (loja != null) {
        final cpfDono = ChatService.normalizarCpf(loja.cpfDonoOriginal);
        if (cpfDono.length == 11) participantes.add(cpfDono);
        for (final m in loja.membros) {
          final cM = ChatService.normalizarCpf(m.cpf);
          if (cM.length == 11) participantes.add(cM);
        }
      }
    } else {
      destId = conversa.identificador.replaceAll(RegExp(r'\D'), '');
      if (destId.isEmpty) {
        destId = ChatService.extrairOutroCpf(conversa.id, meuCpf);
      }
    }

    final sessao = await ChamadaWebRtcService.instancia.iniciarChamada(
      conversaId: conversa.id,
      tipo: tipo,
      meuCpf: meuCpf,
      meuNome: meuNome,
      minhaFoto: minhaFoto,
      destinatarioId: destId,
      destinatarioNome: destNome,
      destinatarioFoto: destFoto,
      ehGrupo: conversa.ehGrupo,
      participantesIds: participantes.toList(),
    );

    if (sessao != null && context.mounted) {
      ChamadaAtivaView.abrir(context, sessao);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tituloTexto = conversa.ehGrupo
        ? (conversa.nomeGrupo.isNotEmpty ? conversa.nomeGrupo : conversa.titulo)
        : (conversa.titulo.isNotEmpty &&
                conversa.titulo != 'Conversa' &&
                conversa.titulo != 'Nova Conversa' &&
                conversa.titulo != 'Contato' &&
                conversa.titulo != 'Contato Nous'
            ? conversa.titulo
            : (conversa.subtitulo.isNotEmpty &&
                    conversa.subtitulo != 'Conversa' &&
                    conversa.subtitulo != 'Contato Nous'
                ? conversa.subtitulo
                : 'Contato Nous'));

    final subtituloTexto = conversa.ehGrupo
        ? 'Grupo • ${conversa.participantesIds.length} participantes'
        : (conversa.subtitulo.isNotEmpty &&
                conversa.subtitulo != conversa.titulo &&
                conversa.subtitulo != 'Conversa' &&
                conversa.subtitulo != 'Contato Nous'
            ? conversa.subtitulo
            : (conversa.ehLoja ? 'Loja Nous' : 'Usuário Nous'));

    final paddingBotao = desktop
        ? const EdgeInsets.all(6)
        : const EdgeInsets.symmetric(horizontal: 2, vertical: 4);

    final espacamentoEntreBotoes = desktop ? const SizedBox(width: 3) : const SizedBox(width: 1);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        border: Border(
          bottom: BorderSide(
            color: theme.borderColor.withValues(alpha: 0.5),
          ),
        ),
      ),
      child: quantidadeSelecionadas > 0
          ? Row(
              children: [
                IconButton(
                  icon: Icon(
                    Icons.arrow_back_rounded,
                    size: 20,
                    color: theme.textColor,
                  ),
                  tooltip: 'Cancelar seleção',
                  onPressed: onLimparSelecao,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    quantidadeSelecionadas == 1
                        ? '1 selecionada'
                        : '$quantidadeSelecionadas selecionadas',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.getTextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                ),
                if (quantidadeSelecionadas == 1 && onResponderSelecionada != null)
                  IconButton(
                    icon: Icon(
                      Icons.reply_rounded,
                      size: 20,
                      color: theme.textColor,
                    ),
                    tooltip: 'Responder',
                    onPressed: onResponderSelecionada,
                  ),
                if (quantidadeSelecionadas == 1 &&
                    podeEditarSelecionada &&
                    onEditarSelecionada != null)
                  IconButton(
                    icon: Icon(
                      Icons.edit_outlined,
                      size: 20,
                      color: theme.textColor,
                    ),
                    tooltip: 'Editar',
                    onPressed: onEditarSelecionada,
                  ),
                if (onCopiarSelecionada != null)
                  IconButton(
                    icon: Icon(
                      Icons.copy_rounded,
                      size: 19,
                      color: theme.textColor,
                    ),
                    tooltip: 'Copiar',
                    onPressed: onCopiarSelecionada,
                  ),
                if (onEncaminharSelecionada != null)
                  IconButton(
                    icon: Icon(
                      Icons.forward_rounded,
                      size: 20,
                      color: theme.textColor,
                    ),
                    tooltip: 'Encaminhar',
                    onPressed: onEncaminharSelecionada,
                  ),
                if (onExcluirSelecionada != null)
                  IconButton(
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: theme.dangerColor,
                    ),
                    tooltip: 'Excluir',
                    onPressed: onExcluirSelecionada,
                  ),
              ],
            )
          : Row(
        children: [
          if (!desktop)
            IconButton(
              icon: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 18,
                color: theme.textColor,
              ),
              tooltip: 'Voltar',
              padding: const EdgeInsets.all(6),
              constraints: const BoxConstraints(),
              visualDensity: VisualDensity.compact,
              onPressed: onVoltarMobile,
            ),
          if (!desktop) const SizedBox(width: 2),

          // Bloco do Contato (Avatar + Nome e Status/Username) com toque para abrir detalhes
          Expanded(
            child: InkWell(
              onTap: () => onAbrirDetalhes(conversa),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 3,
                ),
                child: Row(
                  children: [
                    ResolvedorFotoChat.instancia.buildAvatar(
                      context,
                      theme: theme,
                      conversa: conversa,
                      raio: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tituloTexto,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.getTextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          ListenableBuilder(
                            listenable: Listenable.merge([
                              ServidorRedeLocal().terminaisConectados,
                              ClienteRedeLocal().presencasAtivas,
                              ClienteRedeLocal().estaConectado,
                            ]),
                            builder: (context, _) {
                              final servidor = ServidorRedeLocal();
                              final cliente = ClienteRedeLocal();
                              final auth = context.read<AuthProvider>();
                              final meuCpf =
                                  ChatService.normalizarCpf(auth.cpf);

                              List<TerminalConectadoInfo> presencas;
                              if (servidor.ativo) {
                                presencas = servidor.obterTodasPresencas();
                              } else {
                                presencas = cliente.presencasAtivas.value;
                              }

                              bool estaOnline = false;
                              String rotuloPresenca = 'Ausente';

                              if (conversa.ehGrupo) {
                                final cpfsOnline = presencas
                                    .map((p) =>
                                        ChatService.normalizarCpf(p.cpf ?? ''))
                                    .toSet();
                                final outrosMembrosOnline = conversa
                                    .participantesIds
                                    .map((id) => ChatService.normalizarCpf(id))
                                    .where((cpf) =>
                                        cpf.isNotEmpty &&
                                        cpf != meuCpf &&
                                        cpfsOnline.contains(cpf))
                                    .length;
                                estaOnline = outrosMembrosOnline > 0;
                                rotuloPresenca = estaOnline
                                    ? '$outrosMembrosOnline online'
                                    : 'Ausente';
                              } else if (conversa.ehLoja) {
                                final pdv = context.read<PdvProvider>();
                                final idBase = (conversa.lojaId != null &&
                                        conversa.lojaId!.isNotEmpty)
                                    ? conversa.lojaId!
                                    : conversa.identificador;
                                final lojaIdAlvo = idBase.startsWith('loja_')
                                    ? idBase.substring(5)
                                    : idBase;
                                final lojaObjeto = pdv.buscarPorId(lojaIdAlvo) ??
                                    pdv.buscarPorId('loja_$lojaIdAlvo');
                                final lojaAberta = lojaObjeto?.aberta ?? false;

                                if (!lojaAberta) {
                                  estaOnline = false;
                                  rotuloPresenca = 'Fechada';
                                } else {
                                  final cpfsEquipe = (lojaObjeto?.membros ?? [])
                                      .map((m) => ChatService.normalizarCpf(m.cpf))
                                      .where((c) => c.isNotEmpty)
                                      .toSet();

                                  final cpfsOnline = presencas
                                      .map((p) => ChatService.normalizarCpf(p.cpf ?? ''))
                                      .where((c) => c.isNotEmpty)
                                      .toSet();

                                  final algumMembroOnline = cpfsEquipe.any(
                                    (cpfMembro) =>
                                        cpfsOnline.contains(cpfMembro) ||
                                        cpfMembro == meuCpf,
                                  );

                                  estaOnline = algumMembroOnline ||
                                      (servidor.ativo &&
                                          lojaObjeto?.cpfDonoOriginal == meuCpf);
                                  rotuloPresenca =
                                      estaOnline ? 'Online' : 'Ausente';
                                }
                              } else {
                                String contatoCpf = conversa.identificador
                                    .replaceAll(RegExp(r'\D'), '');
                                if (contatoCpf.isEmpty) {
                                  contatoCpf = ChatService.extrairOutroCpf(
                                    conversa.id,
                                    meuCpf,
                                  );
                                }
                                contatoCpf =
                                    ChatService.normalizarCpf(contatoCpf);

                                if (contatoCpf.isNotEmpty) {
                                  estaOnline = presencas.any(
                                    (p) =>
                                        ChatService.normalizarCpf(
                                            p.cpf ?? '') ==
                                        contatoCpf,
                                  );
                                }
                                rotuloPresenca =
                                    estaOnline ? 'Online' : 'Ausente';
                              }

                              final temSubtituloCustom =
                                  subtituloTexto.isNotEmpty &&
                                      subtituloTexto != 'Usuário Nous' &&
                                      subtituloTexto != 'Loja Nous' &&
                                      subtituloTexto != 'Contato Nous';

                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: estaOnline
                                          ? const Color(0xFF4CAF50)
                                          : theme.textColor
                                              .withValues(alpha: 0.35),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    rotuloPresenca,
                                    style: theme.getTextStyle(
                                      fontSize: 11,
                                      fontWeight: estaOnline
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                      color: estaOnline
                                          ? const Color(0xFF4CAF50)
                                          : theme.secondaryTextColor,
                                    ),
                                  ),
                                  if (temSubtituloCustom) ...[
                                    const SizedBox(width: 4),
                                    Text(
                                      '•',
                                      style: theme.getTextStyle(
                                        fontSize: 11,
                                        color: theme.secondaryTextColor,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        subtituloTexto,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.getTextStyle(
                                          fontSize: 11,
                                          color: theme.secondaryTextColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Botões de Ação do Lado Direito (Ligações de vídeo/voz e renomear)
          // Nota: os 3 pontos foram removidos conforme solicitação do usuário,
          // pois o toque direto no contato/avatar já abre os detalhes completos.
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!conversa.id.startsWith('loja_nous_coletiva_') &&
                  conversa.id != PdvProvider.idLojaColetivaNous &&
                  !(conversa.ehLoja &&
                      conversa.lojaId ==
                          PdvProvider.idLojaColetivaNous) &&
                  !MensageriaSolicitacoesHelper.ehSolicitacao(
                    conversa: conversa,
                    modoLoja: conversa.ehLoja,
                    meuCpf: context.read<AuthProvider>().cpf,
                    contaLogada: context.read<AuthProvider>().contaAtual,
                  )) ...[
                IconButton(
                  icon: Icon(
                    Icons.videocam_rounded,
                    size: 20,
                    color: theme.textColor,
                  ),
                  tooltip: 'Chamada de Vídeo',
                  padding: paddingBotao,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  visualDensity: VisualDensity.compact,
                  onPressed: () =>
                      _iniciarChamada(context, conversa, TipoChamada.video),
                ),
                espacamentoEntreBotoes,
                IconButton(
                  icon: Icon(
                    Icons.call_rounded,
                    size: 18,
                    color: theme.textColor,
                  ),
                  tooltip: 'Chamada de Voz',
                  padding: paddingBotao,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  visualDensity: VisualDensity.compact,
                  onPressed: () =>
                      _iniciarChamada(context, conversa, TipoChamada.voz),
                ),
                espacamentoEntreBotoes,
              ],
              IconButton(
                icon: Icon(
                  pesquisaAtiva ? Icons.close_rounded : Icons.search_rounded,
                  size: 19,
                  color: pesquisaAtiva ? theme.buttonColor : theme.textColor,
                ),
                tooltip: 'Pesquisar na conversa',
                padding: paddingBotao,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                visualDensity: VisualDensity.compact,
                onPressed: onAlternarPesquisa,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
