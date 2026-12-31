import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/controllers/navegacao_universal_controller.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/floating_bottom_nav_bar.dart';
import 'package:nous/src/features/busca/controllers/busca_mapa_controller.dart';
import 'package:nous/src/features/busca/views/detalhes_produto_mercado_view.dart';
import 'package:nous/src/features/busca/views/dialogs/dialog_adicionar_carrinho_variantes.dart';
import 'package:nous/src/features/busca/views/widgets/barra_busca_universal_mapa.dart';
import 'package:nous/src/features/busca/views/widgets/card_resumo_entidade_mapa.dart';
import 'package:nous/src/features/busca/views/widgets/card_resumo_rota_mapa.dart';
import 'package:nous/src/features/busca/views/widgets/catalogo_produtos/grade_produtos_mercado_widget.dart';
import 'package:nous/src/features/busca/views/widgets/hud_navegacao_ativa.dart';
import 'package:nous/src/features/busca/views/widgets/lista_resultados_busca_mapa.dart';
import 'package:nous/src/features/busca/views/widgets/painel_rotas_mapa.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/delivery/services/delivery_service.dart';
import 'package:nous/src/features/delivery/views/widgets/card_acompanhamento_solicitante_mapa.dart';
import 'package:nous/src/features/delivery/views/widgets/card_corrida_ativa_mapa.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/views/dados_perfil_view.dart';

/// Camada de overlays sobre o mapa interativo (busca universal, catálogo,
/// controles de zoom/rotação, cards de corrida e barra inferior flutuante).
class BuscaMapaOverlaysWidget extends StatelessWidget {
  final BuscaMapaController controller;
  final AppTheme theme;
  final Loja? lojaFretesOnline;
  final GlobalKey barraBuscaKey;
  final TextEditingController buscaTextController;
  final FocusNode buscaFocusNode;
  final void Function(CorridaFrete) onTracarRotaCorridaAtiva;
  final Future<void> Function(CorridaFrete, AppTheme) onAvancarEtapaCorrida;
  final Future<void> Function(LatLng, AppTheme) onAbrirCriarProjetoNoPonto;

