import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/formatadores_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/educacao/views/dialogs/dialog_professor_acoes_curso.dart';

/// Seções modulares do Painel do Professor (Módulos/Aulas, Cronograma e Relatórios)
/// com exibição completa de descrições e ações de remoção com confirmação.
class PainelProfessorCursoSecoesWidget {
  PainelProfessorCursoSecoesWidget._();

  static Future<bool> confirmarRemocao(
    BuildContext context,
    AppTheme theme, {
    required String titulo,
    required String mensagem,
    String rotuloBotao = 'Remover',
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        title: Text(
          titulo,
          style: theme.getTextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        content: Text(
          mensagem,
          style: theme.getTextStyle(fontSize: 13, color: theme.textColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancelar',
              style: theme.getTextStyle(color: theme.secondaryTextColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              rotuloBotao,
              style: theme.getTextStyle(
                fontWeight: FontWeight.bold,
                color: theme.dangerColor,
              ),
            ),
          ),
        ],
      ),
    );
    return ok == true;
  }

  static List<Widget> buildModulos({
    required BuildContext context,
    required AppTheme theme,
    required CursoAutogerido curso,
  }) {
    if (curso.modulos.isEmpty) {
      return [
        EstadoVazioContainer(
          theme: theme,
          mensagem: 'Crie o primeiro módulo para estruturar as aulas.',
        ),
      ];
    }
    return curso.modulos.map((m) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: CardHoverNous(
          theme: theme,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${m.titulo} (${m.aulas.length} aula(s))',
                      style: theme.getTextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => DialogProfessorAcoesCurso.adicionarAula(
                      context,
                      theme: theme,
                      cursoId: curso.id,
                      moduloId: m.id,
                    ),
                    icon: Icon(Icons.add, size: 15, color: theme.textColor),
                    label: Text(
                      'Aula',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.textColor,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Excluir Módulo',
                    onPressed: () async {
                      final ok = await confirmarRemocao(
                        context,
                        theme,
                        titulo: 'Excluir Módulo',
                        mensagem:
                            'Remover o módulo "${m.titulo}" e todas as suas aulas?',
                        rotuloBotao: 'Excluir',
                      );
                      if (ok) {
                        await EducacaoService.removerModulo(
                          cursoId: curso.id,
                          moduloId: m.id,
                        );
                      }
                    },
                    icon: Icon(
                      Icons.delete_outline,
                      size: 18,
                      color: theme.dangerColor,
                    ),
                  ),
                ],
              ),
              if (m.descricao.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  m.descricao.trim(),
                  style: theme.getTextStyle(
                    fontSize: 12.5,
                    color: theme.secondaryTextColor,
                  ),
                ),
              ],
              for (final a in m.aulas)
                _buildCardAula(context, theme, curso, m, a),
            ],
          ),
        ),
      );
    }).toList();
  }

  static Widget _buildCardAula(
    BuildContext context,
    AppTheme theme,
    CursoAutogerido curso,
    ModuloCurso m,
    AulaCurso a,
  ) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: theme.borderColor.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '• ${a.titulo} (${a.tipoMidia.name.toUpperCase()} • ${a.duracaoMinutos} min)',
                  style: theme.getTextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: theme.textColor,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Excluir Aula',
                visualDensity: VisualDensity.compact,
                onPressed: () async {
                  final ok = await confirmarRemocao(
                    context,
                    theme,
                    titulo: 'Excluir Aula',
                    mensagem: 'Remover a aula "${a.titulo}"?',
                    rotuloBotao: 'Excluir',
                  );
                  if (ok) {
                    await EducacaoService.removerAula(
                      cursoId: curso.id,
                      moduloId: m.id,
                      aulaId: a.id,
                    );
                  }
                },
                icon: Icon(
                  Icons.delete_outline,
                  size: 16,
                  color: theme.dangerColor,
                ),
              ),
            ],
          ),
          if (a.conteudoTexto.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              a.conteudoTexto.trim(),
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.textColor,
              ),
            ),
          ],
          if (a.caminhoMidia.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Arquivo/Mídia: ${a.caminhoMidia.split(RegExp(r'[/\\]')).last}',
              style: theme.getTextStyle(
                fontSize: 11.5,
                color: theme.secondaryTextColor,
              ),
            ),
          ],
          if (a.conteudoTexto.trim().isNotEmpty ||
              a.caminhoMidia.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (a.conteudoTexto.trim().isNotEmpty)
                  TextButton.icon(
                    onPressed: () async {
                      final ok = await confirmarRemocao(
                        context,
                        theme,
                        titulo: 'Remover Texto da Aula',
                        mensagem:
                            'Limpar o texto/descrição da aula "${a.titulo}"?',
                      );
                      if (ok) {
                        await EducacaoService.atualizarAula(
                          cursoId: curso.id,
                          moduloId: m.id,
                          aulaAtualizada: a.copyWith(conteudoTexto: ''),
                        );
                      }
                    },
                    icon: Icon(
                      Icons.text_fields,
                      size: 14,
                      color: theme.dangerColor,
                    ),
                    label: Text(
                      'Remover Texto',
                      style: theme.getTextStyle(
                        fontSize: 11,
                        color: theme.dangerColor,
                      ),
                    ),
                  ),
                if (a.caminhoMidia.trim().isNotEmpty)
                  TextButton.icon(
                    onPressed: () async {
                      final ok = await confirmarRemocao(
                        context,
                        theme,
                        titulo: 'Remover Arquivo da Aula',
                        mensagem:
                            'Desvincular o arquivo/mídia da aula "${a.titulo}"?',
                      );
                      if (ok) {
                        await EducacaoService.atualizarAula(
                          cursoId: curso.id,
                          moduloId: m.id,
                          aulaAtualizada: a.copyWith(
                            caminhoMidia: '',
                            baixadoLocalmente: false,
                          ),
                        );
                      }
                    },
                    icon: Icon(
                      Icons.attach_file,
                      size: 14,
                      color: theme.dangerColor,
                    ),
                    label: Text(
                      'Remover Arquivo',
                      style: theme.getTextStyle(
                        fontSize: 11,
                        color: theme.dangerColor,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static List<Widget> buildCronograma({
    required BuildContext context,
    required AppTheme theme,
    required CursoAutogerido curso,
  }) {
    if (curso.eventosCalendario.isEmpty) {
      return [
        EstadoVazioContainer(
          theme: theme,
          mensagem: 'Nenhum evento agendado ainda.',
        ),
      ];
    }
    return curso.eventosCalendario.map((ev) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: CardHoverNous(
          theme: theme,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${ev.titulo} • ${FormatadoresBr.dataHora(ev.dataHoraInicio)}',
                      style: theme.getTextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: theme.textColor,
                      ),
                    ),
                    if (ev.descricao.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        ev.descricao.trim(),
                        style: theme.getTextStyle(
                          fontSize: 12,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remover Evento',
                onPressed: () async {
                  final ok = await confirmarRemocao(
                    context,
                    theme,
                    titulo: 'Remover Evento',
                    mensagem: 'Remover "${ev.titulo}" do calendário?',
                  );
                  if (ok) {
                    await EducacaoService.removerEventoCalendario(
                      cursoId: curso.id,
                      eventoId: ev.id,
                    );
                  }
                },
                icon: Icon(
                  Icons.delete_outline,
                  size: 16,
                  color: theme.dangerColor,
                ),
              ),
            ],
          ),
        ),
      );
    }).toList();
  }

  static List<Widget> buildRelatorios({
    required BuildContext context,
    required AppTheme theme,
    required CursoAutogerido curso,
  }) {
    if (curso.relatoriosTurma.isEmpty) {
      return [
        EstadoVazioContainer(
          theme: theme,
          mensagem: 'Nenhum relatório publicado ainda.',
        ),
      ];
    }
    return curso.relatoriosTurma.map((rel) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: CardHoverNous(
          theme: theme,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rel.titulo,
                      style: theme.getTextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      rel.resumo,
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remover Relatório',
                onPressed: () async {
                  final ok = await confirmarRemocao(
                    context,
                    theme,
                    titulo: 'Remover Relatório',
                    mensagem: 'Remover o relatório "${rel.titulo}"?',
                  );
                  if (ok) {
                    await EducacaoService.removerRelatorioTurma(
                      cursoId: curso.id,
                      relatorioId: rel.id,
                    );
                  }
                },
                icon: Icon(
                  Icons.delete_outline,
                  size: 16,
                  color: theme.dangerColor,
                ),
              ),
            ],
          ),
        ),
      );
    }).toList();
  }
}
