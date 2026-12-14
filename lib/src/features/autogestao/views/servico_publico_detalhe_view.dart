import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/educacao/views/educacao_aluno_view.dart';
import 'package:nous/src/features/autogestao/educacao/views/educacao_professor_view.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/problema_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/servico_publico_item.dart';
import 'package:nous/src/features/autogestao/saude/views/saude_medico_view.dart';
import 'package:nous/src/features/autogestao/saude/views/saude_paciente_view.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/autogestao/services/servicos_publicos_service.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_criar_projeto_social.dart';
import 'package:nous/src/features/autogestao/views/gerencia_servico_publico_view.dart';
import 'package:nous/src/features/autogestao/views/projeto_social_detalhe_view.dart';
import 'package:nous/src/features/autogestao/views/servico_generico_operacao_view.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';

/// Tela de entrada de qualquer Serviço Público, estruturada em destaque pela
/// Trindade Dialética: Solicitante (ex.: Aluno/Paciente), Prestador (ex.:
/// Professor/Médico) e Gerência (economia, qualificação e problemas),
/// mantendo o botão de propor projetos na área e os projetos deliberados.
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
  List<ProjetoComunitario> _projetosArea = const [];
  List<PastaSocial> _pastas = const [];
  List<PrestadorServicoPublico> _prestadores = const [];
  List<ProblemaServicoPublico> _problemas = const [];

  @override
  void initState() {
    super.initState();
    ProjetosComunitariosService.versaoAtualizacao.addListener(_carregar);
    ServicosPublicosService.versaoAtualizacao.addListener(_carregar);
    _carregar();
  }

  @override
  void dispose() {
    ProjetosComunitariosService.versaoAtualizacao.removeListener(_carregar);
    ServicosPublicosService.versaoAtualizacao.removeListener(_carregar);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final res = await Future.wait([
      ProjetosComunitariosService.listarTodos(),
      PastasSociaisService.listarTodas(),
      ServicosPublicosService.listarPrestadores(
        servicoPublicoId: widget.servico.id,
      ),
      ServicosPublicosService.listarProblemas(
        servicoPublicoId: widget.servico.id,
      ),
    ]);
    if (!mounted) return;
    final todos = res[0] as List<ProjetoComunitario>;
    final alvo = widget.servico.titulo.trim().toLowerCase();
    setState(() {
      _projetosArea = todos
          .where((p) => p.categoria.trim().toLowerCase() == alvo)
          .toList();
      _pastas = res[1] as List<PastaSocial>;
      _prestadores = res[2] as List<PrestadorServicoPublico>;
      _problemas = res[3] as List<ProblemaServicoPublico>;
    });
  }

  void _abrirSolicitante() {
    final Widget destino;
    if (widget.servico.id == 'educacao') {
      destino = const EducacaoAlunoView();
    } else if (widget.servico.id == 'saude') {
      destino = const SaudePacienteView();
    } else {
      destino = ServicoGenericoOperacaoView(
        servico: widget.servico,
        modoPrestador: false,
      );
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => destino));
  }

  void _abrirPrestador() {
    final Widget destino;
    if (widget.servico.id == 'educacao') {
      destino = const EducacaoProfessorView();
    } else if (widget.servico.id == 'saude') {
      destino = const SaudeMedicoView();
    } else {
      destino = ServicoGenericoOperacaoView(
        servico: widget.servico,
        modoPrestador: true,
      );
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => destino));
  }

  void _abrirGerencia() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GerenciaServicoPublicoView(servico: widget.servico),
      ),
    );
  }

  Future<void> _criarProjetoNaArea(AppTheme theme) async {
    final usuario = context.read<AuthProvider>().contaAtual;
    final criado = await DialogCriarProjetoSocial.mostrar(
      context,
      theme: theme,
      criadorCpf: usuario?.cpf ?? '',
      criadorNome: usuario?.nomeExibicao ?? 'Cidadão Nous',
      pastasDisponiveis: _pastas,
      categoriaInicial: widget.servico.titulo,
    );
    if (criado != null && mounted) {
      await _carregar();
    }
  }

  Widget _botaoTrindade(
    AppTheme theme, {
    required IconData icone,
    required String titulo,
    required String subtitulo,
    required VoidCallback onTap,
  }) {
    return CardHoverNous(
      theme: theme,
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: theme.backgroundColor.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: theme.borderColor.withValues(alpha: 0.7),
                  ),
                ),
                child: Icon(icone, size: 22, color: theme.textColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.getTextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: theme.secondaryTextColor,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            subtitulo,
            style: theme.getTextStyle(
              fontSize: 12,
              color: theme.secondaryTextColor,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final s = widget.servico;
        final problemasAbertos = _problemas
            .where((p) => p.status != StatusProblemaServico.resolvido)
            .length;

        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: CustomAppBar(
            title: s.titulo,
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
                      // Destaque principal: os 3 caminhos da Trindade Dialética
                      Text(
                        'Como você quer participar de ${s.titulo}?',
                        style: theme.getTextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        s.descricao,
                        style: theme.getTextStyle(
                          fontSize: 12.5,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                      const SizedBox(height: 14),
                      LayoutBuilder(
                        builder: (ctx, constraints) {
                          final largo = constraints.maxWidth >= 640;
                          final cardSolicitante = _botaoTrindade(
                            theme,
                            icone: s.iconeSolicitante,
                            titulo: s.rotuloSolicitante,
                            subtitulo: s.subtituloSolicitante,
                            onTap: _abrirSolicitante,
                          );
                          final cardPrestador = _botaoTrindade(
                            theme,
                            icone: s.iconePrestador,
                            titulo: s.rotuloPrestador,
                            subtitulo: s.subtituloPrestador,
                            onTap: _abrirPrestador,
                          );
                          final cardGerencia = _botaoTrindade(
                            theme,
                            icone: Icons.account_balance_outlined,
                            titulo: 'Gerência',
                            subtitulo:
                                '${s.subtituloGerencia} (${_prestadores.length} prestador(es) • $problemasAbertos problema(s))',
                            onTap: _abrirGerencia,
                          );

                          if (largo) {
                            return IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(child: cardSolicitante),
                                  const SizedBox(width: 10),
                                  Expanded(child: cardPrestador),
                                  const SizedBox(width: 10),
                                  Expanded(child: cardGerencia),
                                ],
                              ),
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              cardSolicitante,
                              const SizedBox(height: 10),
                              cardPrestador,
                              const SizedBox(height: 10),
                              cardGerencia,
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 18),

                      // Barra de Projetos e Proposição na Área
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Projetos de ${s.titulo} na Ágora (${_projetosArea.length})',
                              style: theme.getTextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.bold,
                                color: theme.textColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: () => _criarProjetoNaArea(theme),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: theme.buttonColor,
                              foregroundColor: theme.buttonTextColor,
                              side: BorderSide(color: theme.borderColor),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(Icons.add, size: 16),
                            label: Text(
                              'Propor Projeto',
                              style: theme.getTextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: theme.buttonTextColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (_projetosArea.isEmpty)
                        EstadoVazioContainer(
                          theme: theme,
                          mensagem:
                              'Ainda não há projetos cadastrados em ${s.titulo}. Proponha uma melhoria ou financiamento pela Ágora!',
                        )
                      else
                        ..._projetosArea.map((proj) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: CardHoverNous(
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
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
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
