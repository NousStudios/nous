import 'package:flutter/material.dart';
import '../../../../../core/theme/theme_controller.dart';

enum _ModoCalendario { dias, meses, anos }

/// Componente visual de calendário mensal interativo (padrão Nous) com suporte
/// a seleção rápida de Mês e Ano ao tocar no cabeçalho.
class CalendarioProgramacaoWidget extends StatefulWidget {
  final AppTheme theme;
  final DateTime mesCalendario;
  final Iterable<DateTime> datasSelecionadas;
  final ValueChanged<DateTime> onMesAlterado;
  final ValueChanged<DateTime> onDataAlternada;

  const CalendarioProgramacaoWidget({
    super.key,
    required this.theme,
    required this.mesCalendario,
    required this.datasSelecionadas,
    required this.onMesAlterado,
    required this.onDataAlternada,
  });

  @override
  State<CalendarioProgramacaoWidget> createState() =>
      _CalendarioProgramacaoWidgetState();
}

class _CalendarioProgramacaoWidgetState
    extends State<CalendarioProgramacaoWidget> {
  static const List<String> _nomesMeses = [
    'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho',
    'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro'
  ];
  static const List<String> _mesesAbrev = [
    'Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun',
    'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez'
  ];

  _ModoCalendario _modo = _ModoCalendario.dias;
  late int _anoBaseGrade;

  @override
  void initState() {
    super.initState();
    _anoBaseGrade = (widget.mesCalendario.year ~/ 12) * 12;
  }

  @override
  void didUpdateWidget(covariant CalendarioProgramacaoWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mesCalendario.year != widget.mesCalendario.year) {
      _anoBaseGrade = (widget.mesCalendario.year ~/ 12) * 12;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final mesCalendario = widget.mesCalendario;

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.4)),
      ),
      child: switch (_modo) {
        _ModoCalendario.dias => _buildDias(theme, mesCalendario),
        _ModoCalendario.meses => _buildMeses(theme, mesCalendario),
        _ModoCalendario.anos => _buildAnos(theme, mesCalendario),
      },
    );
  }

  Widget _buildDias(AppTheme theme, DateTime mesCalendario) {
    final primeiroDiaMes = DateTime(mesCalendario.year, mesCalendario.month, 1);
    final ultimoDiaMes = DateTime(mesCalendario.year, mesCalendario.month + 1, 0);
    final offsetDomingo = primeiroDiaMes.weekday % 7;
    final totalDias = ultimoDiaMes.day;

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left, size: 18),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              color: theme.textColor,
              onPressed: () => widget.onMesAlterado(
                DateTime(mesCalendario.year, mesCalendario.month - 1, 1),
              ),
            ),
            InkWell(
              onTap: () => setState(() => _modo = _ModoCalendario.meses),
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${_nomesMeses[mesCalendario.month - 1]} ${mesCalendario.year}',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.arrow_drop_down_rounded,
                      size: 16,
                      color: theme.secondaryTextColor,
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right, size: 18),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              color: theme.textColor,
              onPressed: () => widget.onMesAlterado(
                DateTime(mesCalendario.year, mesCalendario.month + 1, 1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: ['D', 'S', 'T', 'Q', 'Q', 'S', 'S']
              .map(
                (d) => Expanded(
                  child: Center(
                    child: Text(
                      d,
                      style: theme.getTextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 4),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: offsetDomingo + totalDias,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 3,
            crossAxisSpacing: 3,
            childAspectRatio: 1.3,
          ),
          itemBuilder: (context, index) {
            if (index < offsetDomingo) {
              return const SizedBox.shrink();
            }
            final dia = index - offsetDomingo + 1;
            final dataCorrente =
                DateTime(mesCalendario.year, mesCalendario.month, dia);

            final selecionada = widget.datasSelecionadas.any((d) =>
                d.year == dataCorrente.year &&
                d.month == dataCorrente.month &&
                d.day == dataCorrente.day);

            return InkWell(
              onTap: () => widget.onDataAlternada(dataCorrente),
              borderRadius: BorderRadius.circular(6),
              child: Container(
                decoration: BoxDecoration(
                  color: selecionada
                      ? theme.textColor.withValues(alpha: 0.22)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: selecionada
                        ? theme.textColor
                        : theme.borderColor.withValues(alpha: 0.3),
                    width: selecionada ? 1.6 : 1.0,
                  ),
                ),
                child: Center(
                  child: Text(
                    '$dia',
                    style: theme.getTextStyle(
                      fontSize: 11,
                      fontWeight:
                          selecionada ? FontWeight.bold : FontWeight.normal,
                      color: theme.textColor,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildMeses(AppTheme theme, DateTime mesCalendario) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left, size: 18),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              color: theme.textColor,
              onPressed: () => widget.onMesAlterado(
                DateTime(mesCalendario.year - 1, mesCalendario.month, 1),
              ),
            ),
            InkWell(
              onTap: () => setState(() => _modo = _ModoCalendario.anos),
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${mesCalendario.year}',
                      style: theme.getTextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.arrow_drop_down_rounded,
                      size: 16,
                      color: theme.secondaryTextColor,
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right, size: 18),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              color: theme.textColor,
              onPressed: () => widget.onMesAlterado(
                DateTime(mesCalendario.year + 1, mesCalendario.month, 1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 12,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 2.2,
          ),
          itemBuilder: (context, index) {
            final mes = index + 1;
            final ativo = mes == mesCalendario.month;
            return InkWell(
              onTap: () {
                widget.onMesAlterado(DateTime(mesCalendario.year, mes, 1));
                setState(() => _modo = _ModoCalendario.dias);
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: ativo
                      ? theme.textColor.withValues(alpha: 0.2)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: ativo
                        ? theme.textColor
                        : theme.borderColor.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  _mesesAbrev[index],
                  style: theme.getTextStyle(
                    fontSize: 11.5,
                    fontWeight: ativo ? FontWeight.bold : FontWeight.normal,
                    color: theme.textColor,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildAnos(AppTheme theme, DateTime mesCalendario) {
    final anoFim = _anoBaseGrade + 11;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left, size: 18),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              color: theme.textColor,
              onPressed: () => setState(() => _anoBaseGrade -= 12),
            ),
            InkWell(
              onTap: () => setState(() => _modo = _ModoCalendario.dias),
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Text(
                  '$_anoBaseGrade – $anoFim',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right, size: 18),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              color: theme.textColor,
              onPressed: () => setState(() => _anoBaseGrade += 12),
            ),
          ],
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 12,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 2.2,
          ),
          itemBuilder: (context, index) {
            final ano = _anoBaseGrade + index;
            final ativo = ano == mesCalendario.year;
            return InkWell(
              onTap: () {
                widget.onMesAlterado(DateTime(ano, mesCalendario.month, 1));
                setState(() => _modo = _ModoCalendario.meses);
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: ativo
                      ? theme.textColor.withValues(alpha: 0.2)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: ativo
                        ? theme.textColor
                        : theme.borderColor.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  '$ano',
                  style: theme.getTextStyle(
                    fontSize: 11.5,
                    fontWeight: ativo ? FontWeight.bold : FontWeight.normal,
                    color: theme.textColor,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
