import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

/// Diálogo centralizado reutilizável para inserir ou editar um comentário/observação
/// (seja a observação abaixo de um item ou o comentário final da comanda).
///
/// Retorna `null` se o usuário cancelar a ação, ou o texto informado (podendo
/// ser vazio caso o usuário opte por pular/limpar).
class DialogComentarioComanda {
  static Future<String?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required String titulo,
    String? subtitulo,
    String valorInicial = '',
    String hintText = 'Digite aqui (opcional)...',
    String textoBotaoSecundario = 'Cancelar',
    String? textoBotaoPular,
    String textoBotaoConfirmar = 'Confirmar',
    Widget Function(String textoAtual)? previewBuilder,
  }) async {
    return showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _DialogComentarioComandaConteudo(
        theme: theme,
        titulo: titulo,
        subtitulo: subtitulo,
        valorInicial: valorInicial,
        hintText: hintText,
        textoBotaoSecundario: textoBotaoSecundario,
        textoBotaoPular: textoBotaoPular,
        textoBotaoConfirmar: textoBotaoConfirmar,
        previewBuilder: previewBuilder,
      ),
    );
  }
}

class _DialogComentarioComandaConteudo extends StatefulWidget {
  final AppTheme theme;
  final String titulo;
  final String? subtitulo;
  final String valorInicial;
  final String hintText;
  final String textoBotaoSecundario;
  final String? textoBotaoPular;
  final String textoBotaoConfirmar;
  final Widget Function(String textoAtual)? previewBuilder;

  const _DialogComentarioComandaConteudo({
    required this.theme,
    required this.titulo,
    required this.subtitulo,
    required this.valorInicial,
    required this.hintText,
    required this.textoBotaoSecundario,
    required this.textoBotaoPular,
    required this.textoBotaoConfirmar,
    required this.previewBuilder,
  });

  @override
  State<_DialogComentarioComandaConteudo> createState() =>
      _DialogComentarioComandaConteudoState();
}

class _DialogComentarioComandaConteudoState
    extends State<_DialogComentarioComandaConteudo> {
  late final TextEditingController _controller;
  ScrollController? _previewScrollController;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.valorInicial);
    if (widget.previewBuilder != null) {
      _previewScrollController = ScrollController();
    }
  }

  @override
  void dispose() {
    _previewScrollController?.dispose();
    _controller.dispose();
    super.dispose();
  }

  Widget _campoTexto() {
    final theme = widget.theme;
    return TextField(
      controller: _controller,
      autofocus: true,
      minLines: 2,
      maxLines: 4,
      cursorColor: theme.textColor,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => Navigator.of(context).pop(_controller.text.trim()),
      style: theme.getTextStyle(
        fontSize: 13,
        color: theme.textColor,
      ),
      decoration: InputDecoration(
        hintText: widget.hintText,
        hintStyle: theme.getTextStyle(
          fontSize: 12,
          color: theme.secondaryTextColor.withValues(alpha: 0.7),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: theme.borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(
            color: theme.borderColor.withValues(alpha: 0.6),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: theme.borderColor),
        ),
      ),
    );
  }

  List<Widget> _botoes() {
    final theme = widget.theme;
    return [
      OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: theme.secondaryTextColor,
          side: BorderSide(
            color: theme.borderColor.withValues(alpha: 0.6),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        onPressed: () => Navigator.of(context).pop(null),
        child: Text(
          widget.textoBotaoSecundario,
          style: theme.getTextStyle(
            fontSize: 12,
            color: theme.secondaryTextColor,
          ),
        ),
      ),
      if (widget.textoBotaoPular != null)
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: theme.textColor,
            side: BorderSide(color: theme.borderColor),
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: () => Navigator.of(context).pop(''),
          child: Text(
            widget.textoBotaoPular!,
            style: theme.getTextStyle(
              fontSize: 12,
              color: theme.textColor,
            ),
          ),
        ),
      ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: theme.buttonColor,
          foregroundColor: theme.buttonTextColor,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
        child: Text(
          widget.textoBotaoConfirmar,
          style: theme.getTextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: theme.buttonTextColor,
          ),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final previewBuilder = widget.previewBuilder;

    if (previewBuilder != null) {
      return Dialog(
        backgroundColor: theme.cardBackgroundColor,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 480,
            maxHeight: MediaQuery.sizeOf(context).height * 0.90,
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.titulo,
                  textAlign: TextAlign.center,
                  style: theme.getTextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
                if (widget.subtitulo != null &&
                    widget.subtitulo!.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    widget.subtitulo!,
                    textAlign: TextAlign.center,
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Flexible(
                  child: Scrollbar(
                    controller: _previewScrollController,
                    thumbVisibility: false,
                    thickness: 0,
                    child: SingleChildScrollView(
                      controller: _previewScrollController,
                      child: Center(
                        child: ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _controller,
                          builder: (_, value, _) => previewBuilder(value.text),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _campoTexto(),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: _botoes(),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return AlertDialog(
      backgroundColor: theme.cardBackgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.borderColor),
      ),
      title: Text(
        widget.titulo,
        textAlign: TextAlign.center,
        style: theme.getTextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: theme.textColor,
        ),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.subtitulo != null &&
                widget.subtitulo!.trim().isNotEmpty) ...[
              Text(
                widget.subtitulo!,
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 12,
                  color: theme.secondaryTextColor,
                ),
              ),
              const SizedBox(height: 12),
            ],
            _campoTexto(),
          ],
        ),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: _botoes(),
    );
  }
}
