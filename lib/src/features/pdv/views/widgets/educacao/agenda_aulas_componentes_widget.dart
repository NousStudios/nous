import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';

/// Card compacto de um evento da agenda de aulas.
class CardEventoAgendaCompacto extends StatelessWidget {
  final AppTheme theme;
  final CursoAutogerido curso;
  final EventoCalendarioCurso ev;
  final String rotuloTipo;
  final VoidCallback onTap;

  const CardEventoAgendaCompacto({
    super.key,
    required this.theme,
    required this.curso,
    required this.ev,
    required this.rotuloTipo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final d = ev.dataHoraInicio;
    final dataFmt =
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} às ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.cardBackgroundColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: theme.borderColor),
        ),
        child: Row(
          children: [
            Icon(
              Icons.event_available_outlined,
              size: 18,
              color: theme.textColor,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ev.titulo,
                    style: theme.getTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  Text(
                    '${curso.titulo} • $dataFmt • $rotuloTipo',
                    style: theme.getTextStyle(
                      fontSize: 11,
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
    );
  }
}

/// Botão tipo pílula para alternar entre visão mensal e diária 24h.
class PillModoAgenda extends StatelessWidget {
  final AppTheme theme;
  final String rotulo;
  final IconData icone;
  final bool ativo;
  final VoidCallback onTap;

  const PillModoAgenda({
    super.key,
    required this.theme,
    required this.rotulo,
    required this.icone,
    required this.ativo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: ativo
              ? theme.buttonColor.withValues(alpha: 0.16)
              : theme.backgroundColor.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: ativo
                ? theme.textColor.withValues(alpha: 0.7)
                : theme.borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icone,
              size: 14,
              color: ativo ? theme.textColor : theme.secondaryTextColor,
            ),
            const SizedBox(width: 5),
            Text(
              rotulo,
              style: theme.getTextStyle(
                fontSize: 11.5,
                fontWeight: ativo ? FontWeight.bold : FontWeight.w500,
                color: ativo ? theme.textColor : theme.secondaryTextColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
