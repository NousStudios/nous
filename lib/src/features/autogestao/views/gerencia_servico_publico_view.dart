import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/formatadores_br.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/dialog_padrao_nous.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/models/prestador_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/problema_servico_publico.dart';
import 'package:nous/src/features/autogestao/models/servico_publico_item.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/autogestao/services/servicos_publicos_service.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_avaliar_entidade_servico.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_criar_projeto_social.dart';
import 'package:nous/src/features/autogestao/views/dialogs/dialog_relatar_problema_servico.dart';
import 'package:nous/src/features/autogestao/views/projeto_social_detalhe_view.dart';
import 'package:nous/src/features/autogestao/views/widgets/gerencia_secoes_widget.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';

/// Terceiro pilar da Trindade Dialética dos Serviços Públicos: a GERÊNCIA.
class GerenciaServicoPublicoView extends StatefulWidget {
  final ServicoPublicoItem servico;

  const GerenciaServicoPublicoView({
    super.key,
    required this.servico,
  });

  @override
  State<GerenciaServicoPublicoView> createState() =>
      _GerenciaServicoPublicoViewState();
}

class _GerenciaServicoPublicoViewState
    extends State<GerenciaServicoPublicoView> {
  final ScrollController _scrollController = ScrollController();
  int _aba = 0; // 0: Economia, 1: Prestadores, 2: Problemas
  int _filtroProblema = 0; // 0: Todos, 1: Humanos, 2: Técnicos, 3: Resolvidos

  List<PrestadorServicoPublico> _prestadores = const [];
  List<ProblemaServicoPublico> _problemas = const [];
  List<PastaSocial> _pastas = const [];
  List<ProjetoComunitario> _projetos = const [];

  @override
  void initState() {
    super.initState();
    ServicosPublicosService.versaoAtualizacao.addListener(_carregar);
    PastasSociaisService.versaoAtualizacao.addListener(_carregar);
    ProjetosComunitariosService.versaoAtualizacao.addListener(_carregar);
    _carregar();
  }

  @override
  void dispose() {
    ServicosPublicosService.versaoAtualizacao.removeListener(_carregar);
    PastasSociaisService.versaoAtualizacao.removeListener(_carregar);
    ProjetosComunitariosService.versaoAtualizacao.removeListener(_carregar);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final res = await Future.wait([
      ServicosPublicosService.listarPrestadores(
        servicoPublicoId: widget.servico.id,
      ),
      ServicosPublicosService.listarProblemas(
        servicoPublicoId: widget.servico.id,
      ),
      PastasSociaisService.listarTodas(),
      ProjetosComunitariosService.listarTodos(),
    ]);
    if (!mounted) return;
    final alvo = widget.servico.titulo.trim().toLowerCase();
    setState(() {
      _prestadores = res[0] as List<PrestadorServicoPublico>;
      _problemas = res[1] as List<ProblemaServicoPublico>;
      _pastas = res[2] as List<PastaSocial>;
      _projetos = (res[3] as List<ProjetoComunitario>)
          .where((p) => p.categoria.trim().toLowerCase() == alvo)
          .toList();
    });
  }

  Future<void> _relatarProblema(AppTheme theme) async {
    final usuario = context.read<AuthProvider>().contaAtual;
    await DialogRelatarProblemaServico.mostrar(
      context,
      theme: theme,
      servico: widget.servico,
      autorCpf: usuario?.cpf ?? '',
      autorNome: usuario?.nomeExibicao ?? 'Cidadão Nous',
      papelInicial: widget.servico.rotuloSolicitante,
    );
  }

  Future<void> _levarParaAgora(
    AppTheme theme,
    ProblemaServicoPublico prob,
  ) async {
    final usuario = context.read<AuthProvider>().contaAtual;
    final criado = await DialogCriarProjetoSocial.mostrar(
      context,
      theme: theme,
      criadorCpf: usuario?.cpf ?? '',
      criadorNome: usuario?.nomeExibicao ?? 'Cidadão Nous',
      pastasDisponiveis: _pastas,
      categoriaInicial: widget.servico.titulo,
      tituloInicial: 'Solução: ${prob.titulo}',
      descricaoInicial:
          'Origem: Gerência de ${widget.servico.titulo} (${prob.rotuloCategoria}).\n\n${prob.descricao}',
    );
    if (criado != null) {
      await ServicosPublicosService.vincularProjetoAgora(
        problemaId: prob.id,
        projetoAgoraId: criado.id,
      );
      if (mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ProjetoSocialDetalheView(projetoId: criado.id),
          ),
        );
      }
    }
  }

  Future<void> _responderProblema(
    AppTheme theme,
    ProblemaServicoPublico prob,
  ) async {
    final ctrl = TextEditingController();
    String? erro;
    final texto = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => DialogPadraoNous(
          theme: theme,
          maxWidth: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Responder na Gerência',
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
              const SizedBox(height: 12),
              ThemedTextField(
                theme: theme,
                controller: ctrl,
                label: 'Sua resposta ou encaminhamento',
                linhas: 3,
                obrigatorio: true,
              ),
              if (erro != null) ...[
                const SizedBox(height: 8),
                Text(
                  erro!,
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: theme.dangerColor,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(
                      'Cancelar',
                      style: theme.getTextStyle(
                        color: theme.secondaryTextColor,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: theme.buttonColor,
                      foregroundColor: theme.buttonTextColor,
                      side: BorderSide(color: theme.borderColor),
                    ),
                    onPressed: () {
                      final limpo = ctrl.text.trim();
                      if (limpo.isEmpty) {
                        setStateDialog(() => erro = 'Escreva sua resposta.');
                        return;
                      }
                      Navigator.of(ctx).pop(limpo);
                    },
                    child: Text(
                      'Publicar',
                      style: theme.getTextStyle(color: theme.buttonTextColor),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    ctrl.dispose();
    if (texto == null || texto.isEmpty || !mounted) return;
    final usuario = context.read<AuthProvider>().contaAtual;
    await ServicosPublicosService.adicionarRespostaProblema(
      problemaId: prob.id,
      autorCpf: usuario?.cpf ?? '',
      autorNome: usuario?.nomeExibicao ?? 'Cidadão Nous',
      papelAutor: 'Gerência',
      texto: texto,
    );
  }

  Future<void> _avaliarPrestador(
    AppTheme theme,
    PrestadorServicoPublico prest,
  ) async {
    final res = await DialogAvaliarEntidadeServico.mostrar(
      context,
      theme: theme,
      titulo: 'Avaliar ${prest.nome}',
      subtitulo: '${prest.cargo} • ${widget.servico.titulo}',
    );
    if (res == null || !mounted) return;
    final usuario = context.read<AuthProvider>().contaAtual;
    await ServicosPublicosService.avaliarPrestador(
      prestadorId: prest.id,
      autorCpf: usuario?.cpf ?? '',
      autorNome: usuario?.nomeExibicao ?? 'Cidadão Nous',
      nota: res.nota,
      comentario: res.comentario,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final remunerados = _prestadores
            .where((p) => p.tipoVinculo != TipoVinculoServicoPublico.voluntario)
            .toList();
        final folhaDeclarada = remunerados.fold<double>(
          0.0,
          (acc, p) => acc + p.valorRemuneracaoMensal,
        );
        final problemasAbertos = _problemas
            .where((p) => p.status != StatusProblemaServico.resolvido)
            .length;

        final probsFiltrados = _problemas.where((p) {
          if (_filtroProblema == 1) {
            return p.categoria == CategoriaProblemaServico.humano;
          }
          if (_filtroProblema == 2) {
            return p.categoria == CategoriaProblemaServico.tecnico;
          }
          if (_filtroProblema == 3) {
            return p.status == StatusProblemaServico.resolvido;
          }
          return true;
        }).toList();

        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: CustomAppBar(
            title: 'Gerência • ${widget.servico.titulo}',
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
                      _blocoResumo(
                        theme,
                        folhaDeclarada: folhaDeclarada,
                        totalPrestadores: _prestadores.length,
                        voluntarios: _prestadores.length - remunerados.length,
                        problemasAbertos: problemasAbertos,
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _chipAba(theme, 0, 'Economia e Pastas'),
                          _chipAba(
                            theme,
                            1,
                            '${widget.servico.rotuloPrestador}s (${_prestadores.length})',
                          ),
                          _chipAba(
                            theme,
                            2,
                            'Problemas (${_problemas.length})',
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (_aba == 0)
                        GerenciaSecoesWidget.secaoEconomia(
                          context,
                          theme: theme,
                          servico: widget.servico,
                          pastas: _pastas,
                          projetos: _projetos,
                        ),
                      if (_aba == 1)
                        GerenciaSecoesWidget.secaoPrestadores(
                          context,
                          theme: theme,
                          servico: widget.servico,
                          prestadores: _prestadores,
                          onAvaliar: (p) => _avaliarPrestador(theme, p),
                        ),
                      if (_aba == 2) _secaoProblemas(theme, probsFiltrados),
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

  Widget _blocoResumo(
    AppTheme theme, {
    required double folhaDeclarada,
    required int totalPrestadores,
    required int voluntarios,
    required int problemasAbertos,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.65)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Transparência Dialética — ${widget.servico.titulo}',
            style: theme.getTextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Dados econômicos, qualificações e problemas da plataforma são abertos à comunidade. Dados clínicos e notas individuais permanecem sob sigilo.',
            style: theme.getTextStyle(
              fontSize: 12,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _metrica(
                theme,
                'Folha Declarada/mês',
                FormatadoresBr.moeda(folhaDeclarada),
              ),
              _metrica(
                theme,
                'Prestadores',
                '$totalPrestadores ($voluntarios vol.)',
              ),
              _metrica(theme, 'Problemas Abertos', '$problemasAbertos'),
              _metrica(theme, 'Projetos na Ágora', '${_projetos.length}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metrica(AppTheme theme, String rotulo, String valor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            rotulo,
            style: theme.getTextStyle(
              fontSize: 11,
              color: theme.secondaryTextColor,
            ),
          ),
          Text(
            valor,
            style: theme.getTextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _chipAba(AppTheme theme, int indice, String texto) {
    final ativo = _aba == indice;
    return CardHoverNous(
      theme: theme,
      selecionado: ativo,
      borderRadius: 10,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      onTap: () => setState(() => _aba = indice),
      child: Text(
        texto,
        style: theme.getTextStyle(
          fontSize: 12.5,
          fontWeight: ativo ? FontWeight.bold : FontWeight.normal,
          color: theme.textColor,
        ),
      ),
    );
  }

  Widget _secaoProblemas(
    AppTheme theme,
    List<ProblemaServicoPublico> filtrados,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _chipFiltroProb(theme, 0, 'Todos'),
                _chipFiltroProb(theme, 1, 'Humanos'),
                _chipFiltroProb(theme, 2, 'Técnicos'),
                _chipFiltroProb(theme, 3, 'Resolvidos'),
              ],
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.buttonColor,
                foregroundColor: theme.buttonTextColor,
              ),
              onPressed: () => _relatarProblema(theme),
              icon: const Icon(Icons.report_problem_outlined, size: 16),
              label: Text(
                'Relatar Problema',
                style: theme.getTextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: theme.buttonTextColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (filtrados.isEmpty)
          EstadoVazioContainer(
            theme: theme,
            mensagem:
                'Nenhum problema relatado neste filtro. Transparência ativa para falhas humanas ou da plataforma.',
          )
        else
          ...filtrados.map(
            (prob) => GerenciaSecoesWidget.cardProblema(
              context,
              theme: theme,
              prob: prob,
              onResponder: () => _responderProblema(theme, prob),
              onLevarParaAgora: () => _levarParaAgora(theme, prob),
              onMarcarResolvido: () async {
                final u = context.read<AuthProvider>().contaAtual;
                await ServicosPublicosService.marcarProblemaResolvido(
                  problemaId: prob.id,
                  autorCpf: u?.cpf ?? '',
                  autorNome: u?.nomeExibicao ?? 'Cidadão Nous',
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _chipFiltroProb(AppTheme theme, int idx, String label) {
    final ativo = _filtroProblema == idx;
    return CardHoverNous(
      theme: theme,
      selecionado: ativo,
      borderRadius: 10,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      onTap: () => setState(() => _filtroProblema = idx),
      child: Text(
        label,
        style: theme.getTextStyle(
          fontSize: 11.5,
          fontWeight: ativo ? FontWeight.bold : FontWeight.normal,
          color: theme.textColor,
        ),
      ),
    );
  }
}
