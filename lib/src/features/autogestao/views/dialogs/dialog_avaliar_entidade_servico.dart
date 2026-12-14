import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';

class ResultadoAvaliacaoServico {
  final int nota;
  final String comentario;

  const ResultadoAvaliacaoServico({
    required this.nota,
    required this.comentario,
  });
}

/// Modal reutilizável para avaliar prestadores, cursos ou atendimentos (1 a 5 estrelas).
class DialogAvaliarEntidadeServico extends StatefulWidget {
  final AppTheme theme;
  final String titulo;
  final String subtitulo;

  const DialogAvaliarEntidadeServico({
    super.key,
    required this.theme,
    required this.titulo,
    required this.subtitulo,
  });

  static Future<ResultadoAvaliacaoServico?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required String titulo,
    required String subtitulo,
  }) {
    return showDialog<ResultadoAvaliacaoServico>(
      context: context,
      builder: (_) => DialogAvaliarEntidadeServico(
        theme: theme,
        titulo: titulo,
        subtitulo: subtitulo,
      ),
    );
  }

  @override
  State<DialogAvaliarEntidadeServico> createState() =>
      _DialogAvaliarEntidadeServicoState();
}

class _DialogAvaliarEntidadeServicoState
    extends State<DialogAvaliarEntidadeServico> {
  int _nota = 5;
  final TextEditingController _comentarioCtrl = TextEditingController();

  @override
  void dispose() {
    _comentarioCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    return DialogPadraoNous(
      theme: theme,
      maxWidth: 440,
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
          const SizedBox(height: 6),
          Text(
            widget.subtitulo,
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 12,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: List.generate(5, (index) {
              final valor = index + 1;
              final ativo = valor <= _nota;
              return CardHoverNous(
                theme: theme,
                selecionado: ativo,
                padding: const EdgeInsets.all(8),
                borderRadius: 10,
                onTap: () => setState(() => _nota = valor),
                child: Icon(
                  ativo ? Icons.star_rounded : Icons.star_border_rounded,
                  size: 24,
                  color: theme.textColor,
                ),
              );
            }),
          ),
          const SizedBox(height: 14),
          ThemedTextField(
            theme: theme,
            controller: _comentarioCtrl,
            label: 'Comentário público (opcional)',
            linhas: 3,
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'Cancelar',
                  style: theme.getTextStyle(color: theme.secondaryTextColor),
                ),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: theme.buttonColor,
                  foregroundColor: theme.buttonTextColor,
                  side: BorderSide(color: theme.borderColor),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => Navigator.of(context).pop(
                  ResultadoAvaliacaoServico(
                    nota: _nota,
                    comentario: _comentarioCtrl.text.trim(),
                  ),
                ),
                child: Text(
                  'Enviar Avaliação',
                  style: theme.getTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: theme.buttonTextColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
