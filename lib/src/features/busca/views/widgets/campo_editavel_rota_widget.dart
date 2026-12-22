import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

/// Campo editável de ponto de rota (origem, parada ou destino) com alça de
/// arraste imediato (`ReorderableDragStartListener`) compatível com mouse e toque.
class CampoEditavelRotaWidget extends StatelessWidget {
  final AppTheme theme;
  final int dragIndex;
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final Widget leading;
  final Widget? trailing;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onTapField;

  const CampoEditavelRotaWidget({
    super.key,
    required this.theme,
    required this.dragIndex,
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.leading,
    this.trailing,
    required this.onChanged,
    required this.onSubmitted,
    required this.onTapField,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: theme.borderColor.withValues(alpha: 0.7),
        ),
      ),
      child: Row(
        children: [
          ReorderableDragStartListener(
            index: dragIndex,
            child: MouseRegion(
              cursor: SystemMouseCursors.grab,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.drag_indicator_rounded,
                      size: 16,
                      color: theme.secondaryTextColor.withValues(alpha: 0.75),
                    ),
                    const SizedBox(width: 2),
                    leading,
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              onTap: onTapField,
              style: theme.getTextStyle(
                fontSize: 12.5,
                color: theme.textColor,
              ),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: theme.getTextStyle(
                  fontSize: 12,
                  color: theme.secondaryTextColor,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Chip compacto de modalidade (Solicitar carro / moto / delivery) no painel de rotas.
class ChipModalidadeRotaWidget extends StatelessWidget {
  final AppTheme theme;
  final String label;
  final VoidCallback onTap;

  const ChipModalidadeRotaWidget({
    super.key,
    required this.theme,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: theme.backgroundColor.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: theme.borderColor.withValues(alpha: 0.7),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.getTextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
        ),
      ),
    );
  }
}
