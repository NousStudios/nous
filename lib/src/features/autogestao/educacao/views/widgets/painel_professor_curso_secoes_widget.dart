import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/formatadores_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/educacao/views/dialogs/dialog_professor_acoes_curso.dart';

/// Seções modulares e minimalistas do Painel do Professor (Módulos/Aulas,
/// Cronograma e Relatórios) com edição e remoção agrupadas em menu `⋮`.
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

  static PopupMenuItem<String> _itemMenu(
    AppTheme theme, {
    required String value,
    required IconData icon,
    required String label,
    bool destrutivo = false,
  }) {
    final cor = destrutivo ? theme.dangerColor : theme.textColor;
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 17, color: cor),
          const SizedBox(width: 10),
          Text(
            label,
            style: theme.getTextStyle(fontSize: 13, color: cor),
          ),
        ],
      ),
    );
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.titulo,
                          style: theme.getTextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        Text(
                          '${m.aulas.length} aula(s)',
                          style: theme.getTextStyle(
                            fontSize: 11.5,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      ],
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
                  PopupMenuButton<String>(
                    tooltip: 'Opções do módulo',
                    icon: Icon(
                      Icons.more_vert,
                      size: 18,
                      color: theme.secondaryTextColor,
                    ),
                    color: theme.cardBackgroundColor,
                    onSelected: (acao) async {
                      if (acao == 'editar') {
                        await DialogProfessorAcoesCurso.adicionarModulo(
                          context,
                          theme: theme,
                          cursoId: curso.id,
                          existente: m,
                        );
                      } else if (acao == 'excluir') {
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
                      }
                    },
                    itemBuilder: (_) => [
                      _itemMenu(
                        theme,
                        value: 'editar',
                        icon: Icons.edit_outlined,
                        label: 'Editar módulo',
                      ),
                      _itemMenu(
                        theme,
                        value: 'excluir',
                        icon: Icons.delete_outline,
                        label: 'Excluir módulo',
                        destrutivo: true,
                      ),
                    ],
                  ),
                ],
              ),
              if (m.descricao.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  m.descricao.trim(),
                  style: theme.getTextStyle(
                    fontSize: 12.5,
                    color: theme.secondaryTextColor,
                  ),
                ),
              ],
              if (m.aulas.isNotEmpty) const SizedBox(height: 6),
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
    final temTexto = a.conteudoTexto.trim().isNotEmpty;
    final temArquivo = a.caminhoMidia.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: CardHoverNous(
        theme: theme,
        destaqueInterno: true,
        borderRadius: 10,
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        onTap: () => DialogProfessorAcoesCurso.adicionarAula(
          context,
          theme: theme,
          cursoId: curso.id,
          moduloId: m.id,
          existente: a,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.titulo,
                  style: theme.getTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: theme.textColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${a.tipoMidia.rotulo} • ${a.duracaoMinutos} min',
                  style: theme.getTextStyle(
                    fontSize: 11.5,
                    color: theme.secondaryTextColor,
                  ),
                ),
                if (temTexto) ...[
                  const SizedBox(height: 5),
                  Text(
                    a.conteudoTexto.trim(),
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.textColor,
                    ),
                  ),
                ],
                if (temArquivo) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.attach_file,
                        size: 13,
                        color: theme.secondaryTextColor,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          a.caminhoMidia.split(RegExp(r'[/\\]')).last,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.getTextStyle(
                            fontSize: 11.5,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Opções da aula',
            icon: Icon(
              Icons.more_vert,
              size: 17,
              color: theme.secondaryTextColor,
            ),
            color: theme.cardBackgroundColor,
            onSelected: (acao) async {
              if (acao == 'editar') {
                await DialogProfessorAcoesCurso.adicionarAula(
                  context,
                  theme: theme,
                  cursoId: curso.id,
                  moduloId: m.id,
                  existente: a,
                );
              } else if (acao == 'limpar_texto') {
                final ok = await confirmarRemocao(
                  context,
                  theme,
                  titulo: 'Remover Texto da Aula',
                  mensagem: 'Limpar o texto/descrição da aula "${a.titulo}"?',
                );
                if (ok) {
                  await EducacaoService.atualizarAula(
                    cursoId: curso.id,
                    moduloId: m.id,
                    aulaAtualizada: a.copyWith(conteudoTexto: ''),
                  );
                }
              } else if (acao == 'remover_arquivo') {
                final ok = await confirmarRemocao(
                  context,
                  theme,
                  titulo: 'Remover Arquivo da Aula',
                  mensagem: 'Desvincular o arquivo da aula "${a.titulo}"?',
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
              } else if (acao == 'excluir') {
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
              }
            },
            itemBuilder: (_) => [
              _itemMenu(
                theme,
                value: 'editar',
                icon: Icons.edit_outlined,
                label: 'Editar aula',
              ),
              if (temTexto)
                _itemMenu(
                  theme,
                  value: 'limpar_texto',
                  icon: Icons.text_fields,
                  label: 'Limpar texto',
                  destrutivo: true,
                ),
              if (temArquivo)
                _itemMenu(
                  theme,
                  value: 'remover_arquivo',
                  icon: Icons.link_off,
                  label: 'Remover arquivo',
                  destrutivo: true,
                ),
              _itemMenu(
                theme,
                value: 'excluir',
                icon: Icons.delete_outline,
                label: 'Excluir aula',
                destrutivo: true,
              ),
            ],
          ),
        ],
      ),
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
              PopupMenuButton<String>(
                tooltip: 'Opções do evento',
                icon: Icon(
                  Icons.more_vert,
                  size: 17,
                  color: theme.secondaryTextColor,
                ),
                color: theme.cardBackgroundColor,
                onSelected: (acao) async {
                  if (acao == 'editar') {
                    await DialogProfessorAcoesCurso.agendarEvento(
                      context,
                      theme: theme,
                      cursoId: curso.id,
                      existente: ev,
                    );
                  } else if (acao == 'excluir') {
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
                  }
                },
                itemBuilder: (_) => [
                  _itemMenu(
                    theme,
                    value: 'editar',
                    icon: Icons.edit_outlined,
                    label: 'Editar evento',
                  ),
                  _itemMenu(
                    theme,
                    value: 'excluir',
                    icon: Icons.delete_outline,
                    label: 'Remover evento',
                    destrutivo: true,
                  ),
                ],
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
              PopupMenuButton<String>(
                tooltip: 'Opções do relatório',
                icon: Icon(
                  Icons.more_vert,
                  size: 17,
                  color: theme.secondaryTextColor,
                ),
                color: theme.cardBackgroundColor,
                onSelected: (acao) async {
                  if (acao == 'editar') {
                    await DialogProfessorAcoesCurso.publicarRelatorio(
                      context,
                      theme: theme,
                      cursoId: curso.id,
                      existente: rel,
                    );
                  } else if (acao == 'excluir') {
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
                  }
                },
                itemBuilder: (_) => [
                  _itemMenu(
                    theme,
                    value: 'editar',
                    icon: Icons.edit_outlined,
                    label: 'Editar relatório',
                  ),
                  _itemMenu(
                    theme,
                    value: 'excluir',
                    icon: Icons.delete_outline,
                    label: 'Remover relatório',
                    destrutivo: true,
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }).toList();
  }
}
