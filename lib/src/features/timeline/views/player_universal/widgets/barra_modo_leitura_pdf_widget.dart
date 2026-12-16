import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

/// Seletor compacto no topo do leitor para alternar entre o modo PPS
/// (Palavra por Segundo) e o modo Tradicional (páginas do PDF).
class BarraModoLeituraPdfWidget extends StatelessWidget {
  final AppTheme theme;
  final bool modoTradicional;
  final ValueChanged<bool> onSelecionarModoTradicional;

  const BarraModoLeituraPdfWidget({
    super.key,
    required this.theme,
    required this.modoTradicional,
    required this.onSelecionarModoTradicional,
  });

  Widget _botao({
    required bool ativo,
    required IconData icone,
    required String rotulo,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: ativo
                ? theme.buttonColor.withValues(alpha: 0.20)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: ativo ? theme.textColor : Colors.transparent,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icone,
                size: 16,
                color: ativo ? theme.textColor : theme.secondaryTextColor,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  rotulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.getTextStyle(
                    fontSize: 12.5,
                    fontWeight: ativo ? FontWeight.bold : FontWeight.w500,
                    color: ativo ? theme.textColor : theme.secondaryTextColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: theme.cardBackgroundColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: theme.borderColor.withValues(alpha: 0.7),
              ),
            ),
            child: Row(
              children: [
                _botao(
                  ativo: !modoTradicional,
                  icone: Icons.flash_on_outlined,
                  rotulo: 'Leitura PPS',
                  onTap: () => onSelecionarModoTradicional(false),
                ),
                const SizedBox(width: 4),
                _botao(
                  ativo: modoTradicional,
                  icone: Icons.menu_book_outlined,
                  rotulo: 'Modo Tradicional',
                  onTap: () => onSelecionarModoTradicional(true),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
