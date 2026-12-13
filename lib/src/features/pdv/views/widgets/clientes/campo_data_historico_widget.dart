import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/data_input_formatter.dart';

/// Campo de data com botões de navegação diária e seletor de calendário.
class CampoDataHistoricoWidget extends StatelessWidget {
  final AppTheme theme;
  final String rotulo;
  final TextEditingController controller;
  final ValueChanged<int> onAjustarDia;
  final VoidCallback onAbrirDatePicker;
  final VoidCallback onAlterado;

  const CampoDataHistoricoWidget({
    super.key,
    required this.theme,
    required this.rotulo,
    required this.controller,
    required this.onAjustarDia,
    required this.onAbrirDatePicker,
    required this.onAlterado,
  });

  static Future<DateTime?> abrirSeletorData(
    BuildContext context, {
    required AppTheme theme,
    required DateTime dataInicial,
  }) {
    return showDatePicker(
      context: context,
      initialDate: dataInicial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: ColorScheme.dark(
              primary: theme.buttonColor != Colors.transparent
                  ? theme.buttonColor
                  : theme.textColor,
              onPrimary: theme.buttonTextColor,
              surface: theme.cardBackgroundColor,
              onSurface: theme.textColor,
            ),
          ),
          child: child!,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => onAjustarDia(-1),
          child: Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: theme.cardBackgroundColor,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: theme.borderColor.withValues(alpha: 0.5),
              ),
            ),
            child: Icon(
              Icons.chevron_left_rounded,
              size: 14,
              color: theme.secondaryTextColor,
            ),
          ),
        ),
        const SizedBox(width: 3),
        SizedBox(
          width: 125,
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [DataInputFormatterBR()],
            cursorColor: theme.textColor,
            style: theme.getTextStyle(fontSize: 11),
            decoration: InputDecoration(
              hintText: rotulo,
              hintStyle: theme.getTextStyle(
                fontSize: 10.5,
                color: theme.secondaryTextColor,
              ),
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              filled: true,
              fillColor: theme.cardBackgroundColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(
                  color: theme.borderColor.withValues(alpha: 0.5),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(
                  color: theme.borderColor.withValues(alpha: 0.5),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(
                  color: theme.textColor,
                  width: 1.2,
                ),
              ),
              suffixIcon: InkWell(
                onTap: onAbrirDatePicker,
                child: Icon(
                  Icons.calendar_month_outlined,
                  size: 14,
                  color: theme.textColor,
                ),
              ),
            ),
            onChanged: (_) => onAlterado(),
          ),
        ),
        const SizedBox(width: 3),
        InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => onAjustarDia(1),
          child: Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: theme.cardBackgroundColor,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: theme.borderColor.withValues(alpha: 0.5),
              ),
            ),
            child: Icon(
              Icons.chevron_right_rounded,
              size: 14,
              color: theme.secondaryTextColor,
            ),
          ),
        ),
      ],
    );
  }
}
