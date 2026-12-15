import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/features/pdv/views/widgets/programar_pedido/calendario_programacao_widget.dart';

/// Seletor padrão de Data e Horário do Nous (100% em português e no tema do app),
/// substituindo os pickers nativos do sistema operacional.
class DialogCalendarioNous {
  DialogCalendarioNous._();

  static Future<DateTime?> selecionarData(
    BuildContext context, {
    required AppTheme theme,
    DateTime? dataInicial,
    DateTime? primeiraData,
    DateTime? ultimaData,
    String titulo = 'Selecionar Data',
  }) {
    final base = dataInicial ?? DateTime.now();
    var selecionada = DateTime(base.year, base.month, base.day);
    var mesAtual = DateTime(selecionada.year, selecionada.month, 1);
    final minData = primeiraData != null
        ? DateTime(primeiraData.year, primeiraData.month, primeiraData.day)
        : null;
    final maxData = ultimaData != null
        ? DateTime(ultimaData.year, ultimaData.month, ultimaData.day)
        : null;

    return showDialog<DateTime>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) {
          final dataFmt =
              '${selecionada.day.toString().padLeft(2, '0')}/${selecionada.month.toString().padLeft(2, '0')}/${selecionada.year}';
          return DialogPadraoNous(
            theme: theme,
            maxWidth: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        titulo,
                        style: theme.getTextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        final agora = DateTime.now();
                        final hoje = DateTime(agora.year, agora.month, agora.day);
                        if (minData != null && hoje.isBefore(minData)) return;
                        if (maxData != null && hoje.isAfter(maxData)) return;
                        setStateDialog(() {
                          selecionada = hoje;
                          mesAtual = DateTime(hoje.year, hoje.month, 1);
                        });
                      },
                      child: Text(
                        'Hoje',
                        style: theme.getTextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                CalendarioProgramacaoWidget(
                  theme: theme,
                  mesCalendario: mesAtual,
                  datasSelecionadas: [selecionada],
                  onMesAlterado: (novoMes) =>
                      setStateDialog(() => mesAtual = novoMes),
                  onDataAlternada: (data) {
                    final d = DateTime(data.year, data.month, data.day);
                    if (minData != null && d.isBefore(minData)) return;
                    if (maxData != null && d.isAfter(maxData)) return;
                    setStateDialog(() => selecionada = d);
                  },
                ),
                const SizedBox(height: 10),
                Text(
                  'Data selecionada: $dataFmt',
                  textAlign: TextAlign.center,
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.secondaryTextColor,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(null),
                      child: Text(
                        'Cancelar',
                        style: theme.getTextStyle(
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(selecionada),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: theme.cardBackgroundColor,
                        foregroundColor: theme.textColor,
                        side: BorderSide(
                          color: theme.textColor.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Text(
                        'Confirmar',
                        style: theme.getTextStyle(
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  static Future<TimeOfDay?> selecionarHora(
    BuildContext context, {
    required AppTheme theme,
    TimeOfDay? horaInicial,
    String titulo = 'Selecionar Horário',
  }) {
    var hora = horaInicial?.hour ?? 19;
    var minuto = horaInicial?.minute ?? 0;

    return showDialog<TimeOfDay>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) {
          final horaFmt =
              '${hora.toString().padLeft(2, '0')}:${minuto.toString().padLeft(2, '0')}';
          return DialogPadraoNous(
            theme: theme,
            maxWidth: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  titulo,
                  textAlign: TextAlign.center,
                  style: theme.getTextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  horaFmt,
                  textAlign: TextAlign.center,
                  style: theme.getTextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Hora',
                  style: theme.getTextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: theme.secondaryTextColor,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: List.generate(24, (h) {
                    final sel = h == hora;
                    return InkWell(
                      onTap: () => setStateDialog(() => hora = h),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 38,
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: sel
                              ? theme.buttonColor.withValues(alpha: 0.18)
                              : theme.backgroundColor.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: sel
                                ? theme.textColor.withValues(alpha: 0.75)
                                : theme.borderColor,
                          ),
                        ),
                        child: Text(
                          h.toString().padLeft(2, '0'),
                          style: theme.getTextStyle(
                            fontSize: 12,
                            fontWeight:
                                sel ? FontWeight.bold : FontWeight.normal,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 12),
                Text(
                  'Minutos',
                  style: theme.getTextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: theme.secondaryTextColor,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [0, 10, 15, 20, 30, 40, 45, 50].map((m) {
                    final sel = m == minuto;
                    return InkWell(
                      onTap: () => setStateDialog(() => minuto = m),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 44,
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: sel
                              ? theme.buttonColor.withValues(alpha: 0.18)
                              : theme.backgroundColor.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: sel
                                ? theme.textColor.withValues(alpha: 0.75)
                                : theme.borderColor,
                          ),
                        ),
                        child: Text(
                          m.toString().padLeft(2, '0'),
                          style: theme.getTextStyle(
                            fontSize: 12,
                            fontWeight:
                                sel ? FontWeight.bold : FontWeight.normal,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(null),
                      child: Text(
                        'Cancelar',
                        style: theme.getTextStyle(
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(
                        TimeOfDay(hour: hora, minute: minuto),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: theme.cardBackgroundColor,
                        foregroundColor: theme.textColor,
                        side: BorderSide(
                          color: theme.textColor.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Text(
                        'Confirmar',
                        style: theme.getTextStyle(
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
