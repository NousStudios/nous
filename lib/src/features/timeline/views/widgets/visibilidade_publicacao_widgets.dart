import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/timeline/models/publicacao_social.dart';

/// Retorna o ícone correspondente a cada nível de visibilidade de publicação.
IconData iconeVisibilidadePublicacao(VisibilidadePublicacao visibilidade) {
  switch (visibilidade) {
    case VisibilidadePublicacao.publica:
      return Icons.public_rounded;
    case VisibilidadePublicacao.somenteSeguidores:
      return Icons.group_outlined;
    case VisibilidadePublicacao.privada:
      return Icons.lock_outline_rounded;
  }
}

/// Seletor claro e direto de quem pode ver uma publicação (Pública, Seguidores
/// ou Somente eu), pensado para o fluxo humano de criação e edição.
class SeletorVisibilidadePublicacaoWidget extends StatelessWidget {
  final AppTheme theme;
  final VisibilidadePublicacao visibilidade;
  final ValueChanged<VisibilidadePublicacao> onChanged;
  final String titulo;

  const SeletorVisibilidadePublicacaoWidget({
    super.key,
    required this.theme,
    required this.visibilidade,
    required this.onChanged,
    this.titulo = 'Quem pode ver',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.borderColor.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                iconeVisibilidadePublicacao(visibilidade),
                size: 16,
                color: theme.textColor,
              ),
              const SizedBox(width: 6),
              Text(
                titulo,
                style: theme.getTextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (int i = 0; i < VisibilidadePublicacao.values.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _OpcaoVisibilidadePill(
                    theme: theme,
                    opcao: VisibilidadePublicacao.values[i],
                    selecionada:
                        visibilidade == VisibilidadePublicacao.values[i],
                    onTap: () => onChanged(VisibilidadePublicacao.values[i]),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: Text(
              visibilidade.descricao,
              key: ValueKey(visibilidade),
              style: theme.getTextStyle(
                fontSize: 11.5,
                color: theme.secondaryTextColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OpcaoVisibilidadePill extends StatelessWidget {
  final AppTheme theme;
  final VisibilidadePublicacao opcao;
  final bool selecionada;
  final VoidCallback onTap;

  const _OpcaoVisibilidadePill({
    required this.theme,
    required this.opcao,
    required this.selecionada,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final corTexto = selecionada ? theme.buttonTextColor : theme.textColor;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: AnimatedScale(
        scale: selecionada ? 1.0 : 0.97,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
          decoration: BoxDecoration(
            color: selecionada
                ? theme.buttonColor
                : theme.cardBackgroundColor.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selecionada
                  ? theme.textColor
                  : theme.borderColor.withValues(alpha: 0.6),
              width: selecionada ? 1.2 : 1.0,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                iconeVisibilidadePublicacao(opcao),
                size: 16,
                color: corTexto,
              ),
              const SizedBox(height: 3),
              Text(
                opcao.rotulo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 11,
                  fontWeight: selecionada ? FontWeight.bold : FontWeight.w500,
                  color: corTexto,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Selo discreto exibido nos cards da timeline para deixar claro ao autor e
/// aos leitores se uma publicação é Pública, para Seguidores ou Somente eu.
class SeloVisibilidadePublicacaoWidget extends StatelessWidget {
  final AppTheme theme;
  final VisibilidadePublicacao visibilidade;
  final bool mostrarTexto;

  const SeloVisibilidadePublicacaoWidget({
    super.key,
    required this.theme,
    required this.visibilidade,
    this.mostrarTexto = true,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: visibilidade.descricao,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            iconeVisibilidadePublicacao(visibilidade),
            size: 11.5,
            color: theme.secondaryTextColor,
          ),
          if (mostrarTexto) ...[
            const SizedBox(width: 3),
            Text(
              visibilidade.rotulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.getTextStyle(
                fontSize: 10.5,
                color: theme.secondaryTextColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
