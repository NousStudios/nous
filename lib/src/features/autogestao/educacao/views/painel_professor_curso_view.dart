import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/services/preferencias_soberanas_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/validadores_documentos_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/auth/views/perfil_social_view.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/educacao/views/dialogs/dialog_criar_curso.dart';
import 'package:nous/src/features/autogestao/educacao/views/dialogs/dialog_professor_acoes_curso.dart';
import 'package:nous/src/features/autogestao/educacao/views/sala_curso_view.dart';
import 'package:nous/src/features/autogestao/educacao/views/widgets/forum_discord_curso_widget.dart';
import 'package:nous/src/features/autogestao/educacao/views/widgets/painel_professor_curso_secoes_widget.dart';
import 'package:nous/src/features/autogestao/educacao/views/widgets/secao_bibliografia_curso_widget.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/autogestao/services/servicos_publicos_service.dart';
import 'package:nous/src/features/chat/models/chamada_sessao.dart';
import 'package:nous/src/features/chat/services/chamada_webrtc_service.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/chat/views/chamada_ativa_view.dart';
import 'package:nous/src/features/chat/views/mensageria_view.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';

/// Painel minimalista do Professor:
/// cabeçalho do curso com menu de edição/exclusão, barra limpa de ações
/// responsiva (celular e PC), módulos, aulas, calendário, notas e relatórios.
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
    if (c != null) {
      String profCpf = c.professorCpf;
      try {
        final logado = context.read<AuthProvider>().contaAtual?.cpf ?? '';
        if (logado.isNotEmpty) profCpf = logado;
      } catch (_) {}
      for (final cpf in c.alunosMatriculadosCpfs) {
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

  Future<void> _editarCurso(AppTheme theme, CursoAutogerido curso) async {
    final prof = (await ServicosPublicosService.obterPrestadorDoUsuario(
          servicoPublicoId: 'educacao',
          cpf: curso.professorCpf,
        )) ??
        PrestadorServicoPublico(
          id: 'prof_${curso.professorCpf}',
          servicoPublicoId: 'educacao',
          cpf: curso.professorCpf,
          nome: curso.professorNome,
          perfilProfissionalId: curso.perfilProfissionalId,
          perfilProfissionalNome: curso.perfilProfissionalNome,
          cargo: 'Professor',
          criadoEm: curso.criadoEm,
          atualizadaEm: curso.atualizadaEm,
        );
    final pastas = await PastasSociaisService.listarTodas();
    if (!mounted) return;
    await DialogCriarCurso.mostrar(
      context,
      theme: theme,
      professor: prof,
      pastasDisponiveis: pastas,
      cursoExistente: curso,
    );
  }

  Future<void> _excluirCurso(AppTheme theme, CursoAutogerido curso) async {
    final ok = await PainelProfessorCursoSecoesWidget.confirmarRemocao(
      context,
      theme,
      titulo: 'Excluir Curso',
      mensagem:
          'Deseja realmente excluir o curso "${curso.titulo}"? Ele deixará de aparecer para novos alunos.',
      rotuloBotao: 'Excluir Curso',
    );
    if (!ok) return;
    await EducacaoService.excluirCurso(curso.id);
    if (mounted) Navigator.of(context).pop();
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

  Widget _acaoCompacta(
    AppTheme theme, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return CardHoverNous(
      theme: theme,
      borderRadius: 12,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: theme.textColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: theme.getTextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: theme.textColor,
            ),
          ),
        ],
      ),
    );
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
                      CardHoverNous(
                        theme: theme,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        curso.titulo,
                                        style: theme.getTextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: theme.textColor,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${curso.tema} • ${curso.rotuloFinanciamento}'
                                        '${curso.valorCurso > 0 ? ' • R\$ ${curso.valorCurso.toStringAsFixed(2).replaceAll('.', ',')}' : ''}',
                                        style: theme.getTextStyle(
                                          fontSize: 12,
                                          color: theme.secondaryTextColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: 'Opções do curso',
                                  icon: Icon(
                                    Icons.more_vert,
                                    size: 19,
                                    color: theme.secondaryTextColor,
                                  ),
                                  color: theme.cardBackgroundColor,
                                  onSelected: (acao) {
                                    if (acao == 'editar') {
                                      _editarCurso(theme, curso);
                                    } else if (acao == 'excluir') {
                                      _excluirCurso(theme, curso);
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    PopupMenuItem<String>(
                                      value: 'editar',
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.edit_outlined,
                                            size: 17,
                                            color: theme.textColor,
                                          ),
                                          const SizedBox(width: 10),
                                          Text(
                                            'Editar curso',
                                            style: theme.getTextStyle(
                                              fontSize: 13,
                                              color: theme.textColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem<String>(
                                      value: 'excluir',
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.delete_outline,
                                            size: 17,
                                            color: theme.dangerColor,
                                          ),
                                          const SizedBox(width: 10),
                                          Text(
                                            'Excluir curso',
                                            style: theme.getTextStyle(
                                              fontSize: 13,
                                              color: theme.dangerColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            if (curso.descricao.trim().isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                curso.descricao.trim(),
                                style: theme.getTextStyle(
                                  fontSize: 13,
                                  color: theme.textColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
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
                              DialogProfessorAcoesCurso.adicionarModulo(
                            context,
                            theme: theme,
                            cursoId: curso.id,
                          ),
                          icon: const Icon(Icons.add, size: 17),
                          label: Text(
                            'Novo Módulo',
                            style: theme.getTextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: theme.buttonTextColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _acaoCompacta(
                              theme,
                              icon: Icons.event_outlined,
                              label: 'Calendário',
                              onTap: () =>
                                  DialogProfessorAcoesCurso.agendarEvento(
                                context,
                                theme: theme,
                                cursoId: curso.id,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _acaoCompacta(
                              theme,
                              icon: Icons.assignment_outlined,
                              label: 'Relatório',
                              onTap: () =>
                                  DialogProfessorAcoesCurso.publicarRelatorio(
                                context,
                                theme: theme,
                                cursoId: curso.id,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _acaoCompacta(
                              theme,
                              icon: Icons.screen_share_outlined,
                              label: 'Ao Vivo',
                              onTap: () => _iniciarAulaAoVivo(curso),
                            ),
                            const SizedBox(width: 8),
                            _acaoCompacta(
                              theme,
                              icon: Icons.forum_outlined,
                              label: 'Fórum',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => Scaffold(
                                    backgroundColor: theme.backgroundColor,
                                    appBar: CustomAppBar(
                                      title: 'Fórum • ${curso.titulo}',
                                    ),
                                    body: SafeArea(
                                      child: Padding(
                                        padding: const EdgeInsets.all(10),
                                        child: ForumDiscordCursoWidget(
                                          theme: theme,
                                          curso: curso,
                                          cpfLogado: usuario?.cpf ?? '',
                                          nomeLogado:
                                              usuario?.nomeExibicao ??
                                                  'Professor',
                                          fotoLogada: usuario?.foto ?? '',
                                          onEntrarChamada: () =>
                                              _iniciarAulaAoVivo(curso),
                                          telaCheia: true,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _acaoCompacta(
                              theme,
                              icon: Icons.visibility_outlined,
                              label: 'Visão do Aluno',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      SalaCursoView(cursoId: curso.id),
                                ),
                              ),
                            ),
                          ],
                        ),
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
                      ...PainelProfessorCursoSecoesWidget.buildModulos(
                        context: context,
                        theme: theme,
                        curso: curso,
                      ),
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
                          final cpfNorm =
                              ValidadoresDocumentosBr.normalizarCpf(cpf);
                          final conta = _contasAlunos[cpfNorm];
                          final nome = (conta != null &&
                                  conta.nomeExibicao.trim().isNotEmpty)
                              ? conta.nomeExibicao.trim()
                              : (curso.nomesAlunosPorCpf[cpf] ??
                                  curso.nomesAlunosPorCpf[cpfNorm] ??
                                  'Aluno Nous');
                          final fotoCaminho =
                              conta != null && conta.fotoExibicao.isNotEmpty
                                  ? ImagemService.resolverCaminhoExistente(
                                      conta.fotoExibicao,
                                    )
                                  : null;
                          final notasDoAluno = curso.notasVisiveisPara(cpf);
                          final temNotaPessoal =
                              (_notasPessoais[cpfNorm] ?? '').isNotEmpty;
                          final profCpf =
                              context.read<AuthProvider>().contaAtual?.cpf ??
                                  curso.professorCpf;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: CardHoverNous(
                              theme: theme,
                              borderRadius: 10,
                              padding: const EdgeInsets.all(12),
                              onTap: () =>
                                  _abrirPerfilPublicoAluno(cpfNorm, nome),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 18,
                                    backgroundColor: theme.backgroundColor,
                                    backgroundImage: fotoCaminho != null
                                        ? FileImage(File(fotoCaminho))
                                        : null,
                                    child: fotoCaminho == null
                                        ? Text(
                                            nome.isNotEmpty
                                                ? nome[0].toUpperCase()
                                                : 'A',
                                            style: theme.getTextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              color: theme.textColor,
                                            ),
                                          )
                                        : null,
                                  ),
                                  const SizedBox(width: 12),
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
                                          'Progresso: ${(curso.progressoDoAluno(cpf) * 100).round()}% • ${notasDoAluno.length} nota(s) lançada(s)${temNotaPessoal ? ' • Nota pessoal' : ''}',
                                          style: theme.getTextStyle(
                                            fontSize: 11.5,
                                            color: theme.secondaryTextColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Wrap(
                                    spacing: 4,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      IconButton(
                                        tooltip: temNotaPessoal
                                            ? 'Ver/editar nota pessoal'
                                            : 'Criar nota pessoal',
                                        icon: Icon(
                                          temNotaPessoal
                                              ? Icons.sticky_note_2_rounded
                                              : Icons.sticky_note_2_outlined,
                                          size: 19,
                                          color: theme.textColor,
                                        ),
                                        onPressed: () async {
                                          final nova =
                                              await DialogProfessorAcoesCurso
                                                  .editarNotaPessoalAluno(
                                            context,
                                            theme: theme,
                                            professorCpf: profCpf,
                                            cursoId: curso.id,
                                            alunoCpf: cpfNorm,
                                            alunoNome: nome,
                                          );
                                          if (nova != null && mounted) {
                                            setState(() {
                                              if (nova.isEmpty) {
                                                _notasPessoais.remove(cpfNorm);
                                              } else {
                                                _notasPessoais[cpfNorm] = nova;
                                              }
                                            });
                                          }
                                        },
                                      ),
                                      IconButton(
                                        tooltip: 'Enviar mensagem',
                                        icon: Icon(
                                          Icons.chat_bubble_outline_rounded,
                                          size: 18,
                                          color: theme.textColor,
                                        ),
                                        onPressed: () =>
                                            _abrirMensagemAluno(curso, cpfNorm),
                                      ),
                                      OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: theme.textColor,
                                          side: BorderSide(
                                              color: theme.borderColor),
                                        ),
                                        onPressed: () =>
                                            DialogProfessorAcoesCurso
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
                                ],
                              ),
                            ),
                          );
                        }),
                      const SizedBox(height: 16),
                      SecaoBibliografiaCursoWidget(
                        theme: theme,
                        curso: curso,
                        podeEditar: true,
                      ),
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
                      ...PainelProfessorCursoSecoesWidget.buildCronograma(
                        context: context,
                        theme: theme,
                        curso: curso,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Relatórios Publicados (${curso.relatoriosTurma.length})',
                        style: theme.getTextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...PainelProfessorCursoSecoesWidget.buildRelatorios(
                        context: context,
                        theme: theme,
                        curso: curso,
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
