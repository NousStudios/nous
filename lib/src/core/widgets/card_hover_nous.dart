import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

/// Container/Card padrão do Nous com efeito hover unificado.
///
/// Segue estritamente o Design System:
/// - `MouseRegion` (`SystemMouseCursors.click` quando clicável) + `GestureDetector`
///   + `AnimatedContainer` (`140 ms`, `Curves.easeOut`).
/// - Fundo em repouso: `theme.cardBackgroundColor` (ou `theme.backgroundColor`
///   com alpha `0.4` quando [destaqueInterno] for `true`).
/// - Fundo em hover: `theme.borderColor.withValues(alpha: 0.18)` (misturado ao
///   `cardBackgroundColor` quando externo para evitar flash visual).
/// - Borda: `theme.borderColor.withValues(alpha: 0.6)` em repouso e
///   `theme.textColor` no hover, mantendo espessura fixa `1.0`.
/// - O efeito hover só ativa quando [onTap] é informado.
class CardHoverNous extends StatefulWidget {
  final AppTheme theme;
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double? width;
  final double? height;
  final bool destaqueInterno;
  final bool selecionado;

  const CardHoverNous({
    super.key,
    required this.theme,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius = 12,
    this.width,
    this.height,
    this.destaqueInterno = false,
    this.selecionado = false,
  });

  @override
  State<CardHoverNous> createState() => _CardHoverNousState();
}

class _CardHoverNousState extends State<CardHoverNous> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final clicavel = widget.onTap != null;
    final hoverAtivo = clicavel && _hover;
    final ativo = hoverAtivo || widget.selecionado;

    final corBase = widget.destaqueInterno
        ? theme.backgroundColor.withValues(alpha: 0.4)
        : theme.cardBackgroundColor;
    final corHover = widget.destaqueInterno
        ? theme.borderColor.withValues(alpha: 0.18)
        : Color.alphaBlend(
            theme.borderColor.withValues(alpha: 0.18),
            theme.cardBackgroundColor,
          );
    final corBorda = ativo
        ? theme.textColor
        : theme.borderColor.withValues(alpha: 0.6);

    final conteudo = AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      width: widget.width,
      height: widget.height,
      padding: widget.padding,
      decoration: BoxDecoration(
        color: ativo ? corHover : corBase,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: Border.all(
          color: corBorda,
          width: widget.selecionado ? 1.6 : 1.0,
        ),
      ),
      child: widget.child,
    );

    if (!clicavel) {
      return conteudo;
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) {
        if (!_hover) setState(() => _hover = true);
      },
      onExit: (_) {
        if (_hover) setState(() => _hover = false);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: conteudo,
      ),
    );
  }
}

/// Wrapper leve para linhas e itens customizados que precisam reagir ao estado
/// de hover (ex.: mudando cor de ícones ou textos internos).
class LinhaHoverNous extends StatefulWidget {
  final VoidCallback? onTap;
  final Widget Function(bool hover) builder;

  const LinhaHoverNous({
    super.key,
    this.onTap,
    required this.builder,
  });

  @override
  State<LinhaHoverNous> createState() => _LinhaHoverNousState();
}

class _LinhaHoverNousState extends State<LinhaHoverNous> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final clicavel = widget.onTap != null;
    final child = widget.builder(clicavel && _hover);

    if (!clicavel) {
      return child;
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) {
        if (!_hover) setState(() => _hover = true);
      },
      onExit: (_) {
        if (_hover) setState(() => _hover = false);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: child,
      ),
    );
  }
}
