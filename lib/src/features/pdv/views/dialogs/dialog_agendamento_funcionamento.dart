import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_switch.dart';
import 'package:nous/src/features/pdv/models/agendamento_funcionamento.dart';
import 'package:nous/src/features/pdv/views/dialogs/dialog_digitar_horario.dart';
import 'package:nous/src/features/pdv/views/widgets/programar_pedido/calendario_programacao_widget.dart';

/// Diálogo reutilizável para configurar agendamento automático (ligar/desligar ou abrir/fechar)
/// de uma [Loja] ou de um [ItemLoja], seguindo o mesmo padrão de organização de horários
/// e datas de [ProgramarPedidoDialog].
class DialogAgendamentoFuncionamento extends StatefulWidget {
  final AppTheme theme;
  final String titulo;
  final String subtitulo;
  final String rotuloAtivo;
  final String rotuloInicio;
  final String rotuloFim;
  final AgendamentoFuncionamento inicial;

  const DialogAgendamentoFuncionamento({
    super.key,
    required this.theme,
    required this.titulo,
    required this.subtitulo,
    required this.rotuloAtivo,
    required this.rotuloInicio,
    required this.rotuloFim,
    required this.inicial,
  });

  static Future<AgendamentoFuncionamento?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required String titulo,
    required String subtitulo,
    String rotuloAtivo = 'Ativar agendamento automático',
    String rotuloInicio = 'Horário de abertura / ligar',
    String rotuloFim = 'Horário de fechamento / desligar',
    required AgendamentoFuncionamento inicial,
  }) {
    return showDialog<AgendamentoFuncionamento>(
      context: context,
      builder: (_) => DialogAgendamentoFuncionamento(
        theme: theme,
        titulo: titulo,
        subtitulo: subtitulo,
        rotuloAtivo: rotuloAtivo,
        rotuloInicio: rotuloInicio,
        rotuloFim: rotuloFim,
        inicial: inicial,
      ),
    );
  }

  @override
  State<DialogAgendamentoFuncionamento> createState() =>
      _DialogAgendamentoFuncionamentoState();
}

