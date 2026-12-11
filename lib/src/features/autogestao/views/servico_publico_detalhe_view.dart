import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/features/pdv/views/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/models/servico_publico_item.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_criar_projeto_social.dart';
import 'package:nous/src/features/autogestao/views/projeto_social_detalhe_view.dart';
import 'package:nous/src/features/autogestao/views/widgets/card_hover_autogestao.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';

/// Tela base estruturada de um Serviço Público específico (ex.: Saúde, Educação,
/// Transporte Público), pronta para receber módulos dedicados e já conectada
/// aos Projetos Comunitários daquela área.
class ServicoPublicoDetalheView extends StatefulWidget {
  final ServicoPublicoItem servico;

  const ServicoPublicoDetalheView({
    super.key,
    required this.servico,
  });

  @override
  State<ServicoPublicoDetalheView> createState() =>
      _ServicoPublicoDetalheViewState();
}

class _ServicoPublicoDetalheViewState extends State<ServicoPublicoDetalheView> {
  final ScrollController _scrollController = ScrollController();
  List<ProjetoComunitario> _projetosArea = [];
  List<PastaSocial> _pastas = [];

  @override
  void initState() {
    super.initState();
    ProjetosComunitariosService.versaoAtualizacao.addListener(_carregar);
    _carregar();
  }

  @override
  void dispose() {
    ProjetosComunitariosService.versaoAtualizacao.removeListener(_carregar);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final res = await Future.wait([
      ProjetosComunitariosService.listarTodos(),
      PastasSociaisService.listarTodas(),
    ]);
    if (!mounted) return;
    final todos = res[0] as List<ProjetoComunitario>;
    final alvo = widget.servico.titulo.trim().toLowerCase();
    setState(() {
      _projetosArea = todos
          .where((p) => p.categoria.trim().toLowerCase() == alvo)
          .toList();
      _pastas = res[1] as List<PastaSocial>;
    });
  }

  Future<void> _criarProjetoNaArea(AppTheme theme) async {
    final usuario = context.read<AuthProvider>().contaAtual;
    final criado = await DialogCriarProjetoSocial.mostrar(
      context,
      theme: theme,
      criadorCpf: usuario?.cpf ?? '',
      criadorNome: usuario?.nome ?? 'Cidadão Nous',
      pastasDisponiveis: _pastas,
      categoriaInicial: widget.servico.titulo,
    );
    if (criado != null && mounted) {
      await _carregar();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final s = widget.servico;
        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: CustomAppBar(
            title: s.titulo,
            showBackButton: true,
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Scrollbar(
                  controller: _scrollController,
                  child: ListView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    children: [
                      // Cabeçalho transparente do Serviço Público
                      Container(
                        padding: const EdgeInsets.all(16),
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
                            Row(
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: theme.backgroundColor.withValues(
                                      alpha: 0.5,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: theme.borderColor,
                                    ),
                                  ),
                                  child: Icon(
                                    s.icone,
                                    size: 28,
                                    color: theme.textColor,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.titulo,
                                        style: theme.getTextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: theme.textColor,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        s.subtitulo,
                                        style: theme.getTextStyle(
                                          fontSize: 12.5,
                                          color: theme.secondaryTextColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              s.descricao,
                              style: theme.getTextStyle(
                                fontSize: 13.5,
                                color: theme.textColor,
                              ),
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton.icon(
                              onPressed: () => _criarProjetoNaArea(theme),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: theme.buttonColor,
                                foregroundColor: theme.buttonTextColor,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(Icons.add, size: 17),
                              label: Text(
                                'Propor Projeto em ${s.titulo}',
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
                      const SizedBox(height: 16),

                      // Recursos previstos do módulo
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
                              'Serviços e Ferramentas desta Área',
                              style: theme.getTextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.bold,
                                color: theme.textColor,
                              ),
                            ),
                            const SizedBox(height: 10),
                            ...s.recursosPrevistos.map((recurso) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.check_circle_outline,
                                      size: 16,
                                      color: theme.secondaryTextColor,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        recurso,
                                        style: theme.getTextStyle(
                                          fontSize: 13,
                                          color: theme.textColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Projetos Comunitários vinculados a esta área
                      Text(
                        'Projetos Comunitários em ${s.titulo} (${_projetosArea.length})',
                        style: theme.getTextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_projetosArea.isEmpty)
                        EstadoVazioContainer(
                          theme: theme,
                          mensagem:
                              'Ainda não há projetos cadastrados em ${s.titulo}. Seja o primeiro a propor uma melhoria!',
                        )
                      else
                        ..._projetosArea.map((proj) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: CardHoverAutogestao(
                              theme: theme,
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => ProjetoSocialDetalheView(
                                      projetoId: proj.id,
                                    ),
                                  ),
                                );
                              },
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.analytics_outlined,
                                    color: theme.textColor,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          proj.titulo,
                                          style: theme.getTextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: theme.textColor,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '+${proj.totalVotosPositivos} positivos • -${proj.totalVotosNegativos} negativos',
                                          style: theme.getTextStyle(
                                            fontSize: 12,
                                            color: theme.secondaryTextColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right,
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
              ),
            ),
          ),
        );
      },
    );
  }
}
