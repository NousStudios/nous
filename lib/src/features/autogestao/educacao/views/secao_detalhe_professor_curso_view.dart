import 'package:flutter/material.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/auth/views/perfil_social_view.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/educacao/views/dialogs/dialog_professor_acoes_curso.dart';
import 'package:nous/src/features/autogestao/educacao/views/widgets/painel_professor_curso_secoes_widget.dart';
import 'package:nous/src/features/autogestao/educacao/views/widgets/secao_alunos_professor_curso_widget.dart';
import 'package:nous/src/features/autogestao/educacao/views/widgets/secao_bibliografia_curso_widget.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/chat/views/mensageria_view.dart';
import 'package:nous/src/features/pdv/views/widgets/educacao/agenda_aulas_calendario_widget.dart';
import 'package:provider/provider.dart';

/// Seção individual do painel do professor exibida em tela própria.
enum TipoSecaoProfessorCurso {
  alunos,
  bibliografia,
  cronograma,
  relatorios,
}

/// Tela dedicada para exibir e gerenciar Alunos, Bibliografia, Cronograma ou
/// Relatórios de um curso sem sobrecarregar o painel principal do professor.
class SecaoDetalheProfessorCursoView extends StatefulWidget {
  final String cursoId;
  final TipoSecaoProfessorCurso secao;

  const SecaoDetalheProfessorCursoView({
    super.key,
    required this.cursoId,
    required this.secao,
  });

  @override
  State<SecaoDetalheProfessorCursoView> createState() =>
      _SecaoDetalheProfessorCursoViewState();
}

