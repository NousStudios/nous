import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/chat/models/conversa_chat.dart';

class ItemConversaTile extends StatefulWidget {
  final ConversaChat conversa;
  final bool selecionada;
  final AppTheme theme;
  final Widget avatar;
  final String horaFormatada;
  final VoidCallback onTap;
  final VoidCallback? onAlternarFixar;
  final VoidCallback? onAlternarArquivar;
  final VoidCallback? onAlternarSilenciar;
  final VoidCallback? onAlternarFavorita;
  final VoidCallback? onAtribuirFiltro;
  final VoidCallback? onRenomear;
  final VoidCallback? onExcluir;
  final bool modoSelecao;
  final bool marcadaSelecao;
  final VoidCallback? onAlternarSelecao;
  final VoidCallback? onIniciarModoSelecao;

  const ItemConversaTile({
    super.key,
    required this.conversa,
    required this.selecionada,
    required this.theme,
    required this.avatar,
    required this.horaFormatada,
    required this.onTap,
    this.onAlternarFixar,
    this.onAlternarArquivar,
    this.onAlternarSilenciar,
    this.onAlternarFavorita,
    this.onAtribuirFiltro,
    this.onRenomear,
    this.onExcluir,
    this.modoSelecao = false,
    this.marcadaSelecao = false,
    this.onAlternarSelecao,
    this.onIniciarModoSelecao,
  });

  @override
  State<ItemConversaTile> createState() => _ItemConversaTileState();
}

class _ItemConversaTileState extends State<ItemConversaTile> {
  bool _hovered = false;

