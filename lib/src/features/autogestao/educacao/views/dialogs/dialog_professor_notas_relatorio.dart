import 'package:flutter/material.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';

/// Modais auxiliares de notas privadas, relatório coletivo e nota pessoal do aluno.
class DialogProfessorNotasRelatorio {
  DialogProfessorNotasRelatorio._();

  static Future<void> lancarNotaPrivada(
    BuildContext context, {
    required AppTheme theme,
    required CursoAutogerido curso,
    required String alunoCpf,
    required String alunoNome,
  }) async {
    final ativCtrl = TextEditingController();
    final notaCtrl = TextEditingController();
    final parecerCtrl = TextEditingController();
    String? erro;

    await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => DialogPadraoNous(
          theme: theme,
          maxWidth: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Lançar Nota Privada — $alunoNome',
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Visível apenas para você e para o(a) aluno(a).',
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 11.5,
                  color: theme.secondaryTextColor,
                ),
              ),
              const SizedBox(height: 12),
              ThemedTextField(
                theme: theme,
                controller: ativCtrl,
                label: 'Atividade / Avaliação',
                obrigatorio: true,
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: notaCtrl,
                label: 'Nota (0 a 10)',
                tipoDeTeclado:
                    const TextInputType.numberWithOptions(decimal: true),
                obrigatorio: true,
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: parecerCtrl,
                label: 'Parecer pedagógico',
                linhas: 2,
              ),
              if (erro != null) ...[
                const SizedBox(height: 8),
                Text(
                  erro!,
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.dangerColor,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: Text(
                      'Cancelar',
                      style: theme.getTextStyle(
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: theme.buttonColor,
                      foregroundColor: theme.buttonTextColor,
                    ),
                    onPressed: () async {
                      final parsed = double.tryParse(
                        notaCtrl.text.trim().replaceAll(',', '.'),
                      );
                      if (ativCtrl.text.trim().isEmpty ||
                          parsed == null ||
                          parsed < 0 ||
                          parsed > 10) {
                        setStateDialog(
                          () => erro = 'Informe a atividade e uma nota válida de 0 a 10.',
                        );
                        return;
                      }
                      try {
                        await EducacaoService.lancarNotaAluno(
                          cursoId: curso.id,
                          alunoCpf: alunoCpf,
                          alunoNome: alunoNome,
                          tituloAtividade: ativCtrl.text.trim(),
                          nota: parsed.clamp(0.0, 10.0),
                          parecerProfessor: parecerCtrl.text.trim(),
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      } catch (e) {
                        if (ctx.mounted) {
                          setStateDialog(() => erro = e.toString());
                        }
                      }
                    },
                    child: Text(
                      'Salvar Nota',
                      style: theme.getTextStyle(color: theme.buttonTextColor),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    ativCtrl.dispose();
    notaCtrl.dispose();
    parecerCtrl.dispose();
  }

  static Future<void> publicarRelatorio(
    BuildContext context, {
    required AppTheme theme,
    required String cursoId,
    RelatorioTurmaCurso? existente,
  }) async {
    final tituloCtrl = TextEditingController(text: existente?.titulo ?? '');
    final resumoCtrl = TextEditingController(text: existente?.resumo ?? '');
    String? erro;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => DialogPadraoNous(
          theme: theme,
          maxWidth: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                existente == null
                    ? 'Publicar Relatório da Turma'
                    : 'Editar Relatório da Turma',
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 12),
              ThemedTextField(
                theme: theme,
                controller: tituloCtrl,
                label: 'Título do relatório',
                obrigatorio: true,
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: resumoCtrl,
                label: 'Resumo coletivo de progresso (sem expor notas privadas)',
                linhas: 4,
                obrigatorio: true,
              ),
              if (erro != null) ...[
                const SizedBox(height: 8),
                Text(
                  erro!,
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.dangerColor,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: Text(
                      'Cancelar',
                      style: theme.getTextStyle(
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: theme.buttonColor,
                      foregroundColor: theme.buttonTextColor,
                    ),
                    onPressed: () {
                      if (tituloCtrl.text.trim().isEmpty ||
                          resumoCtrl.text.trim().isEmpty) {
                        setStateDialog(
                          () => erro = 'Preencha o título e o resumo.',
                        );
                        return;
                      }
                      Navigator.of(ctx).pop(true);
                    },
                    child: Text(
                      existente == null ? 'Publicar' : 'Salvar',
                      style: theme.getTextStyle(color: theme.buttonTextColor),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (ok == true) {
      if (existente != null) {
        await EducacaoService.atualizarRelatorioTurma(
          cursoId: cursoId,
          relatorioAtualizado: RelatorioTurmaCurso(
            id: existente.id,
            titulo: tituloCtrl.text.trim(),
            resumo: resumoCtrl.text.trim(),
            autorNome: existente.autorNome,
            data: existente.data,
          ),
        );
      } else {
        await EducacaoService.publicarRelatorioTurma(
          cursoId: cursoId,
          titulo: tituloCtrl.text.trim(),
          resumo: resumoCtrl.text.trim(),
        );
      }
    }
    tituloCtrl.dispose();
    resumoCtrl.dispose();
  }

  /// Chave soberana da anotação pessoal do professor sobre um aluno específico.
  static String chaveNotaPessoalAluno({
    required String professorCpf,
    required String cursoId,
    required String alunoCpf,
  }) {
    final profNorm = ValidadoresDocumentosBr.normalizarCpf(professorCpf);
    final alunoNorm = ValidadoresDocumentosBr.normalizarCpf(alunoCpf);
    return 'nota_pessoal_prof_${profNorm}_${cursoId}_$alunoNorm';
  }

  /// Abre diálogo para o professor criar/editar uma anotação estritamente pessoal
  /// sobre o aluno (salva no cofre soberano do professor, nunca visível ao aluno).
  static Future<String?> editarNotaPessoalAluno(
    BuildContext context, {
    required AppTheme theme,
    required String professorCpf,
    required String cursoId,
    required String alunoCpf,
    required String alunoNome,
  }) async {
    final chave = chaveNotaPessoalAluno(
      professorCpf: professorCpf,
      cursoId: cursoId,
      alunoCpf: alunoCpf,
    );
    final atual = (await PreferenciasSoberanasService.obterTexto(chave)) ?? '';
    if (!context.mounted) return null;

    final ctrl = TextEditingController(text: atual);
    final salvar = await showDialog<bool>(
      context: context,
      builder: (ctx) => DialogPadraoNous(
        theme: theme,
        maxWidth: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Nota Pessoal — $alunoNome',
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.bold,
                color: theme.textColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Anotação privada visível apenas para você (não é compartilhada com o aluno).',
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 11.5,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 12),
            ThemedTextField(
              theme: theme,
              controller: ctrl,
              label: 'Anotações sobre desempenho, dúvidas ou observações...',
              linhas: 5,
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: Text(
                    'Cancelar',
                    style: theme.getTextStyle(color: theme.secondaryTextColor),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: theme.buttonColor,
                    foregroundColor: theme.buttonTextColor,
                  ),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: Text(
                    'Salvar Nota',
                    style: theme.getTextStyle(color: theme.buttonTextColor),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    final textoFinal = ctrl.text.trim();
    ctrl.dispose();
    if (salvar == true) {
      await PreferenciasSoberanasService.salvarTexto(chave, textoFinal);
      return textoFinal;
    }
    return null;
  }
}
