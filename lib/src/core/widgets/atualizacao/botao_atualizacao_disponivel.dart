import 'package:flutter/material.dart';
import 'package:nous/src/core/services/atualizacao_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/atualizacao_dialog.dart';

/// Botão discreto que permanece invisível enquanto o app está atualizado
/// e aparece no canto superior direito quando há nova release disponível.
class BotaoAtualizacaoDisponivel extends StatelessWidget {
  final AppTheme theme;

  const BotaoAtualizacaoDisponivel({
    super.key,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AtualizacaoService.temAtualizacao,
      builder: (context, temAtualizacao, child) {
        if (!temAtualizacao) return const SizedBox.shrink();

        final versaoNova = AtualizacaoService.infoAtualizacao.value?.versao;
        final tooltipTexto = (versaoNova != null && versaoNova.isNotEmpty)
            ? 'Nova Versão v$versaoNova Disponível! Toque para atualizar.'
            : 'Nova Atualização Disponível! Toque para atualizar.';

        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            IconButton(
              tooltip: tooltipTexto,
              icon: Icon(
                Icons.system_update_alt_rounded,
                color: theme.secondaryTextColor,
                size: 22,
              ),
              onPressed: () => AtualizacaoDialog.mostrar(context),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: theme.dangerColor,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
