import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/formatadores_br.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/models/servico_publico_item.dart';
import 'package:nous/src/features/autogestao/views/gerencia_servico_publico_view.dart';
import 'package:nous/src/features/autogestao/views/projeto_social_detalhe_view.dart';
import 'package:nous/src/features/pdv/views/agora_digital_view.dart';

/// Seções modulares da `SalaCursoView` (Conteúdo, Calendário, Fórum/Live,
/// Notas Sigilosas + Avaliações Públicas e Transparência).
class SalaCursoSecoesWidget {
  SalaCursoSecoesWidget._();

  static Widget secaoConteudo({
    required AppTheme theme,
    required CursoAutogerido curso,
    required String cpfLogado,
    required void Function(ModuloCurso modulo, AulaCurso aula) onAbrirAula,
  }) {
    if (curso.modulos.isEmpty) {
      return EstadoVazioContainer(
        theme: theme,
        mensagem: 'O professor ainda está publicando os módulos deste curso.',
      );
    }
    return Column(
      children: curso.modulos.map((m) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.cardBackgroundColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: theme.borderColor.withValues(alpha: 0.6),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.titulo,
                  style: theme.getTextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
                if (m.descricao.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    m.descricao,
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                if (m.aulas.isEmpty)
                  Text(
                    'Nenhuma aula publicada neste módulo.',
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                  )
                else
                  ...m.aulas.map((aula) {
                    final concluida = aula.estaConcluidaPor(cpfLogado);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: CardHoverNous(
                        theme: theme,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        onTap: () => onAbrirAula(m, aula),
                        child: Row(
                          children: [
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              onPressed: () =>
                                  EducacaoService.alternarAulaConcluida(
                                cursoId: curso.id,
                                moduloId: m.id,
                                aulaId: aula.id,
                                alunoCpf: cpfLogado,
                              ),
                              icon: Icon(
                                concluida
                                    ? Icons.check_circle
                                    : Icons.radio_button_unchecked,
                                size: 20,
                                color: theme.textColor,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    aula.titulo,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.getTextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: theme.textColor,
                                    ),
                                  ),
                                  Text(
                                    '${aula.tipoMidia.name.toUpperCase()} • ${aula.duracaoMinutos} min',
                                    style: theme.getTextStyle(
                                      fontSize: 11,
                                      color: theme.secondaryTextColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.play_arrow_rounded,
                              color: theme.secondaryTextColor,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  static Widget secaoCalendario({
    required AppTheme theme,
    required CursoAutogerido curso,
  }) {
    if (curso.eventosCalendario.isEmpty) {
      return EstadoVazioContainer(
        theme: theme,
        mensagem:
            'Nenhum evento no cronograma ainda. Quando o professor agendar aulas ao vivo ou atividades, elas aparecerão aqui.',
      );
    }
    return Column(
      children: curso.eventosCalendario.map((ev) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: CardHoverNous(
            theme: theme,
            child: Row(
              children: [
                Icon(Icons.event_outlined, color: theme.textColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ev.titulo,
                        style: theme.getTextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                      Text(
                        '${ev.rotuloTipo} • ${FormatadoresBr.dataHora(ev.dataHoraInicio)} (${ev.duracaoMinutos} min)',
                        style: theme.getTextStyle(
                          fontSize: 12,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                      if (ev.descricao.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          ev.descricao,
                          style: theme.getTextStyle(
                            fontSize: 12,
                            color: theme.textColor,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  static Widget secaoForumELive(
    BuildContext context, {
    required AppTheme theme,
    required CursoAutogerido curso,
    required VoidCallback onEntrarChamada,
  }) {
    final usuario = context.read<AuthProvider>().contaAtual;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.buttonColor,
                foregroundColor: theme.buttonTextColor,
              ),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AgoraDigitalView(
                    theme: theme,
                    cpfLogado: usuario?.cpf ?? '',
                    nomeLogado: usuario?.nomeExibicao ?? 'Aluno Nous',
                    fotoLogada: usuario?.foto ?? '',
                    lojaIdContexto: curso.id,
                    tituloContexto: 'Fórum • ${curso.titulo}',
                  ),
                ),
              ),
              icon: const Icon(Icons.forum_outlined, size: 17),
              label: Text(
                'Abrir Fórum da Turma',
                style: theme.getTextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: theme.buttonTextColor,
                ),
              ),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.textColor,
                side: BorderSide(color: theme.borderColor),
              ),
              onPressed: onEntrarChamada,
              icon: const Icon(Icons.screen_share_outlined, size: 17),
              label: Text(
                'Chamada em Grupo / Tela Compartilhada',
                style: theme.getTextStyle(fontSize: 12.5, color: theme.textColor),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Turma (${curso.alunosMatriculadosCpfs.length} aluno(s))',
          style: theme.getTextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        const SizedBox(height: 8),
        if (curso.alunosMatriculadosCpfs.isEmpty)
          EstadoVazioContainer(
            theme: theme,
            mensagem: 'Nenhum colega matriculado ainda.',
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: curso.alunosMatriculadosCpfs.map((cpf) {
              final nome = curso.nomesAlunosPorCpf[cpf] ?? 'Aluno Nous';
              return CardHoverNous(
                theme: theme,
                borderRadius: 10,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.person_outline, size: 15, color: theme.textColor),
                    const SizedBox(width: 6),
                    Text(
                      nome,
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.textColor,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  static Widget secaoNotasERelatorios({
    required AppTheme theme,
    required CursoAutogerido curso,
    required String cpfLogado,
    required VoidCallback onAvaliarCurso,
  }) {
    final minhasNotas = curso.notasVisiveisPara(cpfLogado);
    final ehProfessor = ValidadoresDocumentosBr.normalizarCpf(cpfLogado) ==
        ValidadoresDocumentosBr.normalizarCpf(curso.professorCpf);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, size: 16, color: theme.textColor),
                const SizedBox(width: 6),
                Text(
                  'Notas Individuais (Sigilosas)',
                  style: theme.getTextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ],
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.textColor,
                side: BorderSide(color: theme.borderColor),
              ),
              onPressed: onAvaliarCurso,
              icon: const Icon(Icons.star_outline_rounded, size: 15),
              label: Text(
                'Avaliar Curso',
                style: theme.getTextStyle(fontSize: 12, color: theme.textColor),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (minhasNotas.isEmpty)
          EstadoVazioContainer(
            theme: theme,
            mensagem: 'Nenhuma nota individual lançada para você ainda.',
          )
        else
          ...minhasNotas.map((n) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CardHoverNous(
                theme: theme,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            ehProfessor
                                ? '${n.tituloAtividade} — ${n.alunoNome}'
                                : n.tituloAtividade,
                            style: theme.getTextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                        ),
                        Text(
                          '${n.nota.toStringAsFixed(1)} / ${n.notaMaxima.toStringAsFixed(1)}',
                          style: theme.getTextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                      ],
                    ),
                    if (n.parecerProfessor.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        n.parecerProfessor,
                        style: theme.getTextStyle(
                          fontSize: 12,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
        const SizedBox(height: 16),
        Text(
          'Relatórios Coletivos da Turma (${curso.relatoriosTurma.length})',
          style: theme.getTextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: theme.textColor,
          ),
        ),
        const SizedBox(height: 8),
        if (curso.relatoriosTurma.isEmpty)
          EstadoVazioContainer(
            theme: theme,
            mensagem: 'Nenhum relatório de turma publicado ainda.',
          )
        else
          ...curso.relatoriosTurma.map((r) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CardHoverNous(
                theme: theme,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.titulo,
                      style: theme.getTextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    Text(
                      '${r.autorNome} • ${FormatadoresBr.data(r.data)}',
                      style: theme.getTextStyle(
                        fontSize: 11.5,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      r.resumo,
                      style: theme.getTextStyle(
                        fontSize: 12.5,
                        color: theme.textColor,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        if (curso.avaliacoesCurso.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'Avaliações Públicas do Curso (${curso.avaliacoesCurso.length})',
            style: theme.getTextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 8),
          ...curso.avaliacoesCurso.map(
            (av) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: CardHoverNous(
                theme: theme,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${av.autorNome} • ★ ${av.nota}/5',
                      style: theme.getTextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                    if (av.comentario.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        av.comentario,
                        style: theme.getTextStyle(
                          fontSize: 12,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  static Widget secaoTransparencia(
    BuildContext context, {
    required AppTheme theme,
    required CursoAutogerido curso,
  }) {
    final servicoEdu = ServicoPublicoItem.porId('educacao')!;
    return CardHoverNous(
      theme: theme,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Transparência Econômica do Curso',
            style: theme.getTextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Financiamento: ${curso.rotuloFinanciamento}',
            style: theme.getTextStyle(fontSize: 13, color: theme.textColor),
          ),
          if (curso.pastaFinanciadoraNome.isNotEmpty)
            Text(
              'Pasta financiadora: ${curso.pastaFinanciadoraNome}',
              style: theme.getTextStyle(
                fontSize: 12.5,
                color: theme.secondaryTextColor,
              ),
            ),
          if (curso.remuneracaoProfessor > 0)
            Text(
              'Remuneração declarada do professor: ${FormatadoresBr.moeda(curso.remuneracaoProfessor)}',
              style: theme.getTextStyle(
                fontSize: 12.5,
                color: theme.secondaryTextColor,
              ),
            ),
          if (curso.contratoProfessorResumo.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Contrato: ${curso.contratoProfessorResumo}',
              style: theme.getTextStyle(fontSize: 12.5, color: theme.textColor),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (curso.projetoVinculadoId.isNotEmpty)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.textColor,
                    side: BorderSide(color: theme.borderColor),
                  ),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ProjetoSocialDetalheView(
                        projetoId: curso.projetoVinculadoId,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.hub_outlined, size: 16),
                  label: Text(
                    'Ver Projeto na Ágora',
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.textColor,
                    ),
                  ),
                ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.textColor,
                  side: BorderSide(color: theme.borderColor),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        GerenciaServicoPublicoView(servico: servicoEdu),
                  ),
                ),
                icon: const Icon(Icons.account_balance_outlined, size: 16),
                label: Text(
                  'Ir para Gerência / Relatar Problema',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.textColor,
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
