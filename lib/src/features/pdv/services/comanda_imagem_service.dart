import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/chat/services/chat_media_service.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/views/widgets/comanda_pedido.dart';

/// Resultado da geração de imagem PNG de uma comanda/pedido registrado.
class ImagemComandaGerada {
  final String caminho;
  final int tamanhoBytes;
  final String nomeArquivo;

  const ImagemComandaGerada({
    required this.caminho,
    required this.tamanhoBytes,
    required this.nomeArquivo,
  });
}

/// Renderiza o widget [ComandaPedido] em memória (PNG) e grava no diretório
/// de anexos do chat para compartilhamento imediato.
class ComandaImagemService {
  ComandaImagemService._();

  static Future<ImagemComandaGerada?> gerarImagemComanda({
    required BuildContext context,
    required AppTheme theme,
    required PedidoLoja pedido,
    required ConfiguracoesImpressora config,
    Cliente? cliente,
    double? dividaCliente,
    double largura = 380,
    double pixelRatio = 2.5,
  }) async {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return null;

    final boundaryKey = GlobalKey();
    final completer = Completer<void>();

    final entry = OverlayEntry(
      builder: (_) => Positioned(
        left: -10000,
        top: 0,
        child: IgnorePointer(
          child: Material(
            color: theme.cardBackgroundColor,
            child: SizedBox(
              width: largura,
              child: RepaintBoundary(
                key: boundaryKey,
                child: Container(
                  color: theme.cardBackgroundColor,
                  padding: const EdgeInsets.all(16),
                  child: ComandaPedido(
                    theme: theme,
                    pedido: pedido,
                    largura: largura,
                    configuracoesImpressora: config,
                    rodape: config.rodape,
                    cliente: cliente,
                    camposClienteComanda: config.camposClienteComanda,
                    dividaCliente: dividaCliente,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    overlay.insert(entry);
    try {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!completer.isCompleted) completer.complete();
      });
      await completer.future;
      await WidgetsBinding.instance.endOfFrame;

      final renderObj = boundaryKey.currentContext?.findRenderObject();
      if (renderObj is! RenderRepaintBoundary) return null;

      if (renderObj.debugNeedsPaint) {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        await WidgetsBinding.instance.endOfFrame;
      }

      final ui.Image image = await renderObj.toImage(pixelRatio: pixelRatio);
      final ByteData? byteData = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      image.dispose();
      if (byteData == null) return null;

      final bytes = byteData.buffer.asUint8List();
      final numPedido = pedido.numero.toString().padLeft(4, '0');
      final nomeArquivo = 'pedido_$numPedido.png';
      final caminho = await ChatMediaService.salvarBytesAnexo(
        bytes,
        nomeSugerido: nomeArquivo,
      );
      if (caminho == null) return null;

      final tamanho = await File(caminho).length();
      return ImagemComandaGerada(
        caminho: caminho,
        tamanhoBytes: tamanho,
        nomeArquivo: nomeArquivo,
      );
    } finally {
      entry.remove();
    }
  }
}
