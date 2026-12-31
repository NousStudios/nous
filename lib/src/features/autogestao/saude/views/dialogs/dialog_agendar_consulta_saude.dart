import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/dialog_calendario_nous.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/autogestao/saude/models/consulta_saude.dart';
import 'package:nous/src/features/autogestao/saude/services/saude_service.dart';

/// Modal para o Paciente agendar consulta presencial ou teleconsulta,
/// com proteção explícita de sigilo sobre a queixa clínica.
class DialogAgendarConsultaSaude extends StatefulWidget {
  final AppTheme theme;
  final AgendaDisponibilidadeSaude agenda;
  final String pacienteCpf;
  final String pacienteNome;

  const DialogAgendarConsultaSaude({
    super.key,
    required this.theme,
    required this.agenda,
    required this.pacienteCpf,
    required this.pacienteNome,
  });

  static Future<ConsultaSaude?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required AgendaDisponibilidadeSaude agenda,
    required String pacienteCpf,
    required String pacienteNome,
  }) {
    return showDialog<ConsultaSaude>(
      context: context,
      builder: (_) => DialogAgendarConsultaSaude(
        theme: theme,
        agenda: agenda,
        pacienteCpf: pacienteCpf,
        pacienteNome: pacienteNome,
      ),
    );
  }

  @override
  State<DialogAgendarConsultaSaude> createState() =>
      _DialogAgendarConsultaSaudeState();
}

class _DialogAgendarConsultaSaudeState
    extends State<DialogAgendarConsultaSaude> {
  final _queixaCtrl = TextEditingController();
  late ModalidadeAtendimentoSaude _modalidade;
  DateTime _dataHora = DateTime.now().add(const Duration(days: 1));
  String? _erro;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    _modalidade = widget.agenda.modalidade;
  }

  @override
  void dispose() {
    _queixaCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmar() async {
    if (_queixaCtrl.text.trim().length < 5) {
      setState(
        () => _erro = 'Descreva brevemente o motivo da consulta (mín. 5 caracteres).',
      );
      return;
    }
    setState(() {
      _salvando = true;
      _erro = null;
    });
    try {
      final criada = await SaudeService.agendarConsulta(
        agenda: widget.agenda,
        pacienteCpf: widget.pacienteCpf,
        pacienteNome: widget.pacienteNome,
        dataHoraAgendada: _dataHora,
        modalidade: _modalidade,
        motivoQueixa: _queixaCtrl.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(criada);
    } catch (e) {
      if (mounted) {
        setState(() {
          _salvando = false;
          _erro = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final a = widget.agenda;

    return DialogPadraoNous(
      theme: theme,
      maxWidth: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Agendar Consulta — ${a.especialidade}',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${a.medicoNome}${a.crmRegistro.isNotEmpty ? ' • ${a.crmRegistro}' : ''}${a.perfilProfissionalNome.isNotEmpty ? '\n${a.perfilProfissionalNome}' : ''}',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 12,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.backgroundColor.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: theme.borderColor.withValues(alpha: 0.55),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.lock_outline, size: 16, color: theme.textColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sigilo médico garantido: sua queixa, prontuário e receita são visíveis somente para você e o(a) profissional.',
                    style: theme.getTextStyle(
                      fontSize: 11.5,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ModalidadeAtendimentoSaude.values.map((m) {
              final sel = _modalidade == m;
              return CardHoverNous(
                theme: theme,
                selecionado: sel,
                borderRadius: 10,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                onTap: () => setState(() => _modalidade = m),
                child: Text(
                  m == ModalidadeAtendimentoSaude.teleconsulta
                      ? 'Teleconsulta (Vídeo)'
                      : 'Presencial',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    fontWeight: sel ? FontWeight.bold : FontWeight.normal,
                    color: theme.textColor,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: theme.textColor,
              side: BorderSide(color: theme.borderColor),
            ),
            onPressed: () async {
              final d = await DialogCalendarioNous.selecionarData(
                context,
                theme: theme,
                dataInicial: _dataHora,
                primeiraData: DateTime.now(),
                ultimaData: DateTime.now().add(const Duration(days: 180)),
              );
              if (d == null || !context.mounted) return;
              final h = await DialogCalendarioNous.selecionarHora(
                context,
                theme: theme,
                horaInicial: TimeOfDay.fromDateTime(_dataHora),
              );
              if (!mounted) return;
              setState(() {
                _dataHora = DateTime(
                  d.year,
                  d.month,
                  d.day,
                  h?.hour ?? _dataHora.hour,
                  h?.minute ?? _dataHora.minute,
                );
              });
            },
            icon: const Icon(Icons.calendar_today_outlined, size: 16),
            label: Text(
              'Data: ${_dataHora.day.toString().padLeft(2, '0')}/${_dataHora.month.toString().padLeft(2, '0')}/${_dataHora.year} às ${_dataHora.hour.toString().padLeft(2, '0')}:${_dataHora.minute.toString().padLeft(2, '0')}',
              style: theme.getTextStyle(fontSize: 12, color: theme.textColor),
            ),
          ),
          const SizedBox(height: 10),
          ThemedTextField(
            theme: theme,
            controller: _queixaCtrl,
            label: 'Motivo / sintomas iniciais (sigiloso)',
            linhas: 3,
            obrigatorio: true,
          ),
          if (_erro != null) ...[
            const SizedBox(height: 8),
            Text(
              _erro!,
              style: theme.getTextStyle(fontSize: 12, color: theme.dangerColor),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'Cancelar',
                  style: theme.getTextStyle(color: theme.secondaryTextColor),
                ),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: theme.buttonColor,
                  foregroundColor: theme.buttonTextColor,
                  side: BorderSide(color: theme.borderColor),
                ),
                onPressed: _salvando ? null : _confirmar,
                child: Text(
                  _salvando ? 'Agendando...' : 'Confirmar Agendamento',
                  style: theme.getTextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: theme.buttonTextColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
