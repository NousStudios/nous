import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/educacao/views/dialogs/dialog_criar_curso.dart';
import 'package:nous/src/features/autogestao/educacao/views/dialogs/dialog_professor_acoes_curso.dart';
import 'package:nous/src/features/autogestao/educacao/views/sala_ao_vivo_previa_view.dart';
import 'package:nous/src/features/autogestao/educacao/views/sala_curso_view.dart';
import 'package:nous/src/features/autogestao/educacao/views/secao_detalhe_professor_curso_view.dart';
import 'package:nous/src/features/autogestao/educacao/views/widgets/forum_discord_curso_widget.dart';
import 'package:nous/src/features/autogestao/educacao/views/widgets/painel_professor_curso_secoes_widget.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/autogestao/services/servicos_publicos_service.dart';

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

  void _abrirSecao(String cursoId, TipoSecaoProfessorCurso secao) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SecaoDetalheProfessorCursoView(
          cursoId: cursoId,
          secao: secao,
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

  void _abrirSalaAoVivo(CursoAutogerido curso) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SalaAoVivoPreviaView(cursoId: curso.id),
      ),
    );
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
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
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
                              onTap: () => _abrirSalaAoVivo(curso),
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
                                              _abrirSalaAoVivo(curso),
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
                              icon: Icons.groups_outlined,
                              label: curso.alunosPendentesCpfs.isNotEmpty
                                  ? 'Alunos (${curso.alunosPendentesCpfs.length} pend.)'
                                  : 'Alunos',
                              onTap: () => _abrirSecao(
                                curso.id,
                                TipoSecaoProfessorCurso.alunos,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _acaoCompacta(
                              theme,
                              icon: Icons.menu_book_outlined,
                              label: 'Bibliografia',
                              onTap: () => _abrirSecao(
                                curso.id,
                                TipoSecaoProfessorCurso.bibliografia,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _acaoCompacta(
                              theme,
                              icon: Icons.calendar_month_outlined,
                              label: 'Cronograma',
                              onTap: () => _abrirSecao(
                                curso.id,
                                TipoSecaoProfessorCurso.cronograma,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _acaoCompacta(
                              theme,
                              icon: Icons.description_outlined,
                              label: 'Relatórios',
                              onTap: () => _abrirSecao(
                                curso.id,
                                TipoSecaoProfessorCurso.relatorios,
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
                      const SizedBox(height: 10),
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
