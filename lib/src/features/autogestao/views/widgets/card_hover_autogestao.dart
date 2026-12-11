import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';

/// Container retangular reutilizável com efeito hover padronizado.
/// Delega diretamente para [CardHoverNous] em `core/widgets/`.
class CardHoverAutogestao extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return CardHoverNous(
      theme: theme,
      onTap: onTap,
      padding: padding,
      borderRadius: borderRadius,
      width: width,
      height: height,
      destaqueInterno: destaqueInterno,
      child: child,
    );
  }
}
