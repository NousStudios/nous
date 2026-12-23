import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

/// Notificação interna usada para avisar um [CardHoverNous] / [LinhaHoverNous]
/// pai quando o mouse está sobre um subitem ou botão clicável filho.
/// Assim o hover do container pai só acende quando o mouse está sobre o
/// container em si e nenhum subitem interno.
class _NotificacaoHoverFilho extends Notification {
  final bool entrando;

  const _NotificacaoHoverFilho({required this.entrando});
}

/// Envolve qualquer botão ou controle interativo interno (ex.: `OutlinedButton`,
/// `TextButton`, `ElevatedButton`, `Checkbox`, cards internos) para suprimir o
/// hover do container [CardHoverNous] pai enquanto o mouse estiver sobre ele.
class ZonaBloqueioHoverPai extends StatefulWidget {
  final Widget child;

  const ZonaBloqueioHoverPai({
    super.key,
    required this.child,
  });

  @override
  State<ZonaBloqueioHoverPai> createState() => _ZonaBloqueioHoverPaiState();
}

class _ZonaBloqueioHoverPaiState extends State<ZonaBloqueioHoverPai> {
  bool _dentro = false;

  void _atualizar(bool entrando) {
    if (_dentro == entrando) return;
    _dentro = entrando;
    _NotificacaoHoverFilho(entrando: entrando).dispatch(context);
  }

  @override
  void dispose() {
    if (_dentro) {
      // Se o filho for desmontado com o mouse dentro, libera o contador do pai.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          const _NotificacaoHoverFilho(entrando: false).dispatch(context);
        }
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      opaque: false,
      onEnter: (_) => _atualizar(true),
      onExit: (_) => _atualizar(false),
      child: widget.child,
    );
  }
}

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
/// - O efeito hover só ativa quando [onTap] é informado e nenhum filho
///   interativo ([CardHoverNous], [LinhaHoverNous] ou [ZonaBloqueioHoverPai])
///   estiver com o mouse em cima.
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
  int _filhosComHover = 0;

  void _definirHoverProprio(bool valor) {
    if (_hover == valor) return;
    setState(() => _hover = valor);
    if (widget.onTap != null) {
      _NotificacaoHoverFilho(entrando: valor).dispatch(context);
    }
  }

  bool _aoNotificarFilho(_NotificacaoHoverFilho n) {
    final novo = n.entrando
        ? _filhosComHover + 1
        : (_filhosComHover > 0 ? _filhosComHover - 1 : 0);
    if (novo != _filhosComHover) {
      setState(() => _filhosComHover = novo);
    }
    // Permite que pais mais acima na árvore também saibam que há um subitem ativo.
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final clicavel = widget.onTap != null;
    final hoverAtivo = clicavel && _hover && _filhosComHover == 0;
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

    final conteudo = NotificationListener<_NotificacaoHoverFilho>(
      onNotification: _aoNotificarFilho,
      child: AnimatedContainer(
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
      ),
    );

    if (!clicavel) {
      return conteudo;
    }

    return MouseRegion(
      cursor: _filhosComHover == 0
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => _definirHoverProprio(true),
      onExit: (_) => _definirHoverProprio(false),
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
  int _filhosComHover = 0;

  void _definirHoverProprio(bool valor) {
    if (_hover == valor) return;
    setState(() => _hover = valor);
    if (widget.onTap != null) {
      _NotificacaoHoverFilho(entrando: valor).dispatch(context);
    }
  }

  bool _aoNotificarFilho(_NotificacaoHoverFilho n) {
    final novo = n.entrando
        ? _filhosComHover + 1
        : (_filhosComHover > 0 ? _filhosComHover - 1 : 0);
    if (novo != _filhosComHover) {
      setState(() => _filhosComHover = novo);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final clicavel = widget.onTap != null;
    final child = NotificationListener<_NotificacaoHoverFilho>(
      onNotification: _aoNotificarFilho,
      child: widget.builder(clicavel && _hover && _filhosComHover == 0),
    );

    if (!clicavel) {
      return child;
    }

    return MouseRegion(
      cursor: _filhosComHover == 0
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => _definirHoverProprio(true),
      onExit: (_) => _definirHoverProprio(false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: child,
      ),
    );
  }
}
