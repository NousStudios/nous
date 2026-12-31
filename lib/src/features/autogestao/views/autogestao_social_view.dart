import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/controllers/navegacao_universal_controller.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/core/widgets/floating_bottom_nav_bar.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/controllers/governanca_controller.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_criar_projeto_social.dart';
import 'package:nous/src/features/autogestao/views/projeto_social_detalhe_view.dart';
import 'package:nous/src/features/autogestao/views/widgets/card_hover_autogestao.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';

/// Tela "Autogestão Social" (Slot 4, sub-índice 0):
/// Ágora de Deliberações e Democracia Direta com visão consolidada dos projetos
/// em votação, propostas alternativas e transparência financeira das pastas.
class AutogestaoSocialView extends StatefulWidget {
  const AutogestaoSocialView({super.key});

  @override
  State<AutogestaoSocialView> createState() => _AutogestaoSocialViewState();
}

class _AutogestaoSocialViewState extends State<AutogestaoSocialView> {
  late final GovernancaController _controller;
  final ScrollController _scrollController = ScrollController();
  int _filtro = 0; // 0: Todos, 1: Em votação, 2: Com alternativas, 3: Em execução

  @override
  void initState() {
    super.initState();
    _controller = GovernancaController();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _moeda(double v) => 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

  Future<void> _criarProjeto(AppTheme theme) async {
    final usuario = context.read<AuthProvider>().contaAtual;
    final criado = await DialogCriarProjetoSocial.mostrar(
      context,
      theme: theme,
      criadorCpf: usuario?.cpf ?? '',
      criadorNome: usuario?.nomeExibicao ?? 'Cidadão Nous',
      pastasDisponiveis: _controller.pastas,
    );
    if (criado != null && mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ProjetoSocialDetalheView(projetoId: criado.id),
        ),
      );
    }
  }

  List<ProjetoComunitario> _filtrar(List<ProjetoComunitario> todos) {
    switch (_filtro) {
      case 1:
        return todos
            .where((p) => p.status == StatusProjetoComunitario.aberto)
            .toList();
      case 2:
        return todos.where((p) => p.propostasAlternativas.isNotEmpty).toList();
      case 3:
        return todos
            .where((p) => p.status == StatusProjetoComunitario.emAndamento)
            .toList();
      default:
        return todos;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final scaffold = Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Ágora',
            showBackButton: false,
          ),
          body: SafeArea(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final projetos = _filtrar(_controller.projetos);

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 780),
                    child: Scrollbar(
                      controller: _scrollController,
                      child: ListView(
                        controller: _scrollController,
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 104),
                        children: [
                          // Painel Resumo da Ágora e Transparência Coletiva
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: theme.cardBackgroundColor,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: theme.borderColor.withValues(alpha: 0.7),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Ágora de Democracia Direta',
                                  style: theme.getTextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: theme.textColor,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Delibere sobre projetos da comunidade com votos públicos justificados e acompanhe o orçamento aberto das pastas.',
                                  style: theme.getTextStyle(
                                    fontSize: 12.5,
                                    color: theme.secondaryTextColor,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _buildMetrica(
                                        theme,
                                        rotulo: 'Saldo nas Pastas',
                                        valor: _moeda(
                                          _controller.saldoTotalPastas,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _buildMetrica(
                                        theme,
                                        rotulo: 'Projetos Ativos',
                                        valor: '${_controller.projetos.length}',
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _buildMetrica(
                                        theme,
                                        rotulo: 'Pastas Abertas',
                                        valor: '${_controller.pastas.length}',
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton.icon(
                                  onPressed: () => _criarProjeto(theme),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: theme.buttonColor,
                                    foregroundColor: theme.buttonTextColor,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  icon: const Icon(Icons.add, size: 17),
                                  label: Text(
                                    'Propor Novo Projeto',
                                    style: theme.getTextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: theme.buttonTextColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Filtros da Ágora
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _buildChipFiltro(theme, 0, 'Todos'),
                              _buildChipFiltro(theme, 1, 'Em Votação'),
                              _buildChipFiltro(theme, 2, 'Com Alternativas'),
                              _buildChipFiltro(theme, 3, 'Em Execução'),
                            ],
                          ),
                          const SizedBox(height: 14),

                          if (projetos.isEmpty)
                            EstadoVazioContainer(
                              theme: theme,
                              mensagem:
                                  'Nenhum projeto encontrado para este filtro. Proponha o primeiro projeto da comunidade!',
                            )
                          else
                            ...projetos.map((proj) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: CardHoverAutogestao(
                                  theme: theme,
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            ProjetoSocialDetalheView(
                                              projetoId: proj.id,
                                            ),
                                      ),
                                    );
                                  },
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              proj.titulo,
                                              style: theme.getTextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.bold,
                                                color: theme.textColor,
                                              ),
                                            ),
                                          ),
                                          if (proj.orcamentoSolicitado > 0)
                                            Text(
                                              _moeda(proj.orcamentoSolicitado),
                                              style: theme.getTextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: theme.textColor,
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${proj.categoria}${proj.pastaNome.isNotEmpty ? " • Pasta ${proj.pastaNome}" : ""}',
                                        style: theme.getTextStyle(
                                          fontSize: 11.5,
                                          color: theme.secondaryTextColor,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        proj.descricao,
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.getTextStyle(
                                          fontSize: 13,
                                          color: theme.textColor,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.thumb_up_outlined,
                                            size: 14,
                                            color: theme.textColor,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '${proj.totalVotosPositivos}',
                                            style: theme.getTextStyle(
                                              fontSize: 12,
                                              color: theme.textColor,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Icon(
                                            Icons.thumb_down_outlined,
                                            size: 14,
                                            color: theme.textColor,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '${proj.totalVotosNegativos}',
                                            style: theme.getTextStyle(
                                              fontSize: 12,
                                              color: theme.textColor,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              '${proj.propostasAlternativas.length} alternativa(s)',
                                              style: theme.getTextStyle(
                                                fontSize: 11.5,
                                                color: theme.secondaryTextColor,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            'Deliberar →',
                                            style: theme.getTextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: theme.textColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        if (DentroDaCascaUniversalScope.de(context)) {
          return scaffold;
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            scaffold,
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: FloatingBottomNavBar(
                maxWidth: FloatingBottomNavBar.larguraPadrao,
                slotSelecionado: 4,
                subIndiceSelecionado: 0,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMetrica(
    AppTheme theme, {
    required String rotulo,
    required String valor,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            rotulo,
            style: theme.getTextStyle(
              fontSize: 10.5,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            valor,
            style: theme.getTextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChipFiltro(AppTheme theme, int id, String rotulo) {
    final ativo = _filtro == id;
    return ChoiceChip(
      selected: ativo,
      showCheckmark: false,
      label: Text(
        rotulo,
        style: theme.getTextStyle(
          fontSize: 12,
          fontWeight: ativo ? FontWeight.bold : FontWeight.normal,
          color: theme.textColor,
        ),
      ),
      selectedColor: theme.borderColor.withValues(alpha: 0.30),
      backgroundColor: theme.cardBackgroundColor,
      side: BorderSide(
        color: ativo ? theme.textColor : theme.borderColor,
      ),
      onSelected: (_) => setState(() => _filtro = id),
    );
  }
}
