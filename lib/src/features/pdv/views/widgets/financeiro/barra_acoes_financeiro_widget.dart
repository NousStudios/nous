import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/models/loja.dart';

/// Barra de ações superiores da tela financeira (DRE, Imprimir, Exportar PDF e CSV).
class BarraAcoesFinanceiroWidget extends StatelessWidget {
  final AppTheme theme;
  final Loja? loja;
  final bool imprimindo;
  final bool exportando;
  final VoidCallback? onAbrirDRE;
  final VoidCallback? onImprimir;
  final VoidCallback? onExportar;
  final VoidCallback? onExportarCsv;

  const BarraAcoesFinanceiroWidget({
    super.key,
    required this.theme,
    required this.loja,
    required this.imprimindo,
    required this.exportando,
    this.onAbrirDRE,
    this.onImprimir,
    this.onExportar,
    this.onExportarCsv,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        _botaoAcao(
          theme,
          'DRE Simples',
          carregando: false,
          aoPressionar: loja == null ? null : onAbrirDRE,
        ),
        _botaoAcao(
          theme,
          'Imprimir',
          carregando: imprimindo,
          aoPressionar: loja == null ? null : onImprimir,
        ),
        _botaoAcao(
          theme,
          'Exportar PDF',
          carregando: exportando,
          aoPressionar: loja == null ? null : onExportar,
        ),
        if (onExportarCsv != null)
          _botaoAcao(
            theme,
            'Exportar CSV',
            carregando: exportando,
            aoPressionar: loja == null ? null : onExportarCsv,
          ),
      ],
    );
  }

  Widget _botaoAcao(
    AppTheme theme,
    String rotulo, {
    required bool carregando,
    required VoidCallback? aoPressionar,
  }) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: theme.textColor,
        side: BorderSide(color: theme.borderColor),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      onPressed: carregando ? null : aoPressionar,
      child: carregando
          ? SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: theme.textColor,
              ),
            )
          : Text(rotulo, style: theme.getTextStyle(fontSize: 12)),
    );
  }
}
