import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/autogestao/saude/models/consulta_saude.dart';
import 'package:nous/src/features/autogestao/saude/services/saude_service.dart';
import 'package:nous/src/features/autogestao/services/sigilo_e2ee_service.dart';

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

  String? _erro;
  bool _temCampoProtegido = false;

  String _valorEditavel(String raw) {
    if (SigiloE2eeService.ehValorProtegidoNaoDecifrado(raw)) {
      _temCampoProtegido = true;
      return '';
    }
    return raw;
  }

  @override
  void initState() {
    super.initState();
    final d = widget.consulta.dadosClinicos;
    _anamneseCtrl.text = _valorEditavel(d.anamnese);
    _diagnosticoCtrl.text = _valorEditavel(d.diagnostico);
    _receitaCtrl.text = _valorEditavel(d.prescricaoReceita);
    _encaminhamentoCtrl.text = _valorEditavel(d.encaminhamento);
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
    if (_temCampoProtegido) {
      setState(() {
        _erro =
            'Chave de sigilo indisponível para abrir o prontuário existente. Sincronize o dispositivo antes de editar para evitar sobrescrever dados.';
      });
      return;
    }
    setState(() {
      _salvando = true;
      _erro = null;
    });
    try {
      final res = await SaudeService.concluirAtendimentoComProntuario(
        consultaId: widget.consulta.id,
        anamnese: _anamneseCtrl.text.trim(),
        diagnostico: _diagnosticoCtrl.text.trim(),
        prescricaoReceita: _receitaCtrl.text.trim(),
        encaminhamento: _encaminhamentoCtrl.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(res);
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
          if (_erro != null) ...[
            const SizedBox(height: 8),
            Text(
              _erro!,
              style: theme.getTextStyle(fontSize: 12, color: theme.dangerColor),
            ),
          ],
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