class _DialogAgendamentoFuncionamentoState
    extends State<DialogAgendamentoFuncionamento> {
  late bool _ativo;
  late String _modoProgramacao;
  late Set<int> _diasSemana;
  late Set<DateTime> _datasEspecificas;
  late DateTime _mesCalendario;
  late TimeOfDay _horarioInicio;
  late TimeOfDay _horarioFim;

  static const _diasRotulos = <int, String>{
    1: 'Seg',
    2: 'Ter',
    3: 'Qua',
    4: 'Qui',
    5: 'Sex',
    6: 'Sáb',
    7: 'Dom',
  };

  @override
  void initState() {
    super.initState();
    _ativo = widget.inicial.ativo;
    _modoProgramacao = widget.inicial.modoProgramacao;
    _diasSemana = widget.inicial.diasSemana.toSet();
    if (_diasSemana.isEmpty) _diasSemana = {1, 2, 3, 4, 5};
    _datasEspecificas = widget.inicial.datasEspecificas
        .map((d) => DateTime(d.year, d.month, d.day))
        .toSet();
    final base = _datasEspecificas.isNotEmpty
        ? _datasEspecificas.first
        : DateTime.now();
    _mesCalendario = DateTime(base.year, base.month, 1);
    _horarioInicio = _parseHorario(widget.inicial.horarioInicio, 8, 0);
    _horarioFim = _parseHorario(widget.inicial.horarioFim, 18, 0);
  }

  TimeOfDay _parseHorario(String hhmm, int padraoH, int padraoM) {
    final p = hhmm.split(':');
    if (p.length != 2) return TimeOfDay(hour: padraoH, minute: padraoM);
    final h = int.tryParse(p[0].trim()) ?? padraoH;
    final m = int.tryParse(p[1].trim()) ?? padraoM;
    return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
  }

  String _formatarHorario(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _escolherHorario(bool ehInicio) async {
    final atual = ehInicio ? _horarioInicio : _horarioFim;
    final escolhido = await DialogDigitarHorario.mostrar(
      context,
      horarioInicial: atual,
      theme: widget.theme,
    );
    if (escolhido == null || !mounted) return;
    setState(() {
      if (ehInicio) {
        _horarioInicio = escolhido;
      } else {
        _horarioFim = escolhido;
      }
    });
  }

  void _alternarData(DateTime data) {
    final norm = DateTime(data.year, data.month, data.day);
    setState(() {
      if (_datasEspecificas.contains(norm)) {
        _datasEspecificas.remove(norm);
      } else {
        _datasEspecificas.add(norm);
      }
    });
  }

  void _salvar() {
    final diasOrdenados = _diasSemana.toList()..sort();
    final datasOrdenadas = _datasEspecificas.toList()..sort();
    Navigator.of(context).pop(
      AgendamentoFuncionamento(
        ativo: _ativo,
        modoProgramacao: _modoProgramacao,
        diasSemana: diasOrdenados,
        datasEspecificas: datasOrdenadas,
        horarioInicio: _formatarHorario(_horarioInicio),
        horarioFim: _formatarHorario(_horarioFim),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    return Dialog(
      backgroundColor: theme.cardBackgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.borderColor),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: MediaQuery.sizeOf(context).height * 0.90,
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.titulo,
                  textAlign: TextAlign.center,
                  style: theme.getTextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.subtitulo,
                  textAlign: TextAlign.center,
                  style: theme.getTextStyle(
                    fontSize: 12.5,
                    color: theme.secondaryTextColor,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: theme.backgroundColor.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: theme.borderColor.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.rotuloAtivo,
                          style: theme.getTextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                      ThemedSwitch(
                        theme: theme,
                        value: _ativo,
                        onChanged: (v) => setState(() => _ativo = v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Opacity(
                  opacity: _ativo ? 1.0 : 0.45,
                  child: IgnorePointer(
                    ignoring: !_ativo,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _abaModo(
                                theme,
                                titulo: 'Dias da Semana',
                                selecionada: _modoProgramacao == 'dias_semana',
                                onTap: () => setState(
                                  () => _modoProgramacao = 'dias_semana',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _abaModo(
                                theme,
                                titulo: 'Calendário de Datas',
                                selecionada: _modoProgramacao == 'calendario',
                                onTap: () => setState(
                                  () => _modoProgramacao = 'calendario',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (_modoProgramacao == 'dias_semana') ...[
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: _diasRotulos.entries.map((entry) {
                              final sel = _diasSemana.contains(entry.key);
                              return ChoiceChip(
                                label: Text(
                                  entry.value,
                                  style: theme.getTextStyle(
                                    fontSize: 12,
                                    fontWeight: sel
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: sel
                                        ? theme.buttonTextColor
                                        : theme.textColor,
                                  ),
                                ),
                                selected: sel,
                                selectedColor: theme.buttonColor,
                                backgroundColor: theme.backgroundColor,
                                side: BorderSide(color: theme.borderColor),
                                onSelected: (_) {
                                  setState(() {
                                    if (sel && _diasSemana.length > 1) {
                                      _diasSemana.remove(entry.key);
                                    } else {
                                      _diasSemana.add(entry.key);
                                    }
                                  });
                                },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: [
                              _atalhoDias(theme, 'Seg a Sex', {1, 2, 3, 4, 5}),
                              _atalhoDias(theme, 'Fim de Semana', {6, 7}),
                              _atalhoDias(
                                theme,
                                'Todos os Dias',
                                {1, 2, 3, 4, 5, 6, 7},
                              ),
                            ],
                          ),
                        ] else ...[
                          CalendarioProgramacaoWidget(
                            theme: theme,
                            mesCalendario: _mesCalendario,
                            datasSelecionadas: _datasEspecificas,
                            onMesAlterado: (novoMes) =>
                                setState(() => _mesCalendario = novoMes),
                            onDataAlternada: _alternarData,
                          ),
                        ],
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _botaoHorario(
                                theme,
                                rotulo: widget.rotuloInicio,
                                horario: _formatarHorario(_horarioInicio),
                                onTap: () => _escolherHorario(true),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _botaoHorario(
                                theme,
                                rotulo: widget.rotuloFim,
                                horario: _formatarHorario(_horarioFim),
                                onTap: () => _escolherHorario(false),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        'Cancelar',
                        style:
                            theme.getTextStyle(color: theme.secondaryTextColor),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.buttonColor,
                        foregroundColor: theme.buttonTextColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: _salvar,
                      child: const Text('Salvar Agendamento'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _abaModo(
    AppTheme theme, {
    required String titulo,
    required bool selecionada,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: selecionada
              ? theme.buttonColor.withValues(alpha: 0.16)
              : theme.backgroundColor.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selecionada ? theme.buttonColor : theme.borderColor,
          ),
        ),
        child: Text(
          titulo,
          textAlign: TextAlign.center,
          style: theme.getTextStyle(
            fontSize: 12.5,
            fontWeight: selecionada ? FontWeight.bold : FontWeight.w500,
            color: theme.textColor,
          ),
        ),
      ),
    );
  }

  Widget _atalhoDias(AppTheme theme, String label, Set<int> dias) {
    return ActionChip(
      label: Text(
        label,
        style: theme.getTextStyle(fontSize: 11.5, color: theme.textColor),
      ),
      backgroundColor: theme.backgroundColor,
      side: BorderSide(color: theme.borderColor),
      onPressed: () => setState(() => _diasSemana = Set<int>.from(dias)),
    );
  }

  Widget _botaoHorario(
    AppTheme theme, {
    required String rotulo,
    required String horario,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.backgroundColor.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              rotulo,
              style: theme.getTextStyle(
                fontSize: 11,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.schedule_rounded, size: 16, color: theme.textColor),
                const SizedBox(width: 6),
                Text(
                  horario,
                  style: theme.getTextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
