import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

/// Barra horizontal padrão usada quando uma lista ou seção ainda não tem
/// registros criados (ex.: "Nenhuma categoria criada ainda").
class EstadoVazioContainer extends StatelessWidget {
  final AppTheme theme;
  final String mensagem;

  const EstadoVazioContainer({
    super.key,
    required this.theme,
    required this.mensagem,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 50),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          mensagem,
          maxLines: 1,
          textAlign: TextAlign.center,
          style: theme.getTextStyle(
            fontSize: 11,
            color: theme.secondaryTextColor,
          ),
        ),
      ),
    );
  }
}
