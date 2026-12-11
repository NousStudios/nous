import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/leitor_pdf_nous_widget.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/relatorios/pdf_formatacao_util.dart';
import 'package:nous/src/features/timeline/views/dialogs/dialog_enviar_publicacao_chat.dart';

/// Visualizador interno de documentos PDF no Chat do Nous.
/// Reutiliza [LeitorPdfNousWidget] para renderização multipágina com zoom e
/// adiciona ações rápidas: baixar/salvar, encaminhar pelo chat e abrir fora.
class VisualizadorPdfChatDialog extends StatefulWidget {
  final String caminhoPdf;
  final String nomeArquivo;
  final int tamanhoBytes;
  final AppTheme theme;

  const VisualizadorPdfChatDialog({
    super.key,
    required this.caminhoPdf,
    this.nomeArquivo = '',
    this.tamanhoBytes = 0,
    required this.theme,
  });

  static Future<void> abrir(
    BuildContext context, {
    required String caminho,
    required AppTheme theme,
    String nomeArquivo = '',
    int tamanhoBytes = 0,
  }) async {
    final resolvido =
        ImagemService.resolverCaminhoExistente(caminho) ?? caminho;
    final arquivo = File(resolvido);
    if (!arquivo.existsSync()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Arquivo PDF não encontrado no disco local.'),
        ),
      );
      return;
    }

    final tamanhoReal =
        tamanhoBytes > 0 ? tamanhoBytes : arquivo.lengthSync();
    final nomeFinal =
        nomeArquivo.trim().isNotEmpty ? nomeArquivo : p.basename(resolvido);

    await showDialog<void>(
      context: context,
      builder: (_) => VisualizadorPdfChatDialog(
        caminhoPdf: resolvido,
        nomeArquivo: nomeFinal,
        tamanhoBytes: tamanhoReal,
        theme: theme,
      ),
    );
  }

  @override
  State<VisualizadorPdfChatDialog> createState() =>
      _VisualizadorPdfChatDialogState();
}

class _VisualizadorPdfChatDialogState extends State<VisualizadorPdfChatDialog> {
  bool _salvando = false;

  AppTheme get theme => widget.theme;

  String get _nomeExibicao => widget.nomeArquivo.trim().isNotEmpty
      ? widget.nomeArquivo
      : p.basename(widget.caminhoPdf);

  String _formatarTamanho(int bytes) {
    if (bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _baixarPdf() async {
    if (_salvando) return;
    setState(() => _salvando = true);
    try {
      final arquivo = File(widget.caminhoPdf);
      if (!await arquivo.exists()) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Arquivo PDF não encontrado.')),
        );
        return;
      }
      final bytes = await arquivo.readAsBytes();
      final caminhoSalvo = await PdfFormatacaoUtil.salvarArquivoPdf(
        bytes: bytes,
        nomeSugerido: _nomeExibicao,
      );
      if (!mounted) return;
      if (caminhoSalvo != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF salvo em: $caminhoSalvo')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao salvar PDF: $e')),
      );
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Future<void> _encaminharPdf() async {
    final usuario = context.read<AuthProvider>().contaAtual;
    if (usuario == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Faça login em uma conta Nous para encaminhar.'),
        ),
      );
      return;
    }

    final arquivo = File(widget.caminhoPdf);
    final tamanho = await arquivo.exists() ? await arquivo.length() : 0;
    if (!mounted) return;

    final enviou = await DialogEnviarPublicacaoChat.mostrar(
      context,
      theme: theme,
      remetente: usuario,
      tituloDialogo: 'Encaminhar PDF no Chat',
      exibirBotaoStory: false,
      aoEnviarParaDestino: (destino) async {
        final msg = MensagemChat(
          id: 'msg_${gerarIdUnico()}',
          conversaId: destino.conversaId,
          remetenteId: usuario.cpf,
          remetenteNome: usuario.nomeExibicao,
          remetenteFoto: usuario.fotoExibicao,
          destinatarioId: destino.destinatarioId,
          texto: '',
          tipo: 'arquivo',
          caminhoAnexo: widget.caminhoPdf,
          nomeAnexo: _nomeExibicao,
          tamanhoAnexo: tamanho,
          dataHora: DateTime.now(),
          enviadaPorMim: true,
          lida: true,
        );
        await ChatService.enviarMensagemInstantanea(msg);
      },
    );

    if (!mounted) return;
    if (enviou == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PDF encaminhado no chat!')),
      );
    }
  }

  Future<void> _abrirExterno() async {
    try {
      if (Platform.isWindows) {
        await Process.run('explorer', [widget.caminhoPdf]);
      } else if (Platform.isLinux) {
        await Process.run('xdg-open', [widget.caminhoPdf]);
      } else if (Platform.isMacOS) {
        await Process.run('open', [widget.caminhoPdf]);
      } else {
        await launchUrl(
          Uri.file(widget.caminhoPdf),
          mode: LaunchMode.externalApplication,
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir externamente.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tamanhoTela = MediaQuery.sizeOf(context);
    final subtitulo = _formatarTamanho(widget.tamanhoBytes);

    return Dialog(
      backgroundColor: theme.cardBackgroundColor,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.borderColor),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 880,
          maxHeight: tamanhoTela.height * 0.92,
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 8, 8),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.arrow_back_rounded,
                      color: theme.textColor,
                    ),
                    tooltip: 'Voltar',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _nomeExibicao,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.getTextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        if (subtitulo.isNotEmpty)
                          Text(
                            'PDF • $subtitulo',
                            style: theme.getTextStyle(
                              fontSize: 11.5,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: _salvando
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: theme.textColor,
                            ),
                          )
                        : Icon(
                            Icons.file_download_outlined,
                            color: theme.textColor,
                          ),
                    tooltip: 'Baixar PDF',
                    onPressed: _salvando ? null : _baixarPdf,
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.reply_rounded,
                      color: theme.textColor,
                    ),
                    tooltip: 'Encaminhar PDF',
                    onPressed: _encaminharPdf,
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.open_in_new_rounded,
                      color: theme.secondaryTextColor,
                      size: 20,
                    ),
                    tooltip: 'Abrir em outro aplicativo',
                    onPressed: _abrirExterno,
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: theme.borderColor.withValues(alpha: 0.45)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: LeitorPdfNousWidget(
                  theme: theme,
                  caminhoArquivo: widget.caminhoPdf,
                  nomeArquivo: _nomeExibicao,
                  tamanhoBytes: widget.tamanhoBytes,
                  modoFeedPreview: false,
                  modoFullScreen: true,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
