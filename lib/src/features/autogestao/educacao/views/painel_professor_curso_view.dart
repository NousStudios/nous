import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/formatadores_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/educacao/views/dialogs/dialog_professor_acoes_curso.dart';
import 'package:nous/src/features/autogestao/educacao/views/sala_curso_view.dart';
import 'package:nous/src/features/chat/models/chamada_sessao.dart';
import 'package:nous/src/features/chat/services/chamada_webrtc_service.dart';
import 'package:nous/src/features/chat/views/chamada_ativa_view.dart';
import 'package:nous/src/features/pdv/views/agora_digital_view.dart';

/// Painel de gestão do curso pelo Professor:
/// módulos, aulas, transmissão de calendário, lançamento de notas sigilosas,
/// relatórios públicos da turma e aula ao vivo com tela compartilhada.
class PainelProfessorCursoView extends StatefulWidget {
  final String cursoId;

  const PainelProfessorCursoView({super.key, required this.cursoId});

  @override
  State<PainelProfessorCursoView> createState() =>
      _PainelProfessorCursoViewState();
}

class _PainelProfessorCursoViewState extends State<PainelProfessorCursoView> {
  final ScrollController _scrollController = ScrollController();
  CursoAutogerido? _curso;

  @override
  void initState() {
    super.initState();
    EducacaoService.versaoAtualizacao.addListener(_carregar);
    _carregar();
  }

  @override
  void dispose() {
    EducacaoService.versaoAtualizacao.removeListener(_carregar);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final c = await EducacaoService.obterPorId(widget.cursoId);
    if (!mounted) return;
    setState(() => _curso = c);
  }

  Future<void> _iniciarAulaAoVivo(CursoAutogerido curso) async {
    final usuario = context.read<AuthProvider>().contaAtual;
    if (usuario == null) return;
    final sessao = await ChamadaWebRtcService.instancia.iniciarChamada(
      conversaId: curso.topicoForumId.isNotEmpty
          ? curso.topicoForumId
          : 'sala_${curso.id}',
      tipo: TipoChamada.video,
      meuCpf: usuario.cpf,
      meuNome: usuario.nomeExibicao,
      minhaFoto: usuario.foto,
      destinatarioId: curso.id,
      destinatarioNome: 'Aula ao Vivo: ${curso.titulo}',
      ehGrupo: true,
      participantesIds: {
        curso.professorCpf,
        ...curso.alunosMatriculadosCpfs,
      }.toList(),
    );
    if (sessao != null && mounted) {
      await ChamadaAtivaView.abrir(context, sessao);
    }
  }

