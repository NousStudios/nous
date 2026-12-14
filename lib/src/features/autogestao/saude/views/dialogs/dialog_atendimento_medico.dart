import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/autogestao/saude/models/consulta_saude.dart';
import 'package:nous/src/features/autogestao/saude/services/saude_service.dart';

/// Modal de atendimento clínico para o Médico registrar anamnese, diagnóstico,
/// prescrição/receita e encaminhamento sob sigilo estrito e concluir a consulta.
class DialogAtendimentoMedico extends StatefulWidget {
  final AppTheme theme;
  final ConsultaSaude consulta;

  const DialogAtendimentoMedico({
    super.key,
    required this.theme,
    required this.consulta,
  });

  static Future<ConsultaSaude?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required ConsultaSaude consulta,
  }) {
    return showDialog<ConsultaSaude>(
      context: context,
      builder: (_) => DialogAtendimentoMedico(theme: theme, consulta: consulta),
    );
  }

  @override
  State<DialogAtendimentoMedico> createState() =>
      _DialogAtendimentoMedicoState();
}

class _DialogAtendimentoMedicoState extends State<DialogAtendimentoMedico> {
  final _anamneseCtrl = TextEditingController();
  final _diagnosticoCtrl = TextEditingController();
  final _receitaCtrl = TextEditingController();
  final _encaminhamentoCtrl = TextEditingController();
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    final d = widget.consulta.dadosClinicos;
    _anamneseCtrl.text = d.anamnese;
    _diagnosticoCtrl.text = d.diagnostico;
    _receitaCtrl.text = d.prescricaoReceita;
    _encaminhamentoCtrl.text = d.encaminhamento;
  }

  @override
  void dispose() {
    _anamneseCtrl.dispose();
    _diagnosticoCtrl.dispose();
    _receitaCtrl.dispose();
    _encaminhamentoCtrl.dispose();
    super.dispose();
  }

  Future<void> _concluir() async {
    setState(() => _salvando = true);
    final res = await SaudeService.concluirAtendimentoComProntuario(
      consultaId: widget.consulta.id,
      anamnese: _anamneseCtrl.text.trim(),
      diagnostico: _diagnosticoCtrl.text.trim(),
      prescricaoReceita: _receitaCtrl.text.trim(),
      encaminhamento: _encaminhamentoCtrl.text.trim(),
    );
    if (mounted) Navigator.of(context).pop(res);
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final c = widget.consulta;

    return DialogPadraoNous(
      theme: theme,
      maxWidth: 520,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Atendimento Sigiloso — ${c.pacienteNome}',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Queixa inicial: ${c.dadosClinicos.motivoQueixa}',
            style: theme.getTextStyle(
              fontSize: 12.5,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 12),
          ThemedTextField(
            theme: theme,
            controller: _anamneseCtrl,
            label: 'Anamnese / Avaliação clínica (sigilosa)',
            linhas: 3,
          ),
          const SizedBox(height: 10),
          ThemedTextField(
            theme: theme,
            controller: _diagnosticoCtrl,
            label: 'Hipótese diagnóstica / Conduta (sigilosa)',
            linhas: 2,
          ),
          const SizedBox(height: 10),
          ThemedTextField(
            theme: theme,
            controller: _receitaCtrl,
            label: 'Receita / Prescrição de medicamentos (sigilosa)',
            linhas: 3,
          ),
          const SizedBox(height: 10),
          ThemedTextField(
            theme: theme,
            controller: _encaminhamentoCtrl,
            label: 'Encaminhamento ou exames solicitados (opcional)',
            linhas: 2,
          ),
          const SizedBox(height: 10),
          Text(
            'Ao concluir, sua Timeline de Cargos registrará o atendimento realizado sem expor nenhum dado clínico ou nome do paciente.',
            style: theme.getTextStyle(
              fontSize: 11,
              color: theme.secondaryTextColor,
            ),
          ),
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
                onPressed: _salvando ? null : _concluir,
                child: Text(
                  _salvando ? 'Concluindo...' : 'Concluir Atendimento',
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
