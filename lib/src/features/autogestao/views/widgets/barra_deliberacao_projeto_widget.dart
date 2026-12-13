import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/autogestao/models/voto_projeto.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';

/// Barra de deliberação pública de um projeto (votação positiva/negativa, compartilhar, denunciar).
class BarraDeliberacaoProjetoWidget extends StatelessWidget {
  final AppTheme theme;
  final ProjetoComunitario projeto;
  final VotoProjeto? meuVoto;
  final VoidCallback onVotarPositivo;
  final VoidCallback onVotarNegativo;
  final VoidCallback onCompartilhar;
  final VoidCallback onDenunciar;

  const BarraDeliberacaoProjetoWidget({
    super.key,
    required this.theme,
    required this.projeto,
    required this.meuVoto,
    required this.onVotarPositivo,
    required this.onVotarNegativo,
    required this.onCompartilhar,
    required this.onDenunciar,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.borderColor.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            meuVoto != null
                ? 'Você já votou neste projeto (${meuVoto!.favoravel ? "Positivo" : "Negativo"})'
                : 'Deliberação Pública (comentar exige votar e justificar)',
            style: theme.getTextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: onVotarPositivo,
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.buttonColor,
                  foregroundColor: theme.buttonTextColor,
                ),
                icon: const Icon(Icons.thumb_up_outlined, size: 16),
                label: Text(
                  'Positivo (${projeto.totalVotosPositivos})',
                  style: theme.getTextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: theme.buttonTextColor,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onVotarNegativo,
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.dangerColor,
                  side: BorderSide(color: theme.dangerColor),
                ),
                icon: const Icon(Icons.thumb_down_outlined, size: 16),
                label: Text(
                  'Negativo (${projeto.totalVotosNegativos})',
                  style: theme.getTextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: theme.dangerColor,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onCompartilhar,
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.textColor,
                  side: BorderSide(color: theme.borderColor),
                ),
                icon: const Icon(Icons.share_outlined, size: 16),
                label: Text(
                  'Compartilhar (${projeto.compartilhamentos})',
                  style: theme.getTextStyle(
                    fontSize: 12.5,
                    color: theme.textColor,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onDenunciar,
                icon: Icon(
                  Icons.flag_outlined,
                  size: 16,
                  color: theme.dangerColor,
                ),
                label: Text(
                  'Denunciar (${projeto.denuncias.length})',
                  style: theme.getTextStyle(
                    fontSize: 12.5,
                    color: theme.dangerColor,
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