  @override
  Widget build(BuildContext context) {
    final usuario = context.watch<AuthProvider>().contaAtual;

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final curso = _curso;
        if (curso == null) {
          return Scaffold(
            backgroundColor: theme.backgroundColor,
            appBar: const CustomAppBar(title: 'Painel do Professor'),
            body: Center(
              child: CircularProgressIndicator(color: theme.textColor),
            ),
          );
        }

        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: CustomAppBar(
            title: 'Professor • ${curso.titulo}',
            showBackButton: true,
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 840),
                child: Scrollbar(
                  controller: _scrollController,
                  child: ListView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: theme.buttonColor,
                              foregroundColor: theme.buttonTextColor,
                            ),
                            onPressed: () =>
                                DialogProfessorAcoesCurso.adicionarModulo(
                              context,
                              theme: theme,
                              cursoId: curso.id,
                            ),
                            icon: const Icon(Icons.add, size: 16),
                            label: Text(
                              'Novo Módulo',
                              style: theme.getTextStyle(
                                fontSize: 12,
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
                            onPressed: () =>
                                DialogProfessorAcoesCurso.agendarEvento(
                              context,
                              theme: theme,
                              cursoId: curso.id,
                            ),
                            icon: const Icon(Icons.event_outlined, size: 16),
                            label: Text(
                              'Agendar no Calendário',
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
                            onPressed: () =>
                                DialogProfessorAcoesCurso.publicarRelatorio(
                              context,
                              theme: theme,
                              cursoId: curso.id,
                            ),
                            icon: const Icon(Icons.assignment_outlined, size: 16),
                            label: Text(
                              'Publicar Relatório',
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
                            onPressed: () => _iniciarAulaAoVivo(curso),
                            icon: const Icon(
                              Icons.screen_share_outlined,
                              size: 16,
                            ),
                            label: Text(
                              'Iniciar Aula ao Vivo',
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
                                builder: (_) => AgoraDigitalView(
                                  theme: theme,
                                  cpfLogado: usuario?.cpf ?? '',
                                  nomeLogado:
                                      usuario?.nomeExibicao ?? 'Professor',
                                  fotoLogada: usuario?.foto ?? '',
                                  lojaIdContexto: curso.id,
                                  tituloContexto: 'Fórum • ${curso.titulo}',
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.forum_outlined, size: 16),
                            label: Text(
                              'Fórum',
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
                                    SalaCursoView(cursoId: curso.id),
                              ),
                            ),
                            icon: const Icon(
                              Icons.visibility_outlined,
                              size: 16,
                            ),
                            label: Text(
                              'Ver como Aluno',
                              style: theme.getTextStyle(
                                fontSize: 12,
                                color: theme.textColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Módulos e Aulas (${curso.modulos.length})',
                        style: theme.getTextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (curso.modulos.isEmpty)
                        EstadoVazioContainer(
                          theme: theme,
                          mensagem: 'Crie o primeiro módulo para estruturar as aulas.',
                        )
                      else
                        ...curso.modulos.map((m) {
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
                                        onPressed: () =>
                                            DialogProfessorAcoesCurso
                                                .adicionarAula(
                                          context,
                                          theme: theme,
                                          cursoId: curso.id,
                                          moduloId: m.id,
                                        ),
                                        icon: Icon(
                                          Icons.add,
                                          size: 15,
                                          color: theme.textColor,
                                        ),
                                        label: Text(
                                          'Aula',
                                          style: theme.getTextStyle(
                                            fontSize: 12,
                                            color: theme.textColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  for (final a in m.aulas)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        '• ${a.titulo} (${a.tipoMidia.name.toUpperCase()} • ${a.duracaoMinutos} min)',
                                        style: theme.getTextStyle(
                                          fontSize: 12,
                                          color: theme.secondaryTextColor,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        }),
                      const SizedBox(height: 16),
                      Text(
                        'Alunos Matriculados e Notas Privadas (${curso.alunosMatriculadosCpfs.length})',
                        style: theme.getTextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (curso.alunosMatriculadosCpfs.isEmpty)
                        EstadoVazioContainer(
                          theme: theme,
                          mensagem: 'Nenhum aluno matriculado neste curso ainda.',
                        )
                      else
                        ...curso.alunosMatriculadosCpfs.map((cpf) {
                          final nome =
                              curso.nomesAlunosPorCpf[cpf] ?? 'Aluno Nous';
                          final notasDoAluno = curso.notasVisiveisPara(cpf);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: CardHoverNous(
                              theme: theme,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          nome,
                                          style: theme.getTextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.bold,
                                            color: theme.textColor,
                                          ),
                                        ),
                                        Text(
                                          'Progresso: ${(curso.progressoDoAluno(cpf) * 100).round()}% • ${notasDoAluno.length} nota(s) lançada(s)',
                                          style: theme.getTextStyle(
                                            fontSize: 12,
                                            color: theme.secondaryTextColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: theme.textColor,
                                      side: BorderSide(color: theme.borderColor),
                                    ),
                                    onPressed: () => DialogProfessorAcoesCurso
                                        .lancarNotaPrivada(
                                      context,
                                      theme: theme,
                                      curso: curso,
                                      alunoCpf: cpf,
                                      alunoNome: nome,
                                    ),
                                    child: Text(
                                      'Lançar Nota',
                                      style: theme.getTextStyle(
                                        fontSize: 12,
                                        color: theme.textColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      const SizedBox(height: 16),
                      Text(
                        'Cronograma Transmitido (${curso.eventosCalendario.length})',
                        style: theme.getTextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (curso.eventosCalendario.isEmpty)
                        EstadoVazioContainer(
                          theme: theme,
                          mensagem: 'Nenhum evento agendado ainda.',
                        )
                      else
                        ...curso.eventosCalendario.map(
                          (ev) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: CardHoverNous(
                              theme: theme,
                              child: Text(
                                '${ev.titulo} • ${FormatadoresBr.dataHora(ev.dataHoraInicio)}',
                                style: theme.getTextStyle(
                                  fontSize: 12.5,
                                  color: theme.textColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