class _SecaoDetalheProfessorCursoViewState
    extends State<SecaoDetalheProfessorCursoView> {
  final ScrollController _scrollController = ScrollController();
  CursoAutogerido? _curso;
  Map<String, UsuarioNous> _contasAlunos = {};
  Map<String, String> _notasPessoais = {};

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
    final novasContas = Map<String, UsuarioNous>.from(_contasAlunos);
    final novasNotasPessoais = <String, String>{};
    if (c != null && widget.secao == TipoSecaoProfessorCurso.alunos) {
      String profCpf = c.professorCpf;
      try {
        final logado = context.read<AuthProvider>().contaAtual?.cpf ?? '';
        if (logado.isNotEmpty) profCpf = logado;
      } catch (_) {}
      for (final cpf in {
        ...c.alunosMatriculadosCpfs,
        ...c.alunosPendentesCpfs,
      }) {
        final norm = ValidadoresDocumentosBr.normalizarCpf(cpf);
        if (norm.isEmpty) continue;
        if (!novasContas.containsKey(norm)) {
          try {
            final conta = await ContasNousService.buscarPorCpf(norm);
            if (conta != null) novasContas[norm] = conta;
          } catch (_) {}
        }
        try {
          final chave = DialogProfessorAcoesCurso.chaveNotaPessoalAluno(
            professorCpf: profCpf,
            cursoId: c.id,
            alunoCpf: norm,
          );
          final txt = await PreferenciasSoberanasService.obterTexto(chave);
          if (txt != null && txt.trim().isNotEmpty) {
            novasNotasPessoais[norm] = txt.trim();
          }
        } catch (_) {}
      }
    }
    if (!mounted) return;
    setState(() {
      _curso = c;
      _contasAlunos = novasContas;
      _notasPessoais = novasNotasPessoais;
    });
  }

  Future<void> _abrirPerfilPublicoAluno(
    String cpfNorm,
    String nomeFallback,
  ) async {
    var usuario = _contasAlunos[cpfNorm];
    if (usuario == null) {
      try {
        usuario = await ContasNousService.buscarPorCpf(cpfNorm);
      } catch (_) {}
    }
    usuario ??= UsuarioNous(
      cpf: cpfNorm,
      nome: nomeFallback,
      apelido: '',
      foto: '',
      dataNascimento: '',
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PerfilSocialView(
          usuarioAlvo: usuario,
          mostrarBotaoVoltar: true,
        ),
      ),
    );
  }

  void _abrirMensagemAluno(CursoAutogerido curso, String cpfNorm) {
    final meuCpf =
        context.read<AuthProvider>().contaAtual?.cpf ?? curso.professorCpf;
    if (meuCpf.isEmpty || cpfNorm.isEmpty) return;
    final conversaId = ChatService.conversaIdEntreUsuarios(meuCpf, cpfNorm);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MensageriaView(
          modoLoja: false,
          conversaInicialId: conversaId,
        ),
      ),
    );
  }

  String _tituloSecao(CursoAutogerido curso) => switch (widget.secao) {
        TipoSecaoProfessorCurso.alunos => 'Alunos • ${curso.titulo}',
        TipoSecaoProfessorCurso.bibliografia => 'Bibliografia • ${curso.titulo}',
        TipoSecaoProfessorCurso.cronograma => 'Cronograma • ${curso.titulo}',
        TipoSecaoProfessorCurso.relatorios => 'Relatórios • ${curso.titulo}',
      };

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final curso = _curso;
        if (curso == null) {
          return Scaffold(
            backgroundColor: theme.backgroundColor,
            appBar: const CustomAppBar(title: 'Carregando...'),
            body: Center(
              child: CircularProgressIndicator(color: theme.textColor),
            ),
          );
        }

        final profCpf =
            context.read<AuthProvider>().contaAtual?.cpf ?? curso.professorCpf;

        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: CustomAppBar(
            title: _tituloSecao(curso),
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
                      if (widget.secao == TipoSecaoProfessorCurso.alunos)
                        SecaoAlunosProfessorCursoWidget(
                          theme: theme,
                          curso: curso,
                          professorCpf: profCpf,
                          contasAlunos: _contasAlunos,
                          notasPessoais: _notasPessoais,
                          onAbrirPerfil: _abrirPerfilPublicoAluno,
                          onEnviarMensagem: (cpfNorm) =>
                              _abrirMensagemAluno(curso, cpfNorm),
                          onNotaPessoalAtualizada: (cpfNorm, nova) {
                            if (!mounted) return;
                            setState(() {
                              if (nova.isEmpty) {
                                _notasPessoais.remove(cpfNorm);
                              } else {
                                _notasPessoais[cpfNorm] = nova;
                              }
                            });
                          },
                        )
                      else if (widget.secao ==
                          TipoSecaoProfessorCurso.bibliografia)
                        SecaoBibliografiaCursoWidget(
                          theme: theme,
                          curso: curso,
                          podeEditar: true,
                        )
                      else if (widget.secao ==
                          TipoSecaoProfessorCurso.cronograma) ...[
                        SizedBox(
                          width: double.infinity,
                          height: 42,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: theme.buttonColor,
                              foregroundColor: theme.buttonTextColor,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () =>
                                DialogProfessorAcoesCurso.agendarEvento(
                              context,
                              theme: theme,
                              cursoId: curso.id,
                            ),
                            icon: const Icon(Icons.event_available_outlined,
                                size: 17),
                            label: Text(
                              'Transmitir Evento no Calendário',
                              style: theme.getTextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: theme.buttonTextColor,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        AgendaAulasCalendarioWidget(
                          theme: theme,
                          cursos: [curso],
                          somenteLeitura: false,
                          onEventoAlterado: _carregar,
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Cronograma Transmitido (${curso.eventosCalendario.length})',
                          style: theme.getTextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...PainelProfessorCursoSecoesWidget.buildCronograma(
                          context: context,
                          theme: theme,
                          curso: curso,
                        ),
                      ] else ...[
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Relatórios Publicados (${curso.relatoriosTurma.length})',
                                style: theme.getTextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  DialogProfessorAcoesCurso.publicarRelatorio(
                                context,
                                theme: theme,
                                cursoId: curso.id,
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: theme.textColor,
                                side: BorderSide(color: theme.borderColor),
                              ),
                              icon: const Icon(Icons.add, size: 16),
                              label: Text(
                                'Publicar',
                                style: theme.getTextStyle(
                                  fontSize: 12,
                                  color: theme.textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ...PainelProfessorCursoSecoesWidget.buildRelatorios(
                          context: context,
                          theme: theme,
                          curso: curso,
                        ),
                      ],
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
