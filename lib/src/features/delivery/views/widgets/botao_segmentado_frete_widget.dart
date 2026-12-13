import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

/// Botão segmentado reutilizável para alternar modalidade na solicitação de frete.
class BotaoSegmentadoFreteWidget extends StatelessWidget {
  final AppTheme theme;
  final IconData icone;
  final String label;
  final bool ativo;
  final VoidCallback onTap;

  const BotaoSegmentadoFreteWidget({
    super.key,
    required this.theme,
    required this.icone,
    required this.label,
    required this.ativo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: ativo
              ? theme.buttonColor
              : theme.backgroundColor.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: ativo ? theme.buttonColor : theme.borderColor,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icone,
              size: 16,
              color: ativo ? theme.buttonTextColor : theme.textColor,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: theme.getTextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ativo ? theme.buttonTextColor : theme.textColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