  void _mostrarMenuContexto(BuildContext ctx, [Offset? posicao]) {
    final RenderBox? overlay =
        Overlay.of(ctx).context.findRenderObject() as RenderBox?;
    final RenderBox? tileBox = ctx.findRenderObject() as RenderBox?;
    final Offset tileGlobalPos =
        tileBox?.localToGlobal(Offset.zero) ?? Offset.zero;
    final Size tileSize = tileBox?.size ?? const Size(200, 50);

    final targetPos = posicao ??
        Offset(tileGlobalPos.dx + 40, tileGlobalPos.dy + tileSize.height / 2);

    showMenu<String>(
      context: ctx,
      position: RelativeRect.fromRect(
        targetPos & const Size(40, 40),
        Offset.zero & (overlay?.size ?? const Size(800, 600)),
      ),
      color: widget.theme.cardBackgroundColor,
      items: [
        PopupMenuItem(
          value: 'favorita',
          child: Row(
            children: [
              Icon(
                widget.conversa.favorita
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
                size: 16,
                color: widget.theme.textColor,
              ),
              const SizedBox(width: 10),
              Text(
                widget.conversa.favorita
                    ? 'Remover dos favoritos'
                    : 'Favoritar conversa',
                style: widget.theme.getTextStyle(
                  fontSize: 13,
                  color: widget.theme.textColor,
                ),
              ),
            ],
          ),
        ),
        if (widget.onAtribuirFiltro != null)
          PopupMenuItem(
            value: 'filtro',
            child: Row(
              children: [
                Icon(
                  Icons.label_outline_rounded,
                  size: 16,
                  color: widget.theme.textColor,
                ),
                const SizedBox(width: 10),
                Text(
                  'Adicionar a filtro...',
                  style: widget.theme.getTextStyle(
                    fontSize: 13,
                    color: widget.theme.textColor,
                  ),
                ),
              ],
            ),
          ),
        PopupMenuItem(
          value: 'fixar',
          child: Row(
            children: [
              Icon(
                widget.conversa.fixada
                    ? Icons.push_pin_outlined
                    : Icons.push_pin_rounded,
                size: 16,
                color: widget.theme.textColor,
              ),
              const SizedBox(width: 10),
              Text(
                widget.conversa.fixada
                    ? 'Desafixar conversa'
                    : 'Fixar conversa',
                style: widget.theme.getTextStyle(
                  fontSize: 13,
                  color: widget.theme.textColor,
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'silenciar',
          child: Row(
            children: [
              Icon(
                widget.conversa.silenciada
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
                size: 16,
                color: widget.theme.textColor,
              ),
              const SizedBox(width: 10),
              Text(
                widget.conversa.silenciada
                    ? 'Reativar notificações'
                    : 'Silenciar notificações',
                style: widget.theme.getTextStyle(
                  fontSize: 13,
                  color: widget.theme.textColor,
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'arquivar',
          child: Row(
            children: [
              Icon(
                widget.conversa.arquivada
                    ? Icons.unarchive_outlined
                    : Icons.archive_outlined,
                size: 16,
                color: widget.theme.textColor,
              ),
              const SizedBox(width: 10),
              Text(
                widget.conversa.arquivada ? 'Desarquivar' : 'Arquivar conversa',
                style: widget.theme.getTextStyle(
                  fontSize: 13,
                  color: widget.theme.textColor,
                ),
              ),
            ],
          ),
        ),
        if (widget.onIniciarModoSelecao != null && !widget.modoSelecao)
          PopupMenuItem(
            value: 'selecionar',
            child: Row(
              children: [
                Icon(
                  Icons.check_box_outlined,
                  size: 16,
                  color: widget.theme.textColor,
                ),
                const SizedBox(width: 10),
                Text(
                  'Selecionar conversa',
                  style: widget.theme.getTextStyle(
                    fontSize: 13,
                    color: widget.theme.textColor,
                  ),
                ),
              ],
            ),
          ),
        if (widget.onExcluir != null)
          PopupMenuItem(
            value: 'excluir',
            child: Row(
              children: [
                Icon(
                  Icons.delete_outline_rounded,
                  size: 16,
                  color: widget.theme.dangerColor,
                ),
                const SizedBox(width: 10),
                Text(
                  'Apagar conversa',
                  style: widget.theme.getTextStyle(
                    fontSize: 13,
                    color: widget.theme.dangerColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
      ],
    ).then((valor) {
      if (valor == 'renomear') {
        widget.onRenomear?.call();
      } else if (valor == 'favorita') {
        widget.onAlternarFavorita?.call();
      } else if (valor == 'filtro') {
        widget.onAtribuirFiltro?.call();
      } else if (valor == 'fixar') {
        widget.onAlternarFixar?.call();
      } else if (valor == 'silenciar') {
        widget.onAlternarSilenciar?.call();
      } else if (valor == 'arquivar') {
        widget.onAlternarArquivar?.call();
      } else if (valor == 'selecionar') {
        widget.onIniciarModoSelecao?.call();
      } else if (valor == 'excluir') {
        widget.onExcluir?.call();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final selecionada = widget.selecionada;
    final conversa = widget.conversa;

    final corFundo = (widget.modoSelecao && widget.marcadaSelecao)
        ? theme.borderColor.withValues(alpha: 0.25)
        : (selecionada
            ? theme.cardBackgroundColor.withValues(alpha: 0.95)
            : (_hovered
                  ? theme.cardBackgroundColor.withValues(alpha: 0.7)
                  : Colors.transparent));

    final String tituloExibicao;
    if (conversa.titulo.trim().isNotEmpty &&
        conversa.titulo != 'Conversa' &&
        conversa.titulo != 'Nova Conversa' &&
        conversa.titulo != 'Contato' &&
        conversa.titulo != 'Contato Nous') {
      tituloExibicao = conversa.titulo;
    } else if (conversa.subtitulo.trim().isNotEmpty &&
        conversa.subtitulo != 'Conversa' &&
        conversa.subtitulo != 'Contato Nous') {
      tituloExibicao = conversa.subtitulo;
    } else if (conversa.ehGrupo && conversa.nomeGrupo.trim().isNotEmpty) {
      tituloExibicao = conversa.nomeGrupo;
    } else {
      tituloExibicao = 'Contato Nous';
    }

    final String subtituloExibicao;
    final temMensagensReais = conversa.mensagens.isNotEmpty ||
        (conversa.ultimaMensagem.isNotEmpty &&
            conversa.ultimaMensagem != 'Toque para conversar.' &&
            conversa.ultimaMensagem != 'Comandas e mensagens da loja.' &&
            conversa.ultimaMensagem != 'Canal direto da equipe com a loja.' &&
            conversa.ultimaMensagem != 'Canal de atendimento da loja.');

    if (conversa.ehGrupo) {
      if (conversa.nomeGrupo.isNotEmpty &&
          conversa.nomeGrupo != tituloExibicao) {
        subtituloExibicao = temMensagensReais
            ? '${conversa.nomeGrupo} • ${conversa.ultimaMensagem}'
            : conversa.nomeGrupo;
      } else {
        subtituloExibicao = temMensagensReais
            ? conversa.ultimaMensagem
            : (conversa.subtitulo != tituloExibicao &&
                    conversa.subtitulo != 'Conversa' &&
                    conversa.subtitulo != 'Contato Nous'
                ? conversa.subtitulo
                : 'Grupo Nous');
      }
    } else {
      final subValido = conversa.subtitulo.isNotEmpty &&
          conversa.subtitulo != tituloExibicao &&
          conversa.subtitulo != 'Conversa' &&
          conversa.subtitulo != 'Contato Nous' &&
          conversa.subtitulo != 'Contato';

      if (temMensagensReais) {
        if (conversa.temTituloConversa) {
          subtituloExibicao = subValido && conversa.subtitulo.startsWith('@')
              ? '${conversa.subtitulo} • 🏷️ ${conversa.tituloConversa} • ${conversa.ultimaMensagem}'
              : '🏷️ ${conversa.tituloConversa} • ${conversa.ultimaMensagem}';
        } else if (subValido && conversa.subtitulo.startsWith('@')) {
          subtituloExibicao =
              '${conversa.subtitulo} • ${conversa.ultimaMensagem}';
        } else {
          subtituloExibicao = conversa.ultimaMensagem;
        }
      } else if (conversa.temTituloConversa) {
        subtituloExibicao = subValido && conversa.subtitulo.startsWith('@')
            ? '${conversa.subtitulo} • 🏷️ ${conversa.tituloConversa}'
            : '🏷️ ${conversa.tituloConversa}';
      } else if (subValido) {
        subtituloExibicao = conversa.subtitulo;
      } else {
        subtituloExibicao = conversa.ehLoja ? 'Loja Nous' : 'Usuário Nous';
      }
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        onTap: widget.modoSelecao
            ? (widget.onAlternarSelecao ?? widget.onTap)
            : widget.onTap,
        onLongPress: () => widget.modoSelecao
            ? widget.onAlternarSelecao?.call()
            : _mostrarMenuContexto(context),
        onSecondaryTapUp: (details) =>
            _mostrarMenuContexto(context, details.globalPosition),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: corFundo,
            border: Border(
              left: BorderSide(
                color: selecionada
                    ? theme.buttonColor
                    : (_hovered
                          ? theme.buttonColor.withValues(alpha: 0.6)
                          : Colors.transparent),
                width: 4.0,
              ),
              top: BorderSide(
                color: selecionada
                    ? theme.borderColor.withValues(alpha: 0.8)
                    : (_hovered
                          ? theme.borderColor.withValues(alpha: 0.4)
                          : Colors.transparent),
                width: 0.8,
              ),
              bottom: BorderSide(
                color: selecionada
                    ? theme.borderColor.withValues(alpha: 0.8)
                    : (_hovered
                          ? theme.borderColor.withValues(alpha: 0.4)
                          : Colors.transparent),
                width: 0.8,
              ),
              right: BorderSide(
                color: selecionada
                    ? theme.borderColor.withValues(alpha: 0.8)
                    : (_hovered
                          ? theme.borderColor.withValues(alpha: 0.4)
                          : Colors.transparent),
                width: 0.8,
              ),
            ),
          ),
          child: Row(
            children: [
              if (widget.modoSelecao) ...[
                Checkbox(
                  value: widget.marcadaSelecao,
                  onChanged: (_) => widget.onAlternarSelecao?.call(),
                  activeColor: theme.buttonColor,
                  checkColor: theme.buttonTextColor,
                  side: BorderSide(color: theme.borderColor, width: 1.5),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 4),
              ],
              widget.avatar,
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            tituloExibicao,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.getTextStyle(
                              fontSize: 13,
                              fontWeight: selecionada
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                              color: theme.textColor,
                            ),
                          ),
                        ),
                        if (conversa.favorita) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.star_rounded,
                            size: 13,
                            color: theme.textColor.withValues(alpha: 0.8),
                          ),
                        ],
                        if (conversa.fixada) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.push_pin_rounded,
                            size: 13,
                            color: theme.secondaryTextColor.withValues(
                              alpha: 0.85,
                            ),
                          ),
                        ],
                        if (conversa.silenciada) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.notifications_off_outlined,
                            size: 13,
                            color: theme.secondaryTextColor.withValues(
                              alpha: 0.75,
                            ),
                          ),
                        ],
                        const SizedBox(width: 6),
                        Text(
                          widget.horaFormatada,
                          style: theme.getTextStyle(
                            fontSize: 10,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Builder(
                      builder: (context) {
                        bool mostrarChecks = false;
                        String statusCheck = conversa.statusUltimaMensagem;
                        if (conversa.mensagens.isNotEmpty) {
                          final ult = conversa.mensagens.last;
                          mostrarChecks = ult.enviadaPorMim ||
                              conversa.ultimaMensagemEnviadaPorMim;
                          if (ult.statusEnvio == 'pendente') {
                            statusCheck = 'pendente';
                          } else if (ult.lida || ult.statusEnvio == 'lida') {
                            statusCheck = 'lida';
                          } else if (ult.entregue ||
                              ult.statusEnvio == 'entregue') {
                            statusCheck = 'entregue';
                          } else if (statusCheck.isEmpty) {
                            statusCheck = 'enviada';
                          }
                        } else if (temMensagensReais &&
                            conversa.ultimaMensagemEnviadaPorMim) {
                          mostrarChecks = true;
                          if (statusCheck.isEmpty) statusCheck = 'enviada';
                        }

                        return Row(
                          children: [
                            if (mostrarChecks) ...[
                              if (statusCheck == 'pendente')
                                Icon(
                                  Icons.access_time_rounded,
                                  size: 12,
                                  color: theme.secondaryTextColor.withValues(
                                    alpha: 0.8,
                                  ),
                                )
                              else if (statusCheck == 'lida')
                                const Icon(
                                  Icons.done_all,
                                  size: 14,
                                  color: Color(0xFF34B7F1),
                                )
                              else if (statusCheck == 'entregue')
                                Icon(
                                  Icons.done_all,
                                  size: 14,
                                  color: theme.secondaryTextColor.withValues(
                                    alpha: 0.85,
                                  ),
                                )
                              else
                                Icon(
                                  Icons.check,
                                  size: 14,
                                  color: theme.secondaryTextColor.withValues(
                                    alpha: 0.8,
                                  ),
                                ),
                              const SizedBox(width: 4),
                            ],
                            Expanded(
                              child: Text(
                                subtituloExibicao,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.getTextStyle(
                                  fontSize: 11,
                                  color: theme.secondaryTextColor,
                                ),
                              ),
                            ),
                            if (!selecionada && conversa.naoLidasCount > 0) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.dangerColor,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${conversa.naoLidasCount}',
                                  style: theme.getTextStyle(
                                    fontSize: 9,
                                    color: theme.buttonTextColor,
                                    fontWeight: FontWeight.bold,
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
    );
  }
}
