import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/controllers/navegacao_universal_controller.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/floating_bottom_nav_bar.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/controllers/governanca_controller.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/models/servico_publico_item.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_criar_pasta_social.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_criar_projeto_social.dart';
import 'package:nous/src/features/autogestao/views/pasta_social_detalhe_view.dart';
import 'package:nous/src/features/autogestao/views/projeto_social_detalhe_view.dart';
import 'package:nous/src/features/autogestao/views/servico_publico_detalhe_view.dart';
import 'package:nous/src/features/autogestao/views/servicos_publicos_view.dart';
import 'package:nous/src/features/autogestao/views/widgets/secao_gestao_social_widget.dart';
import 'package:nous/src/features/autogestao/views/widgets/secao_projetos_governanca_widget.dart';
import 'package:nous/src/features/autogestao/views/widgets/secao_servicos_publicos_widget.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';

/// Tela principal de "Governança e Gestão" (Slot 4, sub-índice 1).
/// Organizada em 4 blocos retangulares empilhados:
/// 1) Serviços Públicos, 2) Gestão Social (Pastas), 3) Projetos, 4) Meus Projetos.
class GovernancaGestaoView extends StatefulWidget {
  const GovernancaGestaoView({super.key});

  @override
  State<GovernancaGestaoView> createState() => _GovernancaGestaoViewState();
}

class _GovernancaGestaoViewState extends State<GovernancaGestaoView> {
  late final GovernancaController _controller;
  final ScrollController _scrollController = ScrollController();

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

  void _abrirTodosServicos() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ServicosPublicosView()),
    );
  }

  void _abrirServico(ServicoPublicoItem servico) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ServicoPublicoDetalheView(servico: servico),
      ),
    );
  }

  void _abrirPasta(PastaSocial pasta) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PastaSocialDetalheView(pastaId: pasta.id),
      ),
    );
  }

  void _abrirProjeto(ProjetoComunitario projeto) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProjetoSocialDetalheView(projetoId: projeto.id),
      ),
    );
  }

  Future<void> _criarNovaPasta(AppTheme theme) async {
    final usuario = context.read<AuthProvider>().contaAtual;
    final criada = await DialogCriarPastaSocial.mostrar(
      context,
      theme: theme,
      criadorCpf: usuario?.cpf ?? '',
      criadorNome: usuario?.nomeExibicao ?? 'Cidadão Nous',
    );
    if (criada != null && mounted) {
      _abrirPasta(criada);
    }
  }

  Future<void> _criarNovoProjeto(AppTheme theme) async {
    final usuario = context.read<AuthProvider>().contaAtual;
    final criado = await DialogCriarProjetoSocial.mostrar(
      context,
      theme: theme,
      criadorCpf: usuario?.cpf ?? '',
      criadorNome: usuario?.nomeExibicao ?? 'Cidadão Nous',
      pastasDisponiveis: _controller.pastas,
    );
    if (criado != null && mounted) {
      _abrirProjeto(criado);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cpfLogado = context.watch<AuthProvider>().contaAtual?.cpf ?? '';

    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final scaffold = Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: const CustomAppBar(
            title: 'Autogestão',
            showBackButton: false,
          ),
          body: SafeArea(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                if (_controller.carregando && _controller.pastas.isEmpty) {
                  return Center(
                    child: CircularProgressIndicator(color: theme.textColor),
                  );
                }

                final pastasParticipando = _controller.pastasQueParticipo(
                  cpfLogado,
                );
                final projetosInteragidos = _controller.projetosInteragidos(
                  cpfLogado,
                );
                final meusProjetos = _controller.meusProjetos(cpfLogado);

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 780),
                    child: Scrollbar(
                      controller: _scrollController,
                      child: ListView(
                        controller: _scrollController,
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 104),
                        children: [
                          SecaoServicosPublicosWidget(
                            theme: theme,
                            onAbrirTodosServicos: _abrirTodosServicos,
                            onAbrirServico: _abrirServico,
                          ),
                          const SizedBox(height: 14),
                          SecaoGestaoSocialWidget(
                            theme: theme,
                            pastasDisponiveis:
                                _controller.pastasDisponiveisFiltradas,
                            pastasParticipando: pastasParticipando,
                            onBuscarPastas: _controller.definirBuscaPastas,
                            onAbrirPasta: _abrirPasta,
                            onNovaPasta: () => _criarNovaPasta(theme),
                          ),
                          const SizedBox(height: 14),
                          SecaoProjetosGovernancaWidget(
                            theme: theme,
                            titulo: 'Projetos',
                            mensagemVazia:
                                'Os projetos que você votar ou demonstrar interesse aparecerão aqui.',
                            projetos: projetosInteragidos,
                            onAbrirProjeto: _abrirProjeto,
                          ),
                          const SizedBox(height: 14),
                          SecaoProjetosGovernancaWidget(
                            theme: theme,
                            titulo: 'Meus Projetos',
                            mensagemVazia:
                                'Você ainda não publicou nenhum projeto. Toque em "Criar Projeto" para propor uma melhoria.',
                            projetos: meusProjetos,
                            onAbrirProjeto: _abrirProjeto,
                            onCriarProjeto: () => _criarNovoProjeto(theme),
                          ),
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
                subIndiceSelecionado: 1,
              ),
            ),
          ],
        );
      },
    );
  }
}
