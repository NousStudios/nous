import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

/// Container retangular reutilizável com efeito hover suave e clique.
/// Usado nos blocos principais e nos subcontainers de Governança e Gestão.
class CardHoverAutogestao extends StatefulWidget {
  final AppTheme theme;
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double? width;
  final double? height;
  final bool destaqueInterno;

  const CardHoverAutogestao({
    super.key,
    required this.theme,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius = 12,
    this.width,
    this.height,
    this.destaqueInterno = false,
  });

  @override
  State<CardHoverAutogestao> createState() => _CardHoverAutogestaoState();
}

class _CardHoverAutogestaoState extends State<CardHoverAutogestao> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final corBase = widget.destaqueInterno
        ? theme.backgroundColor.withValues(alpha: 0.45)
        : theme.cardBackgroundColor;
    final corHover = widget.destaqueInterno
        ? theme.textColor.withValues(alpha: 0.08)
        : theme.textColor.withValues(alpha: 0.06);
    final corBorda = _hover
        ? theme.textColor.withValues(alpha: 0.55)
        : theme.borderColor.withValues(alpha: 0.65);

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) {
        if (!_hover) setState(() => _hover = true);
      },
      onExit: (_) {
        if (_hover) setState(() => _hover = false);
      },
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          hoverColor: Colors.transparent,
          splashColor: theme.textColor.withValues(alpha: 0.08),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            width: widget.width,
            height: widget.height,
            padding: widget.padding,
            decoration: BoxDecoration(
              color: _hover ? corHover : corBase,
              borderRadius: BorderRadius.circular(widget.borderRadius),
              border: Border.all(
                color: corBorda,
                width: _hover ? 1.4 : 1.0,
              ),
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
