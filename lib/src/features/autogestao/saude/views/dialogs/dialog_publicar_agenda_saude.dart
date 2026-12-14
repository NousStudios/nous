import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/saude/models/consulta_saude.dart';
import 'package:nous/src/features/autogestao/saude/services/saude_service.dart';

/// Modal modular para o Médico publicar uma nova agenda/plantão na Saúde.
class DialogPublicarAgendaSaude extends StatefulWidget {
  final AppTheme theme;
  final PrestadorServicoPublico medico;

  const DialogPublicarAgendaSaude({
    super.key,
    required this.theme,
    required this.medico,
  });

  static Future<bool?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required PrestadorServicoPublico medico,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (_) => DialogPublicarAgendaSaude(theme: theme, medico: medico),
    );
  }

  @override
  State<DialogPublicarAgendaSaude> createState() =>
      _DialogPublicarAgendaSaudeState();
}

class _DialogPublicarAgendaSaudeState extends State<DialogPublicarAgendaSaude> {
  late final TextEditingController _espCtrl;
  final _horCtrl = TextEditingController(text: 'Seg a Sex • 08h às 12h');
  final _valorCtrl = TextEditingController();
  var _modalidade = ModalidadeAtendimentoSaude.presencial;
  var _fin = ModeloFinanciamentoCurso.gratuitoVoluntario;
  String? _erro;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    _espCtrl = TextEditingController(
      text: widget.medico.especialidade.isNotEmpty
          ? widget.medico.especialidade
          : 'Clínica Geral',
    );
  }

  @override
  void dispose() {
    _espCtrl.dispose();
    _horCtrl.dispose();
    _valorCtrl.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_espCtrl.text.trim().isEmpty || _horCtrl.text.trim().isEmpty) {
      setState(() => _erro = 'Informe a especialidade e os dias/horários.');
      return;
    }
    setState(() {
      _salvando = true;
      _erro = null;
    });
    try {
      final agora = DateTime.now();
      final valor = double.tryParse(
            _valorCtrl.text.trim().replaceAll('.', '').replaceAll(',', '.'),
          ) ??
          0.0;
      await SaudeService.salvarAgenda(
        AgendaDisponibilidadeSaude(
          id: 'ag_${agora.microsecondsSinceEpoch}',
          medicoCpf: widget.medico.cpf,
          medicoNome: widget.medico.nome,
          perfilProfissionalId: widget.medico.perfilProfissionalId,
          perfilProfissionalNome: widget.medico.perfilProfissionalNome,
          especialidade: _espCtrl.text.trim(),
          crmRegistro: widget.medico.numeroRegistroOficial,
          diasHorariosResumo: _horCtrl.text.trim(),
          modalidade: _modalidade,
          modeloFinanciamento: _fin,
          pastaFinanciadoraId: widget.medico.pastaFinanciadoraId,
          pastaFinanciadoraNome: widget.medico.pastaFinanciadoraNome,
          valorConsulta: valor < 0 ? 0.0 : valor,
          criadaEm: agora,
          atualizadaEm: agora,
        ),
        registrarNoCargo: true,
      );
      if (mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    return DialogPadraoNous(
      theme: theme,
      maxWidth: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Publicar Agenda / Plantão',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 12),
          ThemedTextField(
            theme: theme,
            controller: _espCtrl,
            label: 'Especialidade',
            obrigatorio: true,
          ),
          const SizedBox(height: 10),
          ThemedTextField(
            theme: theme,
            controller: _horCtrl,
            label: 'Dias e horários disponíveis',
            obrigatorio: true,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ModalidadeAtendimentoSaude.values.map((m) {
              final sel = _modalidade == m;
              return CardHoverNous(
                theme: theme,
                selecionado: sel,
                borderRadius: 10,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                onTap: () => setState(() => _modalidade = m),
                child: Text(
                  m == ModalidadeAtendimentoSaude.teleconsulta
                      ? 'Teleconsulta'
                      : 'Presencial',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.textColor,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ModeloFinanciamentoCurso.values.map((f) {
              final sel = _fin == f;
              final label = switch (f) {
                ModeloFinanciamentoCurso.gratuitoVoluntario => 'Gratuito',
                ModeloFinanciamentoCurso.financiadoPasta => 'Pasta Social',
                ModeloFinanciamentoCurso.pagoDireto => 'Particular',
                ModeloFinanciamentoCurso.misto => 'Misto',
              };
              return CardHoverNous(
                theme: theme,
                selecionado: sel,
                borderRadius: 10,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                onTap: () => setState(() => _fin = f),
                child: Text(
                  label,
                  style: theme.getTextStyle(
                    fontSize: 11.5,
                    color: theme.textColor,
                  ),
                ),
              );
            }).toList(),
          ),
          if (_fin == ModeloFinanciamentoCurso.pagoDireto ||
              _fin == ModeloFinanciamentoCurso.misto) ...[
            const SizedBox(height: 10),
            ThemedTextField(
              theme: theme,
              controller: _valorCtrl,
              label: 'Valor da consulta (R\$)',
              tipoDeTeclado:
                  const TextInputType.numberWithOptions(decimal: true),
            ),
          ],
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
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(
                  'Cancelar',
                  style: theme.getTextStyle(color: theme.secondaryTextColor),
                ),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: theme.buttonColor,
                  foregroundColor: theme.buttonTextColor,
                ),
                onPressed: _salvando ? null : _salvar,
                child: Text(
                  _salvando ? 'Publicando...' : 'Publicar',
                  style: theme.getTextStyle(color: theme.buttonTextColor),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
