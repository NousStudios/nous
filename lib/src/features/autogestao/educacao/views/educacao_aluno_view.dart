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
import 'package:nous/src/features/autogestao/educacao/views/sala_curso_view.dart';

/// Visão do Aluno na Educação Autogerida:
/// Exibe sempre "Meus Cursos em Andamento" no topo (se matriculado) e o
/// "Catálogo de Cursos Disponíveis" logo abaixo com busca e filtros.
class EducacaoAlunoView extends StatefulWidget {
  const EducacaoAlunoView({super.key});

  @override
  State<EducacaoAlunoView> createState() => _EducacaoAlunoViewState();
}

class _EducacaoAlunoViewState extends State<EducacaoAlunoView> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _buscaCtrl = TextEditingController();
  List<CursoAutogerido> _cursos = const [];
  int _filtroFin = 0; // 0: Todos, 1: Gratuitos, 2: Pasta Social, 3: Pagos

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
    _buscaCtrl.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final lista = await EducacaoService.listarCursos();
    if (!mounted) return;
    setState(() => _cursos = lista);
  }

  Future<void> _solicitarMatricula(CursoAutogerido curso) async {
    final usuario = context.read<AuthProvider>().contaAtual;
    await EducacaoService.solicitarMatricula(
      cursoId: curso.id,
      alunoCpf: usuario?.cpf ?? '',
      alunoNome: usuario?.nomeExibicao ?? 'Aluno Nous',
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Solicitação enviada! Aguarde a aprovação do professor.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cpfLogado = context.watch<AuthProvider>().contaAtual?.cpf ?? '';
    final termo = _buscaCtrl.text.trim().toLowerCase();

    final meusCursos =
        _cursos.where((c) => c.alunoEstaMatriculado(cpfLogado)).toList();
    final catalogo = _cursos.where((c) {
      if (_filtroFin == 1 &&
          c.modeloFinanciamento !=
              ModeloFinanciamentoCurso.gratuitoVoluntario) {
        return false;
      }
      if (_filtroFin == 2 &&
          c.modeloFinanciamento != ModeloFinanciamentoCurso.financiadoPasta &&
          c.modeloFinanciamento != ModeloFinanciamentoCurso.misto) {
        return false;
      }
      if (_filtroFin == 3 &&
          c.modeloFinanciamento != ModeloFinanciamentoCurso.pagoDireto &&
          c.modeloFinanciamento != ModeloFinanciamentoCurso.misto) {
        return false;
      }
      if (termo.isNotEmpty) {
        return c.titulo.toLowerCase().contains(termo) ||
            c.tema.toLowerCase().contains(termo) ||
            c.professorNome.toLowerCase().contains(termo);
      }
      return true;
    }).toList();

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Educação • Aluno',
            showBackButton: true,
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Scrollbar(
                  controller: _scrollController,
                  child: ListView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    children: [
                      if (meusCursos.isNotEmpty) ...[
                        Text(
                          'Meus Cursos em Andamento (${meusCursos.length})',
                          style: theme.getTextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...meusCursos.map(
                          (c) => _cardMeuCurso(theme, c, cpfLogado),
                        ),
                        const SizedBox(height: 18),
                      ],
                      Text(
                        'Catálogo de Cursos Disponíveis (${catalogo.length})',
                        style: theme.getTextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _buscaCtrl,
                        onChanged: (_) => setState(() {}),
                        cursorColor: theme.textColor,
                        style: theme.getTextStyle(fontSize: 13),
                        decoration: InputDecoration(
                          hintText: 'Buscar por tema, curso ou professor...',
                          hintStyle: theme.getTextStyle(
                            fontSize: 12.5,
                            color: theme.secondaryTextColor,
                          ),
                          prefixIcon: Icon(
                            Icons.search,
                            size: 18,
                            color: theme.secondaryTextColor,
                          ),
                          isDense: true,
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: theme.borderColor),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: theme.textColor),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _chipFiltro(theme, 0, 'Todos'),
                          _chipFiltro(theme, 1, 'Gratuitos'),
                          _chipFiltro(theme, 2, 'Financiados por Pasta'),
                          _chipFiltro(theme, 3, 'Diretos'),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (catalogo.isEmpty)
                        EstadoVazioContainer(
                          theme: theme,
                          mensagem:
                              'Nenhum curso disponível neste filtro ainda. Professores podem publicar cursos na aba Professor!',
                        )
                      else
                        ...catalogo.map(
                          (c) => _cardCatalogo(theme, c, cpfLogado),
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

  Widget _chipFiltro(AppTheme theme, int idx, String texto) {
    final ativo = _filtroFin == idx;
    return CardHoverNous(
      theme: theme,
      selecionado: ativo,
      borderRadius: 10,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      onTap: () => setState(() => _filtroFin = idx),
      child: Text(
        texto,
        style: theme.getTextStyle(
          fontSize: 11.5,
          fontWeight: ativo ? FontWeight.bold : FontWeight.normal,
          color: theme.textColor,
        ),
      ),
    );
  }

  Widget _cardMeuCurso(AppTheme theme, CursoAutogerido c, String cpfLogado) {
    final prog = c.progressoDoAluno(cpfLogado);
    final proxEvento = c.eventosCalendario
        .where((e) => e.dataHoraInicio.isAfter(DateTime.now()))
        .firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CardHoverNous(
        theme: theme,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => SalaCursoView(cursoId: c.id)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.school_outlined, color: theme.textColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.titulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.getTextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                      Text(
                        '${c.tema} • Prof. ${c.professorNome}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.getTextStyle(
                          fontSize: 12,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${(prog * 100).round()}%',
                  style: theme.getTextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: prog,
              backgroundColor: theme.borderColor.withValues(alpha: 0.25),
              color: theme.textColor,
              minHeight: 5,
            ),
            if (proxEvento != null) ...[
              const SizedBox(height: 6),
              Text(
                'Próximo evento: ${proxEvento.titulo} (${FormatadoresBr.dataHora(proxEvento.dataHoraInicio)})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.getTextStyle(
                  fontSize: 11.5,
                  color: theme.secondaryTextColor,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _cardCatalogo(AppTheme theme, CursoAutogerido c, String cpfLogado) {
    final matriculado = c.alunoEstaMatriculado(cpfLogado);
    final pendente = c.alunoEstaPendente(cpfLogado);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CardHoverNous(
        theme: theme,
        onTap: matriculado
            ? () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SalaCursoView(cursoId: c.id),
                  ),
                )
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    c.titulo,
                    style: theme.getTextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                ),
                if (c.avaliacoesCurso.isNotEmpty) ...[
                  Icon(Icons.star_rounded, size: 15, color: theme.textColor),
                  const SizedBox(width: 2),
                  Text(
                    c.notaMedia.toStringAsFixed(1),
                    style: theme.getTextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${c.tema} • Prof. ${c.professorNome} • ${c.rotuloFinanciamento}${c.valorCurso > 0 ? ' (${FormatadoresBr.moeda(c.valorCurso)})' : ''}',
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              c.descricao,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: theme.getTextStyle(fontSize: 12.5, color: theme.textColor),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${c.modulos.length} módulo(s) • ${c.totalAulas} aula(s) • ${c.alunosMatriculadosCpfs.length} aluno(s)',
                  style: theme.getTextStyle(
                    fontSize: 11.5,
                    color: theme.secondaryTextColor,
                  ),
                ),
                if (matriculado)
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.buttonColor,
                      foregroundColor: theme.buttonTextColor,
                    ),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => SalaCursoView(cursoId: c.id),
                      ),
                    ),
                    child: Text(
                      'Entrar na Sala',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: theme.buttonTextColor,
                      ),
                    ),
                  )
                else if (pendente) ...[
                  OutlinedButton.icon(
                    onPressed: null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.secondaryTextColor,
                      side: BorderSide(color: theme.borderColor),
                    ),
                    icon: const Icon(Icons.hourglass_top_rounded, size: 15),
                    label: Text(
                      'Aguardando Aprovação',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => EducacaoService.recusarOuCancelarMatricula(
                      cursoId: c.id,
                      alunoCpf: cpfLogado,
                    ),
                    child: Text(
                      'Cancelar',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        color: theme.dangerColor,
                      ),
                    ),
                  ),
                ] else
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.buttonColor,
                      foregroundColor: theme.buttonTextColor,
                    ),
                    onPressed: () => _solicitarMatricula(c),
                    child: Text(
                      'Solicitar Matrícula',
                      style: theme.getTextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: theme.buttonTextColor,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
