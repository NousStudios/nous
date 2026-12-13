import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/autogestao/views/widgets/card_hover_autogestao.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';

/// Blocos 3 ("Projetos") e 4 ("Meus Projetos") da tela Governança e Gestão.
class SecaoProjetosGovernancaWidget extends StatefulWidget {
  final AppTheme theme;
  final String titulo;
  final String mensagemVazia;
  final List<ProjetoComunitario> projetos;
  final ValueChanged<ProjetoComunitario> onAbrirProjeto;
  final VoidCallback? onCriarProjeto;

  const SecaoProjetosGovernancaWidget({
    super.key,
    required this.theme,
    required this.titulo,
    required this.mensagemVazia,
    required this.projetos,
    required this.onAbrirProjeto,
    this.onCriarProjeto,
  });

  @override
  State<SecaoProjetosGovernancaWidget> createState() =>
      _SecaoProjetosGovernancaWidgetState();
}

class _SecaoProjetosGovernancaWidgetState
    extends State<SecaoProjetosGovernancaWidget> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;

    return CardHoverAutogestao(
      theme: theme,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.titulo,
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 12),
          if (widget.projetos.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                widget.mensagemVazia,
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 12.5,
                  color: theme.secondaryTextColor,
                ),
              ),
            )
          else
            SizedBox(
              height: 118,
              child: Scrollbar(
                controller: _scrollController,
                thumbVisibility: false,
                child: ListView.separated(
                  controller: _scrollController,
                  scrollDirection: Axis.horizontal,
                  itemCount: widget.projetos.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, idx) {
                    final proj = widget.projetos[idx];
                    return CardHoverAutogestao(
                      theme: theme,
                      destaqueInterno: true,
                      width: 146,
                      borderRadius: 10,
                      padding: const EdgeInsets.all(10),
                      onTap: () => widget.onAbrirProjeto(proj),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.analytics_outlined,
                            size: 28,
                            color: theme.textColor,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            proj.titulo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: theme.getTextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: theme.textColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '+${proj.totalVotosPositivos} / -${proj.totalVotosNegativos} votos',
                            style: theme.getTextStyle(
                              fontSize: 11,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          if (widget.onCriarProjeto != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: widget.onCriarProjeto,
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.textColor,
                  side: BorderSide(
                    color: theme.borderColor.withValues(alpha: 0.8),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                ),
                icon: const Icon(Icons.add, size: 16),
                label: Text(
                  'Criar Projeto',
                  style: theme.getTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: theme.textColor,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
