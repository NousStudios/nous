import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/dialog_calendario_nous.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';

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
    ModuloCurso? existente,
  }) async {
    final tituloCtrl = TextEditingController(text: existente?.titulo ?? '');
    final descCtrl = TextEditingController(text: existente?.descricao ?? '');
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
                existente == null ? 'Novo Módulo' : 'Editar Módulo',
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
                      existente == null ? 'Adicionar' : 'Salvar',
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
      if (existente != null) {
        await EducacaoService.atualizarModulo(
          cursoId: cursoId,
          moduloId: existente.id,
          titulo: tituloCtrl.text.trim(),
          descricao: descCtrl.text.trim(),
        );
      } else {
        await EducacaoService.adicionarModulo(
          cursoId: cursoId,
          titulo: tituloCtrl.text.trim(),
          descricao: descCtrl.text.trim(),
        );
      }
    }
    tituloCtrl.dispose();
    descCtrl.dispose();
  }

  static Future<void> adicionarAula(
    BuildContext context, {
    required AppTheme theme,
    required String cursoId,
    required String moduloId,
    AulaCurso? existente,
  }) async {
    final tituloCtrl = TextEditingController(text: existente?.titulo ?? '');
    final conteudoCtrl =
        TextEditingController(text: existente?.conteudoTexto ?? '');
    final duracaoCtrl = TextEditingController(
      text: (existente?.duracaoMinutos ?? 25).toString(),
    );
    var tipo = existente?.tipoMidia ?? TipoMidiaAula.texto;
    String caminhoMidia = existente?.caminhoMidia ?? '';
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
                existente == null ? 'Nova Aula' : 'Editar Aula',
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
                      t.rotulo,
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
                    var caminhoFinal = salvo ?? arq.path;
                    if (salvo != null) {
                      try {
                        final enviado = await ClienteRedeLocal()
                            .enviarAnexoRemoto(
                          salvo,
                          subpasta: 'aulas_educacao',
                        );
                        if (enviado.isNotEmpty) caminhoFinal = enviado;
                      } catch (_) {}
                    }
                    if (!ctx.mounted) return;
                    setStateDialog(() => caminhoMidia = caminhoFinal);
                  },
                  icon: const Icon(Icons.upload_file_outlined, size: 16),
                  label: Text(
                    caminhoMidia.isEmpty
                        ? 'Anexar arquivo (${tipo.rotulo})'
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
      final duracao = int.tryParse(duracaoCtrl.text.trim()) ?? 25;
      if (existente != null) {
        await EducacaoService.atualizarAula(
          cursoId: cursoId,
          moduloId: moduloId,
          aulaAtualizada: existente.copyWith(
            titulo: tituloCtrl.text.trim(),
            tipoMidia: tipo,
            conteudoTexto: conteudoCtrl.text.trim(),
            caminhoMidia: caminhoMidia,
            duracaoMinutos: duracao,
          ),
        );
      } else {
        await EducacaoService.adicionarAula(
          cursoId: cursoId,
          moduloId: moduloId,
          titulo: tituloCtrl.text.trim(),
          tipoMidia: tipo,
          conteudoTexto: conteudoCtrl.text.trim(),
          caminhoMidia: caminhoMidia,
          duracaoMinutos: duracao,
        );
      }
    }
    tituloCtrl.dispose();
    conteudoCtrl.dispose();
    duracaoCtrl.dispose();
  }

  static Future<void> agendarEvento(
    BuildContext context, {
    required AppTheme theme,
    required String cursoId,
    EventoCalendarioCurso? existente,
    DateTime? dataHoraInicial,
  }) async {
    final tituloCtrl = TextEditingController(text: existente?.titulo ?? '');
    final descCtrl = TextEditingController(text: existente?.descricao ?? '');
    var tipo = existente?.tipo ?? TipoEventoCalendarioCurso.aulaAoVivo;
    var data = existente?.dataHoraInicio ??
        dataHoraInicial ??
        DateTime.now().add(const Duration(days: 1));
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
                  final escolhida = await DialogCalendarioNous.selecionarData(
                    ctx,
                    theme: theme,
                    dataInicial: data,
                    primeiraData: DateTime.now(),
                    ultimaData: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (escolhida == null || !ctx.mounted) return;
                  final hora = await DialogCalendarioNous.selecionarHora(
                    ctx,
                    theme: theme,
                    horaInicial: TimeOfDay.fromDateTime(data),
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
                      existente == null ? 'Publicar na Agenda' : 'Salvar Evento',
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
      if (existente != null) {
        await EducacaoService.atualizarEventoCalendario(
          cursoId: cursoId,
          eventoAtualizado: EventoCalendarioCurso(
            id: existente.id,
            titulo: tituloCtrl.text.trim(),
            descricao: descCtrl.text.trim(),
            dataHoraInicio: data,
            duracaoMinutos: existente.duracaoMinutos,
            tipo: tipo,
          ),
        );
      } else {
        await EducacaoService.adicionarEventoCalendario(
          cursoId: cursoId,
          titulo: tituloCtrl.text.trim(),
          descricao: descCtrl.text.trim(),
          dataHoraInicio: data,
          tipo: tipo,
        );
      }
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
