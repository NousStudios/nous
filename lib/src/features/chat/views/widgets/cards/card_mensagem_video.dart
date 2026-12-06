import 'dart:io';

import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/player_video_nous_widget.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';

/// Card de mensagem de vídeo inline no chat com download automático em rede local.
class CardMensagemVideo extends StatefulWidget {
  final MensagemChat msg;
  final bool enviadaPorMim;
  final AppTheme theme;

  const CardMensagemVideo({
    super.key,
    required this.msg,
    required this.enviadaPorMim,
    required this.theme,
  });

  @override
  State<CardMensagemVideo> createState() => _CardMensagemVideoState();
}

class _CardMensagemVideoState extends State<CardMensagemVideo> {
  static final Set<String> _tentativasDownload = {};

  @override
  void initState() {
    super.initState();
    _verificarDownloadRemoto();
  }

  @override
  void didUpdateWidget(covariant CardMensagemVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.msg.caminhoAnexo != widget.msg.caminhoAnexo) {
      _verificarDownloadRemoto();
    }
  }

  void _verificarDownloadRemoto() {
    final resolvido = ImagemService.resolverCaminhoExistente(
      widget.msg.caminhoAnexo,
    );
    final arquivo = resolvido != null ? File(resolvido) : null;

    if ((arquivo == null || !arquivo.existsSync()) &&
        widget.msg.caminhoAnexo.isNotEmpty &&
        ClienteRedeLocal().conectado &&
        !_tentativasDownload.contains(widget.msg.id)) {
      _tentativasDownload.add(widget.msg.id);
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          final baixado = await ClienteRedeLocal().baixarImagemRemota(
            widget.msg.caminhoAnexo,
          );
          if (baixado.isNotEmpty &&
              baixado != widget.msg.caminhoAnexo &&
              mounted) {
            await ChatService.salvarMensagem(
              widget.msg.copyWith(caminhoAnexo: baixado),
              originadaDaRede: true,
            );
            if (mounted) setState(() {});
          }
        } catch (_) {}
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final resolvido = ImagemService.resolverCaminhoExistente(
      widget.msg.caminhoAnexo,
    );
    final existe = resolvido != null && File(resolvido).existsSync();

    if (!existe) {
      return Container(
        width: 220,
        height: 140,
        decoration: BoxDecoration(
          color: widget.theme.backgroundColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: widget.theme.borderColor.withValues(alpha: 0.5),
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.videocam_off_outlined,
                color: widget.theme.secondaryTextColor,
                size: 32,
              ),
              const SizedBox(height: 6),
              Text(
                'Vídeo indisponível',
                style: widget.theme.getTextStyle(
                  fontSize: 11,
                  color: widget.theme.secondaryTextColor,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 260, maxHeight: 320),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: PlayerVideoNousWidget(
            key: ValueKey('chat_video_${widget.msg.id}_$resolvido'),
            theme: widget.theme,
            caminhoVideo: resolvido,
            aspectRatio: 4 / 5,
            autoPlay: false,
          ),
        ),
      ),
    );
  }
}
