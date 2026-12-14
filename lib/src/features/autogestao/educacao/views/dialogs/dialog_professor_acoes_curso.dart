import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';

/// Modais auxiliares do painel do Professor (módulo, aula com seletor de mídia,
/// evento de calendário com data+hora, nota privada e relatório coletivo).
class DialogProfessorAcoesCurso {
  DialogProfessorAcoesCurso._();

  static String _rotuloEvento(TipoEventoCalendarioCurso t) => switch (t) {
        TipoEventoCalendarioCurso.aulaAoVivo => 'Aula ao Vivo',
        TipoEventoCalendarioCurso.atividade => 'Atividade / Entrega',
        TipoEventoCalendarioCurso.avaliacao => 'Avaliação',
        TipoEventoCalendarioCurso.plantaoDuvidas => 'Plantão de Dúvidas',
      };

  static Future<void> adicionarModulo(
    BuildContext context, {
    required AppTheme theme,
    required String cursoId,
  }) async {
    final tituloCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String? erro;
    final ok = await showDialog<bool>(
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
                'Novo Módulo',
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
                label: 'Título do módulo',
                obrigatorio: true,
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: descCtrl,
                label: 'Descrição (opcional)',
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
                    onPressed: () {
                      if (tituloCtrl.text.trim().isEmpty) {
                        setStateDialog(() => erro = 'Informe o título.');
                        return;
                      }
                      Navigator.of(ctx).pop(true);
                    },
                    child: Text(
                      'Adicionar',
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
    if (ok == true && tituloCtrl.text.trim().isNotEmpty) {
      await EducacaoService.adicionarModulo(
        cursoId: cursoId,
        titulo: tituloCtrl.text.trim(),
        descricao: descCtrl.text.trim(),
      );
    }
    tituloCtrl.dispose();
    descCtrl.dispose();
  }

  static Future<void> adicionarAula(
    BuildContext context, {
    required AppTheme theme,
    required String cursoId,
    required String moduloId,
  }) async {
    final tituloCtrl = TextEditingController();
    final conteudoCtrl = TextEditingController();
    final duracaoCtrl = TextEditingController(text: '25');
    var tipo = TipoMidiaAula.texto;
    String caminhoMidia = '';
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
                'Nova Aula',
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
                label: 'Título da aula',
                obrigatorio: true,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: TipoMidiaAula.values.map((t) {
                  final sel = tipo == t;
                  return CardHoverNous(
                    theme: theme,
                    selecionado: sel,
                    borderRadius: 10,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    onTap: () => setStateDialog(() => tipo = t),
                    child: Text(
                      t.name.toUpperCase(),
                      style: theme.getTextStyle(
                        fontSize: 11,
                        fontWeight: sel ? FontWeight.bold : FontWeight.normal,
                        color: theme.textColor,
                      ),
                    ),
                  );
                }).toList(),
              ),
              if (tipo == TipoMidiaAula.pdf ||
                  tipo == TipoMidiaAula.video ||
                  tipo == TipoMidiaAula.audio) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.textColor,
                    side: BorderSide(color: theme.borderColor),
                  ),
                  onPressed: () async {
                    final exts = switch (tipo) {
                      TipoMidiaAula.pdf => const ['pdf'],
                      TipoMidiaAula.video => const ['mp4', 'mov', 'webm', 'mkv'],
                      TipoMidiaAula.audio => const ['mp3', 'wav', 'm4a', 'ogg'],
                      _ => const ['pdf', 'mp4', 'mp3'],
                    };
                    final arq = await openFile(
                      acceptedTypeGroups: [
                        XTypeGroup(label: 'Mídia da Aula', extensions: exts),
                      ],
                    );
                    if (arq == null || !ctx.mounted) return;
                    final salvo = await ImagemService.salvarAnexoLocal(
                      arq.path,
                      'aulas_educacao',
                    );
                    if (!ctx.mounted) return;
                    setStateDialog(() => caminhoMidia = salvo ?? arq.path);
                  },
                  icon: const Icon(Icons.upload_file_outlined, size: 16),
                  label: Text(
                    caminhoMidia.isEmpty
                        ? 'Anexar arquivo (${tipo.name.toUpperCase()})'
                        : 'Arquivo anexado ✓',
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.textColor,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: duracaoCtrl,
                label: 'Duração estimada (minutos)',
                tipoDeTeclado: TextInputType.number,
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: conteudoCtrl,
                label: 'Conteúdo / roteiro / resumo da aula',
                linhas: 4,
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
                      if (tituloCtrl.text.trim().isEmpty) {
                        setStateDialog(() => erro = 'Informe o título da aula.');
                        return;
                      }
                      Navigator.of(ctx).pop(true);
                    },
                    child: Text(
                      'Salvar Aula',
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
    if (ok == true && tituloCtrl.text.trim().isNotEmpty) {
      await EducacaoService.adicionarAula(
        cursoId: cursoId,
        moduloId: moduloId,
        titulo: tituloCtrl.text.trim(),
        tipoMidia: tipo,
        conteudoTexto: conteudoCtrl.text.trim(),
        caminhoMidia: caminhoMidia,
        duracaoMinutos: int.tryParse(duracaoCtrl.text.trim()) ?? 25,
      );
    }
    tituloCtrl.dispose();
    conteudoCtrl.dispose();
    duracaoCtrl.dispose();
  }

  static Future<void> agendarEvento(
    BuildContext context, {
    required AppTheme theme,
    required String cursoId,
  }) async {
    final tituloCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    var tipo = TipoEventoCalendarioCurso.aulaAoVivo;
    var data = DateTime.now().add(const Duration(days: 1));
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
                'Transmitir Evento no Calendário',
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
                label: 'Título (ex.: Aula ao vivo — Módulo 1)',
                obrigatorio: true,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: TipoEventoCalendarioCurso.values.map((t) {
                  final sel = tipo == t;
                  return CardHoverNous(
                    theme: theme,
                    selecionado: sel,
                    borderRadius: 10,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    onTap: () => setStateDialog(() => tipo = t),
                    child: Text(
                      _rotuloEvento(t),
                      style: theme.getTextStyle(
                        fontSize: 11.5,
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
                  final escolhida = await showDatePicker(
                    context: ctx,
                    initialDate: data,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (escolhida == null || !ctx.mounted) return;
                  final hora = await showTimePicker(
                    context: ctx,
                    initialTime: TimeOfDay.fromDateTime(data),
                  );
                  if (!ctx.mounted) return;
                  setStateDialog(() {
                    data = DateTime(
                      escolhida.year,
                      escolhida.month,
                      escolhida.day,
                      hora?.hour ?? 19,
                      hora?.minute ?? 0,
                    );
                  });
                },
                icon: const Icon(Icons.calendar_today_outlined, size: 16),
                label: Text(
                  'Data: ${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}/${data.year} às ${data.hour.toString().padLeft(2, '0')}:${data.minute.toString().padLeft(2, '0')}',
                  style: theme.getTextStyle(fontSize: 12, color: theme.textColor),
                ),
              ),
              const SizedBox(height: 10),
              ThemedTextField(
                theme: theme,
                controller: descCtrl,
                label: 'Instruções para a turma',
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
                    onPressed: () {
                      if (tituloCtrl.text.trim().isEmpty) {
                        setStateDialog(() => erro = 'Informe o título.');
                        return;
                      }
                      Navigator.of(ctx).pop(true);
                    },
                    child: Text(
                      'Publicar na Agenda',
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
    if (ok == true && tituloCtrl.text.trim().isNotEmpty) {
      await EducacaoService.adicionarEventoCalendario(
        cursoId: cursoId,
        titulo: tituloCtrl.text.trim(),
        descricao: descCtrl.text.trim(),
        dataHoraInicio: data,
        tipo: tipo,
      );
    }
    tituloCtrl.dispose();
    descCtrl.dispose();
  }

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

    final ok = await showDialog<bool>(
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
                    onPressed: () {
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
                      Navigator.of(ctx).pop(true);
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

    if (ok == true) {
      final nota =
          double.tryParse(notaCtrl.text.trim().replaceAll(',', '.')) ?? 0.0;
      await EducacaoService.lancarNotaAluno(
        cursoId: curso.id,
        alunoCpf: alunoCpf,
        alunoNome: alunoNome,
        tituloAtividade: ativCtrl.text.trim(),
        nota: nota.clamp(0.0, 10.0),
        parecerProfessor: parecerCtrl.text.trim(),
      );
    }
    ativCtrl.dispose();
    notaCtrl.dispose();
    parecerCtrl.dispose();
  }

  static Future<void> publicarRelatorio(
    BuildContext context, {
    required AppTheme theme,
    required String cursoId,
  }) async {
    final tituloCtrl = TextEditingController();
    final resumoCtrl = TextEditingController();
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
                'Publicar Relatório da Turma',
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
                      'Publicar',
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
      await EducacaoService.publicarRelatorioTurma(
        cursoId: cursoId,
        titulo: tituloCtrl.text.trim(),
        resumo: resumoCtrl.text.trim(),
      );
    }
    tituloCtrl.dispose();
    resumoCtrl.dispose();
  }
}
