import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/leitor_pdf_nous_widget.dart';
import 'package:nous/src/core/widgets/player_video_nous_widget.dart';
import 'package:nous/src/core/widgets/reprodutor_audio_widget.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/educacao/views/widgets/sala_curso_secoes_widget.dart';
import 'package:nous/src/features/autogestao/educacao/views/widgets/secao_bibliografia_curso_widget.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_avaliar_entidade_servico.dart';
import 'package:nous/src/features/chat/models/chamada_sessao.dart';
import 'package:nous/src/features/chat/services/chamada_webrtc_service.dart';
import 'package:nous/src/features/chat/views/chamada_ativa_view.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Sala do Curso (experiência Alura + Discord autogerida).
class SalaCursoView extends StatefulWidget {
  final String cursoId;

  const SalaCursoView({super.key, required this.cursoId});

  @override
  State<SalaCursoView> createState() => _SalaCursoViewState();
}

class _SalaCursoViewState extends State<SalaCursoView> {
  final ScrollController _scrollController = ScrollController();
  CursoAutogerido? _curso;
  int _aba = 0;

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
    String cpfVisualizador = '';
    try {
      cpfVisualizador = context.read<AuthProvider>().contaAtual?.cpf ?? '';
    } catch (_) {}
    final c = await EducacaoService.obterPorId(
      widget.cursoId,
      cpfVisualizador: cpfVisualizador,
    );
    if (!mounted) return;
    setState(() => _curso = c);
  }

  Future<void> _abrirAula(
    AppTheme theme,
    CursoAutogerido curso,
    ModuloCurso modulo,
    AulaCurso aula,
  ) async {
    var caminhoResolvido = aula.caminhoMidia.isNotEmpty
        ? ImagemService.resolverCaminhoExistente(aula.caminhoMidia)
        : null;
    if (caminhoResolvido == null && aula.caminhoMidia.trim().isNotEmpty) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          backgroundColor: theme.cardBackgroundColor,
          duration: const Duration(seconds: 3),
          content: Text(
            'Buscando arquivo da aula na rede local...',
            style: theme.getTextStyle(color: theme.textColor),
          ),
        ),
      );
      if (ServidorRedeLocal().ativo) {
        caminhoResolvido = await ServidorRedeLocal().solicitarAnexoDeClientes(
          aula.caminhoMidia,
          subpasta: 'aulas_educacao',
        );
      } else {
        final baixado = await ClienteRedeLocal().baixarAnexoRemoto(
          aula.caminhoMidia,
          subpasta: 'aulas_educacao',
        );
        if (baixado.isNotEmpty) {
          caminhoResolvido =
              ImagemService.resolverCaminhoExistente(baixado) ?? baixado;
        }
      }
      if (!mounted) return;
    }
    final caminhoMidiaExibir = caminhoResolvido ?? aula.caminhoMidia;
    var mostrarMidia = aula.baixadoLocalmente || caminhoResolvido != null;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => DialogPadraoNous(
          theme: theme,
          maxWidth: 620,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                aula.titulo,
                style: theme.getTextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${modulo.titulo} • ${aula.duracaoMinutos} min • ${aula.tipoMidia.rotulo}',
                style: theme.getTextStyle(
                  fontSize: 11.5,
                  color: theme.secondaryTextColor,
                ),
              ),
              const SizedBox(height: 12),
              if (aula.caminhoMidia.isNotEmpty && !mostrarMidia)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: CardHoverNous(
                    theme: theme,
                    onTap: () => setStateDialog(() => mostrarMidia = true),
                    child: Row(
                      children: [
                        Icon(
                          Icons.cloud_download_outlined,
                          color: theme.textColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Mídia sob demanda (proteção de espaço offline). Toque aqui para carregar e reproduzir.',
                            style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (mostrarMidia &&
                  caminhoMidiaExibir.isNotEmpty &&
                  aula.tipoMidia == TipoMidiaAula.pdf)
                SizedBox(
                  height: 360,
                  child: LeitorPdfNousWidget(
                    theme: theme,
                    caminhoArquivo: caminhoMidiaExibir,
                    nomeArquivo: aula.titulo,
                  ),
                )
              else if (mostrarMidia &&
                  caminhoMidiaExibir.isNotEmpty &&
                  aula.tipoMidia == TipoMidiaAula.video)
                PlayerVideoNousWidget(
                  theme: theme,
                  caminhoVideo: caminhoMidiaExibir,
                  titulo: aula.titulo,
                )
              else if (mostrarMidia &&
                  caminhoMidiaExibir.isNotEmpty &&
                  aula.tipoMidia == TipoMidiaAula.audio)
                ReprodutorAudioWidget(
                  theme: theme,
                  caminho: caminhoMidiaExibir,
                  tituloPadrao: aula.titulo,
                  subtituloPadrao: curso.titulo,
                ),
              if (aula.conteudoTexto.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  aula.conteudoTexto,
                  style: theme.getTextStyle(
                    fontSize: 13,
                    color: theme.textColor,
                  ),
                ),
              ] else if (aula.descricao.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  aula.descricao,
                  style: theme.getTextStyle(
                    fontSize: 13,
                    color: theme.textColor,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(
                    'Fechar',
                    style: theme.getTextStyle(color: theme.secondaryTextColor),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _entrarChamadaTurma(CursoAutogerido curso) async {
    final usuario = context.read<AuthProvider>().contaAtual;
    if (usuario == null) return;
    final convId = curso.topicoForumId.isNotEmpty
        ? curso.topicoForumId
        : 'sala_${curso.id}';
    final ativa = ChamadaWebRtcService.instancia.sessaoAtiva.value;
    if (ativa != null && ativa.conversaId == convId) {
      if (mounted) await ChamadaAtivaView.abrir(context, ativa);
      return;
    }
    final sessao = await ChamadaWebRtcService.instancia.iniciarChamada(
      conversaId: convId,
      tipo: TipoChamada.video,
      meuCpf: usuario.cpf,
      meuNome: usuario.nomeExibicao,
      minhaFoto: usuario.foto,
      destinatarioId: curso.id,
      destinatarioNome: 'Sala ao Vivo: ${curso.titulo}',
      ehGrupo: true,
      participantesIds: {
        curso.professorCpf,
        ...curso.alunosMatriculadosCpfs,
      }.toList(),
    );
    if (!mounted) return;
    if (sessao != null) {
      await ChamadaAtivaView.abrir(context, sessao);
    } else {
      final theme = ThemeController.currentTheme.value;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: theme.cardBackgroundColor,
          content: Text(
            'Não foi possível iniciar a sala de vídeo (verifique câmera/microfone ou rede).',
            style: theme.getTextStyle(color: theme.textColor),
          ),
        ),
      );
    }
  }

  Future<void> _avaliarCurso(AppTheme theme, CursoAutogerido curso) async {
    final res = await DialogAvaliarEntidadeServico.mostrar(
      context,
      theme: theme,
      titulo: 'Avaliar "${curso.titulo}"',
      subtitulo: 'Sua avaliação ajuda a qualificar os cursos na Gerência.',
    );
    if (res == null || !mounted) return;
    final usuario = context.read<AuthProvider>().contaAtual;
    await EducacaoService.avaliarCurso(
      cursoId: curso.id,
      autorCpf: usuario?.cpf ?? '',
      autorNome: usuario?.nomeExibicao ?? 'Aluno Nous',
      nota: res.nota,
      comentario: res.comentario,
    );
  }

  @override
  Widget build(BuildContext context) {
    final usuario = context.watch<AuthProvider>().contaAtual;
    final cpfLogado = usuario?.cpf ?? '';

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final curso = _curso;
        if (curso == null) {
          return Scaffold(
            backgroundColor: theme.backgroundColor,
            appBar: const CustomAppBar(title: 'Sala do Curso'),
            body: Center(
              child: CircularProgressIndicator(color: theme.textColor),
            ),
          );
        }

        final prog = curso.progressoDoAluno(cpfLogado);

        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: CustomAppBar(title: curso.titulo, showBackButton: true),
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
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: theme.cardBackgroundColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: theme.borderColor.withValues(alpha: 0.65),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${curso.tema} • Prof. ${curso.professorNome}',
                              style: theme.getTextStyle(
                                fontSize: 12.5,
                                color: theme.secondaryTextColor,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              curso.descricao,
                              style: theme.getTextStyle(
                                fontSize: 13,
                                color: theme.textColor,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: LinearProgressIndicator(
                                    value: prog,
                                    backgroundColor:
                                        theme.borderColor.withValues(alpha: 0.25),
                                    color: theme.textColor,
                                    minHeight: 6,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  '${(prog * 100).round()}% concluído',
                                  style: theme.getTextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: theme.textColor,
                                  ),
                                ),
                              ],
                            ),
                            if (curso.alunoEstaMatriculado(cpfLogado)) ...[
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  onPressed: () async {
                                    final confirmar = await showDialog<bool>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        backgroundColor:
                                            theme.cardBackgroundColor,
                                        title: Text(
                                          'Sair do curso',
                                          style: theme.getTextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: theme.textColor,
                                          ),
                                        ),
                                        content: Text(
                                          'Deseja cancelar sua matrícula em "${curso.titulo}"?',
                                          style: theme.getTextStyle(
                                            fontSize: 13.5,
                                            color: theme.secondaryTextColor,
                                          ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(ctx, false),
                                            child: const Text('Voltar'),
                                          ),
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(ctx, true),
                                            child: Text(
                                              'Sair do curso',
                                              style: TextStyle(
                                                color: theme.dangerColor,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (confirmar != true) return;
                                    if (!context.mounted) return;
                                    final nav = Navigator.of(context);
                                    await EducacaoService.sairDoCurso(
                                      cursoId: curso.id,
                                      alunoCpf: cpfLogado,
                                    );
                                    if (!mounted) return;
                                    nav.pop();
                                  },
                                  icon: Icon(
                                    Icons.exit_to_app_rounded,
                                    size: 16,
                                    color: theme.dangerColor,
                                  ),
                                  label: Text(
                                    'Sair do curso',
                                    style: theme.getTextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: theme.dangerColor,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _abaChip(theme, 0, 'Conteúdo'),
                          _abaChip(theme, 1, 'Calendário'),
                          _abaChip(theme, 2, 'Fórum e Live'),
                          _abaChip(theme, 3, 'Bibliografia'),
                          _abaChip(theme, 4, 'Notas e Relatórios'),
                          _abaChip(theme, 5, 'Transparência'),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (_aba == 0)
                        SalaCursoSecoesWidget.secaoConteudo(
                          theme: theme,
                          curso: curso,
                          cpfLogado: cpfLogado,
                          onAbrirAula: (m, a) => _abrirAula(theme, curso, m, a),
                        ),
                      if (_aba == 1)
                        SalaCursoSecoesWidget.secaoCalendario(
                          theme: theme,
                          curso: curso,
                        ),
                      if (_aba == 2)
                        SalaCursoSecoesWidget.secaoForumELive(
                          context,
                          theme: theme,
                          curso: curso,
                          onEntrarChamada: () => _entrarChamadaTurma(curso),
                        ),
                      if (_aba == 3)
                        SecaoBibliografiaCursoWidget(
                          theme: theme,
                          curso: curso,
                          podeEditar: curso.ehProfessorUsuario(cpfLogado),
                        ),
                      if (_aba == 4)
                        SalaCursoSecoesWidget.secaoNotasERelatorios(
                          theme: theme,
                          curso: curso,
                          cpfLogado: cpfLogado,
                          onAvaliarCurso: () => _avaliarCurso(theme, curso),
                        ),
                      if (_aba == 5)
                        SalaCursoSecoesWidget.secaoTransparencia(
                          context,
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

  Widget _abaChip(AppTheme theme, int idx, String label) {
    final ativo = _aba == idx;
    return CardHoverNous(
      theme: theme,
      selecionado: ativo,
      borderRadius: 10,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      onTap: () => setState(() => _aba = idx),
      child: Text(
        label,
        style: theme.getTextStyle(
          fontSize: 12,
          fontWeight: ativo ? FontWeight.bold : FontWeight.normal,
          color: theme.textColor,
        ),
      ),
    );
  }
}
