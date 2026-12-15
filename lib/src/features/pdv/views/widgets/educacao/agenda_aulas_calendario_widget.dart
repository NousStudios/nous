import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/views/dialogs/dialog_professor_acoes_curso.dart';
import 'package:nous/src/features/pdv/views/widgets/programar_pedido/calendario_programacao_widget.dart';

/// Agenda de Aulas com duas visões complementares:
/// 1. Visão Mensal (reutilizando `CalendarioProgramacaoWidget` dos pedidos programados);
/// 2. Visão Diária 24h inspirada no Google Calendar, onde tocar em qualquer horário
///    permite criar/editar um evento diretamente naquela hora.
class AgendaAulasCalendarioWidget extends StatefulWidget {
  final AppTheme theme;
  final List<CursoAutogerido> cursos;
  final VoidCallback onEventoAlterado;
  final bool somenteLeitura;

  const AgendaAulasCalendarioWidget({
    super.key,
    required this.theme,
    required this.cursos,
    required this.onEventoAlterado,
    this.somenteLeitura = false,
  });

  @override
  State<AgendaAulasCalendarioWidget> createState() =>
      _AgendaAulasCalendarioWidgetState();
}

class _AgendaAulasCalendarioWidgetState
    extends State<AgendaAulasCalendarioWidget> {
  static const double _alturaHora = 56.0;
  static const double _larguraColunaHora = 52.0;
  static const List<String> _diasSemana = [
    'Segunda',
    'Terça',
    'Quarta',
    'Quinta',
    'Sexta',
    'Sábado',
    'Domingo',
  ];
  static const List<String> _meses = [
    'janeiro',
    'fevereiro',
    'março',
    'abril',
    'maio',
    'junho',
    'julho',
    'agosto',
    'setembro',
    'outubro',
    'novembro',
    'dezembro',
  ];

  late DateTime _mesAtual;
  late DateTime _diaSelecionado;
  bool _visaoDia24h = false;
  late final ScrollController _scroll24hController;

  @override
  void initState() {
    super.initState();
    final agora = DateTime.now();
    _mesAtual = DateTime(agora.year, agora.month, 1);
    _diaSelecionado = DateTime(agora.year, agora.month, agora.day);
    _scroll24hController = ScrollController(
      initialScrollOffset: 7 * _alturaHora,
    );
  }

  @override
  void dispose() {
    _scroll24hController.dispose();
    super.dispose();
  }

  List<({CursoAutogerido curso, EventoCalendarioCurso ev})> get _todosEventos {
    final lista = <({CursoAutogerido curso, EventoCalendarioCurso ev})>[];
    for (final c in widget.cursos) {
      for (final ev in c.eventosCalendario) {
        lista.add((curso: c, ev: ev));
      }
    }
    lista.sort((a, b) => a.ev.dataHoraInicio.compareTo(b.ev.dataHoraInicio));
    return lista;
  }

  List<({CursoAutogerido curso, EventoCalendarioCurso ev})> _eventosDoDia(
    DateTime dia,
  ) {
    return _todosEventos.where((item) {
      final d = item.ev.dataHoraInicio;
      return d.year == dia.year && d.month == dia.month && d.day == dia.day;
    }).toList();
  }

  String _rotuloTipo(TipoEventoCalendarioCurso tipo) => switch (tipo) {
        TipoEventoCalendarioCurso.aulaAoVivo => 'Aula ao Vivo',
        TipoEventoCalendarioCurso.atividade => 'Atividade',
        TipoEventoCalendarioCurso.avaliacao => 'Avaliação',
        TipoEventoCalendarioCurso.plantaoDuvidas => 'Plantão',
      };

  Future<void> _abrirAgendamento({
    DateTime? dataHoraInicial,
    CursoAutogerido? cursoAlvo,
    EventoCalendarioCurso? existente,
  }) async {
    if (widget.somenteLeitura) {
      if (existente != null && cursoAlvo != null) {
        await _mostrarDetalhesEvento(cursoAlvo, existente);
      }
      return;
    }
    if (widget.cursos.isEmpty) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          backgroundColor: widget.theme.cardBackgroundColor,
          content: Text(
            'Crie um curso primeiro para agendar aulas no calendário.',
            style: widget.theme.getTextStyle(color: widget.theme.textColor),
          ),
        ),
      );
      return;
    }

    var curso = cursoAlvo;
    if (curso == null) {
      if (widget.cursos.length == 1) {
        curso = widget.cursos.first;
      } else {
        curso = await _selecionarCursoDialog();
        if (curso == null || !mounted) return;
      }
    }

    await DialogProfessorAcoesCurso.agendarEvento(
      context,
      theme: widget.theme,
      cursoId: curso.id,
      existente: existente,
      dataHoraInicial: dataHoraInicial,
    );
    if (mounted) widget.onEventoAlterado();
  }

  Future<void> _mostrarDetalhesEvento(
    CursoAutogerido curso,
    EventoCalendarioCurso ev,
  ) {
    final theme = widget.theme;
    final d = ev.dataHoraInicio;
    final dataFmt =
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} às ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return showDialog<void>(
      context: context,
      builder: (ctx) => DialogPadraoNous(
        theme: theme,
        maxWidth: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              ev.titulo,
              style: theme.getTextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: theme.textColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${_rotuloTipo(ev.tipo)} • ${curso.titulo}',
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$dataFmt (${ev.duracaoMinutos} min)',
              style: theme.getTextStyle(fontSize: 13, color: theme.textColor),
            ),
            if (ev.descricao.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                ev.descricao.trim(),
                style: theme.getTextStyle(
                  fontSize: 12.5,
                  color: theme.secondaryTextColor,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  'Fechar',
                  style: theme.getTextStyle(color: theme.textColor),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<CursoAutogerido?> _selecionarCursoDialog() {
    final theme = widget.theme;
    return showDialog<CursoAutogerido>(
      context: context,
      builder: (ctx) => DialogPadraoNous(
        theme: theme,
        maxWidth: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Para qual curso deseja agendar?',
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: theme.textColor,
              ),
            ),
            const SizedBox(height: 12),
            ...widget.cursos.map(
              (c) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop(c),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: theme.cardBackgroundColor,
                    foregroundColor: theme.textColor,
                    side: BorderSide(color: theme.borderColor),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    c.titulo,
                    style: theme.getTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final eventos = _todosEventos;
    final eventosDia = _eventosDoDia(_diaSelecionado);
    final datasComEvento = eventos
        .map(
          (e) => DateTime(
            e.ev.dataHoraInicio.year,
            e.ev.dataHoraInicio.month,
            e.ev.dataHoraInicio.day,
          ),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Barra superior estilo Google Calendar: alternador Mês / Dia 24h + Hoje + Agendar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: theme.cardBackgroundColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.borderColor),
          ),
          child: Row(
            children: [
              _PillModo(
                theme: theme,
                rotulo: 'Mês',
                icone: Icons.calendar_view_month_rounded,
                ativo: !_visaoDia24h,
                onTap: () => setState(() => _visaoDia24h = false),
              ),
              const SizedBox(width: 6),
              _PillModo(
                theme: theme,
                rotulo: 'Dia (24h)',
                icone: Icons.view_day_outlined,
                ativo: _visaoDia24h,
                onTap: () => setState(() => _visaoDia24h = true),
              ),
              const Spacer(),
              TextButton(
                onPressed: () {
                  final agora = DateTime.now();
                  setState(() {
                    _mesAtual = DateTime(agora.year, agora.month, 1);
                    _diaSelecionado = DateTime(agora.year, agora.month, agora.day);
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
              const SizedBox(width: 4),
              if (!widget.somenteLeitura)
                OutlinedButton.icon(
                onPressed: () => _abrirAgendamento(
                  dataHoraInicial: DateTime(
                    _diaSelecionado.year,
                    _diaSelecionado.month,
                    _diaSelecionado.day,
                    19,
                    0,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: theme.backgroundColor.withValues(alpha: 0.4),
                  foregroundColor: theme.textColor,
                  side: BorderSide(color: theme.borderColor),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: Text(
                  'Agendar',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: theme.textColor,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (!_visaoDia24h) ...[
          // Visão 1: Calendário mensal visual (mesmo componente dos pedidos programados)
          CalendarioProgramacaoWidget(
            theme: theme,
            mesCalendario: _mesAtual,
            datasSelecionadas: datasComEvento,
            onMesAlterado: (novoMes) => setState(() => _mesAtual = novoMes),
            onDataAlternada: (dataClicada) {
              setState(() {
                _diaSelecionado = DateTime(
                  dataClicada.year,
                  dataClicada.month,
                  dataClicada.day,
                );
                _visaoDia24h = true;
              });
            },
          ),
          const SizedBox(height: 10),
          Text(
            widget.somenteLeitura
                ? 'Toque em qualquer dia do calendário para ver os horários na grade de 24 horas.'
                : 'Toque em qualquer dia do calendário para abrir a grade de 24 horas e marcar aulas.',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 11,
              color: theme.secondaryTextColor,
            ),
          ),
          if (eventos.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Próximos Encontros (${eventos.length})',
              style: theme.getTextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 8),
            ...eventos.take(6).map((item) => _cardEventoCompacto(item)),
          ],
        ] else ...[
          // Visão 2: Grade 24h estilo Google Calendar
          _buildVisao24hGoogle(context, eventosDia),
        ],
      ],
    );
  }

  Widget _buildVisao24hGoogle(
    BuildContext context,
    List<({CursoAutogerido curso, EventoCalendarioCurso ev})> eventosDia,
  ) {
    final theme = widget.theme;
    final agora = DateTime.now();
    final ehHoje = _diaSelecionado.year == agora.year &&
        _diaSelecionado.month == agora.month &&
        _diaSelecionado.day == agora.day;
    final diaSemana = _diasSemana[_diaSelecionado.weekday - 1];
    final mesNome = _meses[_diaSelecionado.month - 1];
    final topAgora = (agora.hour + agora.minute / 60.0) * _alturaHora;

    return Container(
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        children: [
          // Cabeçalho do dia selecionado estilo Google Calendar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Dia anterior',
                  onPressed: () {
                    setState(() {
                      _diaSelecionado = _diaSelecionado.subtract(
                        const Duration(days: 1),
                      );
                      _mesAtual = DateTime(
                        _diaSelecionado.year,
                        _diaSelecionado.month,
                        1,
                      );
                    });
                  },
                  icon: Icon(Icons.chevron_left, color: theme.textColor),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        '$diaSemana, ${_diaSelecionado.day} de $mesNome',
                        textAlign: TextAlign.center,
                        style: theme.getTextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                      Text(
                        eventosDia.isEmpty
                            ? (widget.somenteLeitura
                                ? 'Nenhum evento agendado para este dia'
                                : 'Toque em qualquer horário abaixo para agendar')
                            : '${eventosDia.length} evento(s) neste dia',
                        textAlign: TextAlign.center,
                        style: theme.getTextStyle(
                          fontSize: 11,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Próximo dia',
                  onPressed: () {
                    setState(() {
                      _diaSelecionado = _diaSelecionado.add(
                        const Duration(days: 1),
                      );
                      _mesAtual = DateTime(
                        _diaSelecionado.year,
                        _diaSelecionado.month,
                        1,
                      );
                    });
                  },
                  icon: Icon(Icons.chevron_right, color: theme.textColor),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: theme.borderColor.withValues(alpha: 0.6)),
          SizedBox(
            height: 440,
            child: Scrollbar(
              controller: _scroll24hController,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _scroll24hController,
                child: SizedBox(
                  height: 24 * _alturaHora,
                  child: Stack(
                    children: [
                      // Grade das 24 horas clicáveis
                      Column(
                        children: List.generate(24, (hora) {
                          final rotuloHora =
                              '${hora.toString().padLeft(2, '0')}:00';
                          return InkWell(
                            onTap: widget.somenteLeitura
                                ? null
                                : () => _abrirAgendamento(
                                      dataHoraInicial: DateTime(
                                        _diaSelecionado.year,
                                        _diaSelecionado.month,
                                        _diaSelecionado.day,
                                        hora,
                                        0,
                                      ),
                                    ),
                            child: SizedBox(
                              height: _alturaHora,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: _larguraColunaHora,
                                    child: Padding(
                                      padding: const EdgeInsets.only(
                                        top: 4,
                                        right: 8,
                                      ),
                                      child: Text(
                                        rotuloHora,
                                        textAlign: TextAlign.right,
                                        style: theme.getTextStyle(
                                          fontSize: 10.5,
                                          color: theme.secondaryTextColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        border: Border(
                                          top: BorderSide(
                                            color: theme.borderColor.withValues(
                                              alpha: 0.32,
                                            ),
                                          ),
                                          left: BorderSide(
                                            color: theme.borderColor.withValues(
                                              alpha: 0.32,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ),

                      // Eventos posicionados no horário exato
                      ...eventosDia.map((item) {
                        final inicio = item.ev.dataHoraInicio;
                        final top =
                            (inicio.hour + inicio.minute / 60.0) * _alturaHora;
                        final horaFmt =
                            '${inicio.hour.toString().padLeft(2, '0')}:${inicio.minute.toString().padLeft(2, '0')}';
                        return Positioned(
                          top: top + 2,
                          left: _larguraColunaHora + 6,
                          right: 10,
                          height: _alturaHora - 6,
                          child: InkWell(
                            onTap: () => _abrirAgendamento(
                              cursoAlvo: item.curso,
                              existente: item.ev,
                            ),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: theme.buttonColor.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(8),
                                border: Border(
                                  left: BorderSide(
                                    color: theme.textColor,
                                    width: 3,
                                  ),
                                  top: BorderSide(
                                    color: theme.borderColor.withValues(
                                      alpha: 0.6,
                                    ),
                                  ),
                                  right: BorderSide(
                                    color: theme.borderColor.withValues(
                                      alpha: 0.6,
                                    ),
                                  ),
                                  bottom: BorderSide(
                                    color: theme.borderColor.withValues(
                                      alpha: 0.6,
                                    ),
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          item.ev.titulo,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.getTextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: theme.textColor,
                                          ),
                                        ),
                                        Text(
                                          '$horaFmt • ${item.curso.titulo} • ${_rotuloTipo(item.ev.tipo)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.getTextStyle(
                                            fontSize: 10.5,
                                            color: theme.secondaryTextColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    widget.somenteLeitura
                                        ? Icons.info_outline_rounded
                                        : Icons.edit_outlined,
                                    size: 14,
                                    color: theme.secondaryTextColor,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),

                      // Linha indicadora da hora atual (se for hoje)
                      if (ehHoje)
                        Positioned(
                          top: topAgora,
                          left: _larguraColunaHora - 4,
                          right: 0,
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: theme.dangerColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              Expanded(
                                child: Container(
                                  height: 1.5,
                                  color: theme.dangerColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardEventoCompacto(
    ({CursoAutogerido curso, EventoCalendarioCurso ev}) item,
  ) {
    final theme = widget.theme;
    final d = item.ev.dataHoraInicio;
    final dataFmt =
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} às ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

    return InkWell(
      onTap: () {
        setState(() {
          _diaSelecionado = DateTime(d.year, d.month, d.day);
          _visaoDia24h = true;
        });
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.cardBackgroundColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: theme.borderColor),
        ),
        child: Row(
          children: [
            Icon(
              Icons.event_available_outlined,
              size: 18,
              color: theme.textColor,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.ev.titulo,
                    style: theme.getTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  Text(
                    '${item.curso.titulo} • $dataFmt • ${_rotuloTipo(item.ev.tipo)}',
                    style: theme.getTextStyle(
                      fontSize: 11,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: theme.secondaryTextColor,
            ),
          ],
        ),
      ),
    );
  }
}

class _PillModo extends StatelessWidget {
  final AppTheme theme;
  final String rotulo;
  final IconData icone;
  final bool ativo;
  final VoidCallback onTap;

  const _PillModo({
    required this.theme,
    required this.rotulo,
    required this.icone,
    required this.ativo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: ativo
              ? theme.buttonColor.withValues(alpha: 0.16)
              : theme.backgroundColor.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: ativo
                ? theme.textColor.withValues(alpha: 0.7)
                : theme.borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icone,
              size: 14,
              color: ativo ? theme.textColor : theme.secondaryTextColor,
            ),
            const SizedBox(width: 5),
            Text(
              rotulo,
              style: theme.getTextStyle(
                fontSize: 11.5,
                fontWeight: ativo ? FontWeight.bold : FontWeight.w500,
                color: ativo ? theme.textColor : theme.secondaryTextColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