  const BuscaMapaOverlaysWidget({
    super.key,
    required this.controller,
    required this.theme,
    required this.lojaFretesOnline,
    required this.barraBuscaKey,
    required this.buscaTextController,
    required this.buscaFocusNode,
    required this.onTracarRotaCorridaAtiva,
    required this.onAvancarEtapaCorrida,
    required this.onAbrirCriarProjetoNoPonto,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final temCardEntidade = controller.lojaSelecionada != null ||
            controller.perfilSelecionado != null ||
            controller.projetoSelecionado != null ||
            controller.pontoMapaSelecionado != null;
        final temCardRotaInferior = controller.modoRota &&
            controller.rotaAtual != null &&
            !controller.navegandoAoVivo;
        final baseNav = 98.0 + MediaQuery.paddingOf(context).bottom;
        final botoesBottom = (temCardRotaInferior || temCardEntidade)
            ? baseNav + 114
            : baseNav + 6;
        final cardCorridaBottom = (temCardRotaInferior || temCardEntidade)
            ? baseNav + 118
            : baseNav;

        return Stack(
          children: [
            if (controller.navegandoAoVivo)
              Positioned.fill(
                child: HudNavegacaoAtiva(controller: controller, theme: theme),
              )
            else if (controller.exibirCatalogoComercial)
              Positioned.fill(
                child: Container(
                  color: theme.backgroundColor,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 600),
                            child: BarraBuscaUniversalMapa(
                              key: barraBuscaKey,
                              controller: controller,
                              textController: buscaTextController,
                              focusNode: buscaFocusNode,
                              theme: theme,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GradeProdutosMercadoWidget(
                          controller: controller,
                          theme: theme,
                          onAbrirDetalhes: (produto) {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    DetalhesProdutoMercadoView(produto: produto),
                              ),
                            );
                          },
                          onAdicionarAoCarrinho: (produto, _) {
                            final pdv = context.read<PdvProvider>();
                            showDialog<void>(
                              context: context,
                              builder: (ctx) => DialogAdicionarCarrinhoVariantes(
                                produto: produto,
                                theme: theme,
                                pdv: pdv,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Positioned(
                top: 12,
                left: 14,
                right: 14,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (controller.modoRota)
                          PainelRotasMapa(controller: controller, theme: theme)
                        else
                          BarraBuscaUniversalMapa(
                            key: barraBuscaKey,
                            controller: controller,
                            textController: buscaTextController,
                            focusNode: buscaFocusNode,
                            theme: theme,
                          ),
                        if (controller.painelBuscaExpandido &&
                            !controller.modoRota) ...[
                          const SizedBox(height: 8),
                          ListaResultadosBuscaMapa(
                            controller: controller,
                            theme: theme,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            if (!controller.painelBuscaExpandido &&
                !controller.exibirCatalogoComercial &&
                !controller.navegandoAoVivo)
              Positioned(
                left: 14,
                bottom: botoesBottom,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _botaoFlutuanteMapa(
                      icone: Icons.remove_rounded,
                      tooltip: 'Afastar zoom',
                      tamanho: 36,
                      tamanhoIcone: 18,
                      onTap: () => controller.alterarZoom(-1.2),
                    ),
                    const SizedBox(width: 8),
                    _botaoFlutuanteMapa(
                      icone: Icons.add_rounded,
                      tooltip: 'Aproximar zoom',
                      tamanho: 36,
                      tamanhoIcone: 18,
                      onTap: () => controller.alterarZoom(1.2),
                    ),
                  ],
                ),
              ),
            if (!controller.painelBuscaExpandido &&
                !controller.exibirCatalogoComercial &&
                !controller.navegandoAoVivo)
              Positioned(
                right: 14,
                bottom: botoesBottom,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (lojaFretesOnline != null) ...[
                      _botaoFlutuanteMapa(
                        icone: lojaFretesOnline!
                                .configuracaoMotorista
                                ?.veiculoAtivo
                                ?.tipo
                                .icone ??
                            Icons.two_wheeler_rounded,
                        tooltip: 'Gestão Fretes (${lojaFretesOnline!.nome})',
                        ativo: true,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => DadosPerfilView(
                                lojaId: lojaFretesOnline!.id,
                                abaInicial: AbaLoja.gestao,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                    ],
                    _botaoFlutuanteMapa(
                      icone: Icons.alt_route_rounded,
                      tooltip: 'Rotas e Motoristas',
                      ativo: controller.modoRota,
                      onTap: () {
                        if (controller.modoRota) {
                          controller.fecharModoRota();
                        } else {
                          controller.abrirModoRota();
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    _botaoFlutuanteMapa(
                      icone: Icons.my_location_rounded,
                      tooltip: 'Centralizar na minha localização',
                      onTap: controller.centralizarNoUsuario,
                    ),
                  ],
                ),
              ),
            ValueListenableBuilder<CorridaFrete?>(
              valueListenable: DeliveryService.corridaAtivaNotifier,
              builder: (context, corridaAtiva, _) {
                if (corridaAtiva == null ||
                    controller.painelBuscaExpandido ||
                    controller.exibirCatalogoComercial) {
                  return const SizedBox.shrink();
                }
                return Positioned(
                  left: 14,
                  right: 14,
                  bottom: cardCorridaBottom,
                  child: CardCorridaAtivaMapa(
                    theme: theme,
                    corrida: corridaAtiva,
                    onAbrirRotaNoMapa: () =>
                        onTracarRotaCorridaAtiva(corridaAtiva),
                    onAvancarEtapa: () =>
                        onAvancarEtapaCorrida(corridaAtiva, theme),
                  ),
                );
              },
            ),
            ValueListenableBuilder<CorridaFrete?>(
              valueListenable: DeliveryService.corridaSolicitadaAtivaNotifier,
              builder: (context, corridaSolicitada, _) {
                if (corridaSolicitada == null ||
                    controller.painelBuscaExpandido ||
                    controller.exibirCatalogoComercial) {
                  return const SizedBox.shrink();
                }
                return Positioned(
                  left: 14,
                  right: 14,
                  bottom: cardCorridaBottom,
                  child: CardAcompanhamentoSolicitanteMapa(
                    theme: theme,
                    corrida: corridaSolicitada,
                    onResponderNegociacao: (aceitar) async {
                      final atualizada =
                          await DeliveryService.responderNegociacao(
                        corrida: corridaSolicitada,
                        aceitar: aceitar,
                      );
                      DeliveryService.corridaSolicitadaAtivaNotifier.value =
                          atualizada;
                    },
                    onCancelarSolicitacao: () =>
                        DeliveryService.cancelarSolicitacao(corridaSolicitada),
                  ),
                );
              },
            ),
            if (temCardRotaInferior && !controller.painelBuscaExpandido)
              Positioned(
                left: 14,
                right: 14,
                bottom: baseNav,
                child: CardResumoRotaMapa(controller: controller, theme: theme),
              )
            else if (temCardEntidade &&
                !controller.painelBuscaExpandido &&
                !controller.navegandoAoVivo)
              Positioned(
                left: 14,
                right: 14,
                bottom: baseNav,
                child: CardResumoEntidadeMapa(
                  controller: controller,
                  theme: theme,
                  onCriarProjetoNoPonto: () {
                    final ponto = controller.pontoMapaSelecionado;
                    if (ponto != null) {
                      onAbrirCriarProjetoNoPonto(ponto, theme);
                    }
                  },
                ),
              ),
            if (!controller.navegandoAoVivo &&
                !DentroDaCascaUniversalScope.de(context))
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Center(
                  child: FloatingBottomNavBar(
                    maxWidth: FloatingBottomNavBar.larguraPadrao,
                    slotSelecionado: 2,
                    subIndiceSelecionado: 0,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _botaoFlutuanteMapa({
    required IconData icone,
    required String tooltip,
    required VoidCallback onTap,
    bool ativo = false,
    double tamanho = 46,
    double tamanhoIcone = 22,
  }) {
    return Material(
      color: ativo
          ? theme.buttonColor
          : theme.cardBackgroundColor.withValues(alpha: 0.94),
      shape: CircleBorder(
        side: BorderSide(
          color: ativo
              ? theme.buttonColor
              : theme.borderColor.withValues(alpha: 0.85),
          width: 1.2,
        ),
      ),
      elevation: 6,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: tamanho,
            height: tamanho,
            child: Icon(
              icone,
              size: tamanhoIcone,
              color: ativo ? theme.buttonTextColor : theme.textColor,
            ),
          ),
        ),
      ),
    );
  }
}
