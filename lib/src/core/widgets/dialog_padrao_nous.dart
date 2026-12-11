import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

/// Diálogo centralizado padrão do Nous.
///
/// Garante as invariantes do Design System em toda a aplicação:
/// - Fundo `theme.cardBackgroundColor`, borda arredondada `16`.
/// - Largura máxima padrão `500` e altura máxima `90%` da tela.
/// - Suporte a rolagem automática sem overflow (`SingleChildScrollView`).
class DialogPadraoNous extends StatelessWidget {
  final AppTheme theme;
  final Widget child;
  final double maxWidth;
  final double maxHeightFactor;
  final EdgeInsetsGeometry padding;
  final bool comScroll;

  const DialogPadraoNous({
    super.key,
    required this.theme,
    required this.child,
    this.maxWidth = 500,
    this.maxHeightFactor = 0.90,
    this.padding = const EdgeInsets.all(16),
    this.comScroll = true,
  });

  @override
  Widget build(BuildContext context) {
    final corpo = Padding(
      padding: padding,
      child: comScroll ? SingleChildScrollView(child: child) : child,
    );

    return Dialog(
      backgroundColor: theme.cardBackgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.borderColor.withValues(alpha: 0.6)),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth,
          maxHeight: MediaQuery.sizeOf(context).height * maxHeightFactor,
        ),
        child: corpo,
      ),
    );
  }
}
