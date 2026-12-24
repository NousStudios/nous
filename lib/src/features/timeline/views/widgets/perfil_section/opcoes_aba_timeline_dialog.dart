import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

/// Diálogos de opções e confirmação de ocultação para abas da timeline do perfil.
class OpcoesAbaTimelineDialog {
  OpcoesAbaTimelineDialog._();

  static Future<String?> mostrarOpcoes(
    BuildContext context, {
    required AppTheme theme,
    required String nomeTimeline,
    required bool suportaGaleria,
    required bool estaEmGaleria,
  }) {
    return showDialog<String>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: theme.cardBackgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: theme.borderColor),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 360,
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  nomeTimeline,
                  textAlign: TextAlign.center,
                  style: theme.getTextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
                const SizedBox(height: 10),
                Divider(color: theme.borderColor.withValues(alpha: 0.4)),
                if (suportaGaleria) ...[
                  ListTile(
                    leading: Icon(
                      estaEmGaleria
                          ? Icons.view_agenda_outlined
                          : Icons.grid_view_rounded,
                      color: theme.textColor,
                    ),
                    title: Text(
                      estaEmGaleria
                          ? 'Exibir em Feed Completo'
                          : 'Exibir em Galeria (3 por linha)',
                      style: theme.getTextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: theme.textColor,
                      ),
                    ),
                    subtitle: Text(
                      estaEmGaleria
                          ? 'Mostra cabeçalho, colaboradores, curtidas e comentários'
                          : 'Grade compacta (3 itens por linha)',
                      style: theme.getTextStyle(
                        fontSize: 11,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                    onTap: () => Navigator.of(ctx).pop('alternar_modo'),
                  ),
                  Divider(color: theme.borderColor.withValues(alpha: 0.25)),
                ],
                ListTile(
                  leading: Icon(
                    Icons.visibility_off_outlined,
                    color: theme.dangerColor,
                  ),
                  title: Text(
                    'Ocultar timeline do perfil',
                    style: theme.getTextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: theme.dangerColor,
                    ),
                  ),
                  onTap: () => Navigator.of(ctx).pop('ocultar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Future<bool?> confirmarOcultar(
    BuildContext context, {
    required AppTheme theme,
    required String nomeTimeline,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        title: Text(
          'Ocultar timeline',
          style: theme.getTextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        content: Text(
          'Deseja ocultar "$nomeTimeline" do seu perfil público? Você pode adicioná-la novamente no "+".',
          style: theme.getTextStyle(
            fontSize: 13,
            color: theme.secondaryTextColor,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Ocultar',
              style: theme.getTextStyle(
                color: theme.dangerColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
