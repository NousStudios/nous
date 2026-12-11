import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/autogestao/models/voto_projeto.dart';

/// Card público e transparente de um voto justificado em um projeto.
/// Exibe nome do votante, posição (Positivo/Negativo), selo de Proposta Alternativa
/// e botão expansível para auditar o histórico de alterações caso editado.
class CardVotoJustificadoWidget extends StatefulWidget {
  final AppTheme theme;
  final VotoProjeto voto;
  final bool ehMeuVoto;

  const CardVotoJustificadoWidget({
    super.key,
    required this.theme,
    required this.voto,
    this.ehMeuVoto = false,
  });

  @override
  State<CardVotoJustificadoWidget> createState() =>
      _CardVotoJustificadoWidgetState();
}

class _CardVotoJustificadoWidgetState extends State<CardVotoJustificadoWidget> {
  bool _mostrarHistorico = false;

  String _formatarData(DateTime d) {
    final dia = d.day.toString().padLeft(2, '0');
    final mes = d.month.toString().padLeft(2, '0');
    final hora = d.hour.toString().padLeft(2, '0');
    final min = d.minute.toString().padLeft(2, '0');
    return '$dia/$mes/${d.year} às $hora:$min';
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final voto = widget.voto;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: voto.ehPropostaAlternativa
              ? theme.textColor.withValues(alpha: 0.5)
              : theme.borderColor.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                voto.favoravel
                    ? Icons.thumb_up_alt_outlined
                    : Icons.thumb_down_alt_outlined,
                size: 16,
                color: voto.favoravel ? theme.textColor : theme.dangerColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  voto.nome.isEmpty ? 'Cidadão Nous' : voto.nome,
                  style: theme.getTextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: voto.favoravel
                      ? theme.textColor.withValues(alpha: 0.12)
                      : theme.dangerColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  voto.favoravel ? 'Positivo' : 'Negativo',
                  style: theme.getTextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: voto.favoravel ? theme.textColor : theme.dangerColor,
                  ),
                ),
              ),
            ],
          ),
          if (voto.ehPropostaAlternativa || widget.ehMeuVoto) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                if (voto.ehPropostaAlternativa)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: theme.textColor.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text(
                      'Proposta Alternativa',
                      style: theme.getTextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: theme.textColor,
                      ),
                    ),
                  ),
                if (widget.ehMeuVoto)
                  Text(
                    '(Seu voto)',
                    style: theme.getTextStyle(
                      fontSize: 11,
                      color: theme.secondaryTextColor,
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Text(
            voto.justificativa,
            style: theme.getTextStyle(
              fontSize: 13,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_formatarData(voto.atualizadoEm)}${voto.foiEditado ? ' • (editado)' : ''}',
                  style: theme.getTextStyle(
                    fontSize: 11,
                    color: theme.secondaryTextColor,
                  ),
                ),
              ),
              if (voto.foiEditado)
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  onPressed: () =>
                      setState(() => _mostrarHistorico = !_mostrarHistorico),
                  child: Text(
                    _mostrarHistorico
                        ? 'Ocultar histórico'
                        : 'Histórico (${voto.historico.length})',
                    style: theme.getTextStyle(
                      fontSize: 11.5,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ),
            ],
          ),
          if (_mostrarHistorico && voto.historico.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.cardBackgroundColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: theme.borderColor.withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: voto.historico.reversed.map((h) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${h.favoravelAnterior ? "Positivo" : "Negativo"} em ${_formatarData(h.alteradoEm)}',
                          style: theme.getTextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          h.justificativaAnterior,
                          style: theme.getTextStyle(
                            fontSize: 12,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
