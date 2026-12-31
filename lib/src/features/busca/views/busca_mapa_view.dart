import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/controllers/navegacao_universal_controller.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/busca/controllers/busca_mapa_controller.dart';
import 'package:nous/src/features/busca/controllers/helpers/busca_mapa_camera_e_espelhamento_helper.dart';
import 'package:nous/src/features/busca/controllers/helpers/busca_mapa_corridas_helper.dart';
import 'package:nous/src/features/busca/services/mapa_espelhamento_service.dart';
import 'package:nous/src/features/busca/services/mapa_geo_service.dart';
import 'package:nous/src/features/busca/services/mapa_presenca_ao_vivo_service.dart';
import 'package:nous/src/features/busca/services/mapa_tile_cache_service.dart';
import 'package:nous/src/features/busca/views/dialogs/dialog_criar_projeto_mapa.dart';
import 'package:nous/src/features/busca/views/widgets/busca_mapa_overlays_widget.dart';
import 'package:nous/src/features/busca/views/widgets/marcadores_mapa_widget.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/services/delivery_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/timeline/services/timeline_service.dart';

/// Tela de Busca Universal & Mapa Interativo do Nous.
class BuscaMapaView extends StatefulWidget {
  static bool telaAberta = false;
  final Loja? lojaDestinoInicial;

  const BuscaMapaView({super.key, this.lojaDestinoInicial});

  @override
  State<BuscaMapaView> createState() => _BuscaMapaViewState();
}

class _BuscaMapaViewState extends State<BuscaMapaView>
    with TickerProviderStateMixin {
  final BuscaMapaController _controller = BuscaMapaController();
  final TextEditingController _buscaTextController = TextEditingController();
  final FocusNode _buscaFocusNode = FocusNode();
  final GlobalKey _barraBuscaKey = GlobalKey();
  final ValueNotifier<bool> _navegandoAoVivoNotifier = ValueNotifier<bool>(false);
  final NousCachedTileProvider _tileProvider = NousCachedTileProvider();
  Timer? _debounceRede;
  StreamSubscription<Position>? _subGps;
  AnimationController? _cameraAnimController;
  late final AnimationController _rotaAnimController;
  PdvProvider? _pdvProviderRef;
  DateTime? _ultimoBroadcastGpsMotorista;

  @override
  void initState() {
    super.initState();
    BuscaMapaView.telaAberta = true;
    _rotaAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );
    _controller.onAnimarCamera = _animarCameraPara;
    _controller.onRotaCalculada = () {
      if (mounted) {
        _rotaAnimController.forward(from: 0.0);
      }
    };
    _controller.addListener(_aoMudarController);
    MapaEspelhamentoService.instancia.addListener(_aoMudarEspelhamento);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _pdvProviderRef = context.read<PdvProvider>();
      _pdvProviderRef?.addListener(_aoMudarRede);
      final auth = context.read<AuthProvider>();
      final cpfUsuario = auth.cpf;
      final nomeUsuario = auth.contaAtual?.nome ?? '';
      await _controller.inicializar(
        _pdvProviderRef!,
        lojaDestinoInicial: widget.lojaDestinoInicial,
        cpfUsuario: cpfUsuario,
        nomeUsuario: nomeUsuario,
      );
      if (!mounted) return;
      if (cpfUsuario.isNotEmpty) {
        DeliveryService.solicitarSincronizacaoCorridasRede();
        if (_controller.compartilharLocalizacaoTempoReal) {
          unawaited(
            MapaPresencaAoVivoService.instancia.publicarLocalizacaoAoVivo(
              cpf: cpfUsuario,
              nome: nomeUsuario,
              ativo: true,
              coord: _controller.posicaoUsuario ?? _controller.centroReferencia,
            ),
          );
        }
        final lojaOnline = _pdvProviderRef?.lojaFretesOnlineAtiva;
        if (lojaOnline != null) {
          DeliveryService.transmitirStatusMotorista(
            cpf: cpfUsuario,
            nome: nomeUsuario.isNotEmpty ? nomeUsuario : lojaOnline.nome,
            loja: lojaOnline,
            coord: _controller.posicaoUsuario,
          );
        }
        await DeliveryService.carregarCorridaAtivaDoMotorista(cpfUsuario);
        await DeliveryService.carregarCorridaSolicitadaDoUsuario(cpfUsuario);
        final corridaAtiva = DeliveryService.corridaAtivaNotifier.value;
        if (corridaAtiva != null && mounted) {
          _tracarRotaCorridaAtiva(corridaAtiva);
        }
      }
    });
    ClienteRedeLocal().presencasAtivas.addListener(_aoMudarRede);
    ClienteRedeLocal().estaConectado.addListener(_aoMudarRede);
    TimelineService.alteracoesTimelineNotifier.addListener(_aoMudarRede);
    DeliveryService.motoristasOnlineGpsNotifier.addListener(_aoMudarRede);
    DeliveryService.novaOfertaNotifier.addListener(_aoChegarNovaOfertaNoMapa);
  }

  void _transmitirGpsSeMotoristaOnline() {
    if (!mounted) return;
    final anterior = _ultimoBroadcastGpsMotorista;
    _ultimoBroadcastGpsMotorista =
        BuscaMapaCameraEEspelhamentoHelper.transmitirGpsSeMotoristaOnline(
      context: context,
      controller: _controller,
      pdvProvider: _pdvProviderRef,
      ultimoBroadcast: _ultimoBroadcastGpsMotorista,
    );
    if (_controller.compartilharLocalizacaoTempoReal &&
        _controller.posicaoUsuario != null &&
        _controller.cpfAtivo.isNotEmpty) {
      final agora = DateTime.now();
      if (anterior == null || agora.difference(anterior).inSeconds >= 4) {
        _ultimoBroadcastGpsMotorista = agora;
        unawaited(
          MapaPresencaAoVivoService.instancia.publicarLocalizacaoAoVivo(
            cpf: _controller.cpfAtivo,
            nome: _controller.nomeUsuarioAtivo,
            ativo: true,
            coord: _controller.posicaoUsuario,
          ),
        );
      }
    }
  }

  Future<void> _aoChegarNovaOfertaNoMapa() =>
      BuscaMapaCameraEEspelhamentoHelper.tratarNovaOfertaNoMapa(
        context: context,
        pdvProvider: _pdvProviderRef,
        estaMontado: () => mounted,
        onTracarRotaCorridaAtiva: _tracarRotaCorridaAtiva,
      );

  void _aoMudarEspelhamento() {
    if (!mounted) return;
    BuscaMapaCameraEEspelhamentoHelper.aplicarEspelhamento(_controller);
  }

  void _aoMudarController() {
    if (!mounted) return;
    _transmitirGpsSeMotoristaOnline();
    if (_navegandoAoVivoNotifier.value != _controller.navegandoAoVivo) {
      _navegandoAoVivoNotifier.value = _controller.navegandoAoVivo;
      if (DentroDaCascaUniversalScope.de(context)) {
        NavegacaoUniversalController.instancia.definirOcultoPorMotivo(
          'navegacao_ao_vivo',
          _controller.navegandoAoVivo,
        );
      }
    }
    if (_controller.navegandoAoVivo && _subGps == null) {
      try {
        _subGps = Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 8,
          ),
        ).listen(
          (pos) {
            if (mounted) {
              _controller.atualizarPosicaoTempoReal(
                LatLng(pos.latitude, pos.longitude),
                headingGraus: pos.heading >= 0 ? pos.heading : null,
              );
            }
          },
          onError: (_) {
            _subGps?.cancel();
            _subGps = null;
          },
          cancelOnError: false,
        );
      } catch (_) {}
    } else if (!_controller.navegandoAoVivo && _subGps != null) {
      _subGps?.cancel();
      _subGps = null;
    }
  }

  void _animarCameraPara(
    LatLng destino,
    double zoomAlvo, {
    double? rotacaoGraus,
  }) {
    _cameraAnimController =
        BuscaMapaCameraEEspelhamentoHelper.animarCameraPara(
      vsync: this,
      controller: _controller,
      anterior: _cameraAnimController,
      destino: destino,
      zoomAlvo: zoomAlvo,
      estaMontado: () => mounted,
      onControllerAtualizado: (ctrl) => _cameraAnimController = ctrl,
      rotacaoGraus: rotacaoGraus,
    );
  }

  void _aoMudarRede() {
    if (!mounted) return;
    _debounceRede?.cancel();
    _debounceRede = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        _controller.recarregarDados(context.read<PdvProvider>());
      }
    });
  }

  @override
  void dispose() {
    BuscaMapaView.telaAberta = false;
    NavegacaoUniversalController.instancia.definirOcultoPorMotivo(
      'navegacao_ao_vivo',
      false,
    );
    _debounceRede?.cancel();
    _subGps?.cancel();
    _cameraAnimController?.dispose();
    _rotaAnimController.dispose();
    _navegandoAoVivoNotifier.dispose();
    _controller.removeListener(_aoMudarController);
    MapaEspelhamentoService.instancia.removeListener(_aoMudarEspelhamento);
    _pdvProviderRef?.removeListener(_aoMudarRede);
    ClienteRedeLocal().presencasAtivas.removeListener(_aoMudarRede);
    ClienteRedeLocal().estaConectado.removeListener(_aoMudarRede);
    TimelineService.alteracoesTimelineNotifier.removeListener(_aoMudarRede);
    DeliveryService.motoristasOnlineGpsNotifier.removeListener(_aoMudarRede);
    DeliveryService.novaOfertaNotifier.removeListener(_aoChegarNovaOfertaNoMapa);
    _buscaTextController.dispose();
    _buscaFocusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _abrirCriarProjetoNoPonto(
    LatLng ponto,
    AppTheme theme,
  ) async {
    final auth = context.read<AuthProvider>();
    final cpf = auth.cpf;
    final nome = auth.contaAtual?.nomeExibicao.isNotEmpty == true
        ? auth.contaAtual!.nomeExibicao
        : (auth.contaAtual?.nome ?? 'Cidadão Nous');
    final resumo = await MapaGeoService.obterEnderecoResumo(ponto);
    if (!mounted) return;
    final criado = await DialogCriarProjetoMapa.mostrar(
      context,
      theme: theme,
      coordenada: ponto,
      enderecoResumo: resumo,
      criadorCpf: cpf,
      criadorNome: nome,
    );
    if (criado != null && mounted) {
      await _controller.criarProjeto(criado);
    }
  }

  void _tracarRotaCorridaAtiva(CorridaFrete corrida) =>
      BuscaMapaCorridasHelper.tracarRotaCorridaAtiva(_controller, corrida);

  Future<void> _avancarEtapaCorrida(
    CorridaFrete corrida,
    AppTheme theme,
  ) =>
      BuscaMapaCorridasHelper.avancarEtapaCorrida(
        context,
        controller: _controller,
        corrida: corrida,
        theme: theme,
        estaMontado: () => mounted,
      );

  void _aoVoltarSistema() {
    if (_controller.painelBuscaExpandido) {
      _controller.definirPainelBusca(false);
      FocusManager.instance.primaryFocus?.unfocus();
      return;
    }
    if (_controller.navegandoAoVivo) {
      _controller.alternarNavegacaoAoVivo();
      return;
    }
    if (_controller.modoRota || _controller.rotaAtual != null) {
      _controller.fecharModoRota();
      return;
    }
    if (_controller.lojaSelecionada != null ||
        _controller.perfilSelecionado != null ||
        _controller.projetoSelecionado != null ||
        _controller.pontoMapaSelecionado != null ||
        _controller.enderecoPontoSelecionado.isNotEmpty) {
      _controller.limparSelecaoEntidade();
      return;
    }
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
    } else {
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final lojaFretesOnline = context.watch<PdvProvider>().lojaFretesOnlineAtiva;
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final modoEscuro = theme.backgroundColor.computeLuminance() < 0.35;

        final mapaWidget = RepaintBoundary(
          child: FlutterMap(
            mapController: _controller.mapController,
            options: MapOptions(
              backgroundColor: modoEscuro
                  ? const Color(0xFF1F1F1F)
                  : const Color(0xFFEAE6DF),
              initialCenter: _controller.centroReferencia,
              initialZoom: 15.0,
              minZoom: 3.0,
              maxZoom: 20.0,
              onPositionChanged: (camera, hasGesture) {
                if (hasGesture && _controller.navegandoAoVivo) {
                  _controller.pausarSeguirCamera();
                }
              },
              onTap: (_, ponto) async {
                if (_controller.painelBuscaExpandido) {
                  _controller.definirPainelBusca(false);
                  FocusManager.instance.primaryFocus?.unfocus();
                  return;
                }
                if (_controller.modoRota) {
                  final nomePonto =
                      await MapaGeoService.obterEnderecoResumo(ponto);
                  if (mounted) {
                    await _controller.tracarRotaPara(
                      destino: ponto,
                      destinoLabel: nomePonto,
                    );
                  }
                  return;
                }
                await _controller.selecionarPontoMapa(ponto);
                FocusManager.instance.primaryFocus?.unfocus();
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'br.com.nous.app',
                tileProvider: _tileProvider,
                maxZoom: 20,
                maxNativeZoom: 18,
                keepBuffer: 2,
                panBuffer: 1,
                tileDisplay: const TileDisplay.instantaneous(),
                evictErrorTileStrategy:
                    EvictErrorTileStrategy.notVisibleRespectMargin,
                tileBuilder: modoEscuro
                    ? (context, tileWidget, tile) => RepaintBoundary(
                          child: ColorFiltered(
                            colorFilter: const ColorFilter.matrix(<double>[
                              -0.25, -0.55, -0.10, 0, 245,
                              -0.25, -0.55, -0.10, 0, 245,
                              -0.25, -0.55, -0.10, 0, 245,
                              0, 0, 0, 1, 0,
                            ]),
                            child: tileWidget,
                          ),
                        )
                    : null,
              ),
              AnimatedBuilder(
                animation: Listenable.merge([
                  _controller,
                  DeliveryService.motoristasOnlineGpsNotifier,
                  MapaPresencaAoVivoService.instancia,
                  ClienteRedeLocal().presencasAtivas,
                ]),
                builder: (context, _) {
                  return Stack(
                    children: [
                      if (_controller.rotaAtual != null)
                        AnimatedBuilder(
                          animation: _rotaAnimController,
                          builder: (context, _) {
                            final pontos = _controller.rotaAtual!.pontos;
                            final t = Curves.easeOutCubic
                                .transform(_rotaAnimController.value);
                            final qtd =
                                (pontos.length * t).ceil().clamp(2, pontos.length);
                            final subPontos = pontos.take(qtd).toList();
                            return PolylineLayer(
                              polylines: [
                                Polyline(
                                  points: subPontos,
                                  color: const Color(0xFF1A56DB),
                                  strokeWidth: 8.0,
                                ),
                                Polyline(
                                  points: subPontos,
                                  color: const Color(0xFF4285F4),
                                  strokeWidth: 5.0,
                                ),
                              ],
                            );
                          },
                        ),
                      MarkerLayer(
                        markers: MarcadoresMapaWidget.construir(
                          controller: _controller,
                          theme: theme,
                          usuarioLogado:
                              context.read<AuthProvider>().contaAtual,
                          veiculoOnlineUsuario: lojaFretesOnline
                              ?.configuracaoMotorista
                              ?.veiculoAtivo
                              ?.tipo,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        );

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _aoVoltarSistema();
          },
          child: Scaffold(
            backgroundColor: theme.backgroundColor,
            resizeToAvoidBottomInset: false,
            appBar: const CustomAppBar(
              title: 'Busca e Mapa',
              showBackButton: false,
            ),
          body: Stack(
            children: [
              Positioned.fill(
                child: ClipRect(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return ValueListenableBuilder<bool>(
                        valueListenable: _navegandoAoVivoNotifier,
                        builder: (context, aoVivo, child) {
                          return TweenAnimationBuilder<double>(
                            tween: Tween<double>(
                              begin: 0.0,
                              end: aoVivo ? 1.0 : 0.0,
                            ),
                            duration: const Duration(milliseconds: 420),
                            curve: Curves.easeOutCubic,
                            builder: (context, t, innerChild) {
                              if (t <= 0.001) return innerChild!;
                              final largura =
                                  constraints.maxWidth * (1.0 + 0.35 * t);
                              final altura =
                                  constraints.maxHeight * (1.0 + 0.48 * t);
                              final matriz = Matrix4.identity()
                                ..setEntry(3, 2, 0.0018)
                                ..rotateX(-0.52 * t);
                              return OverflowBox(
                                minWidth: largura,
                                maxWidth: largura,
                                minHeight: altura,
                                maxHeight: altura,
                                alignment: Alignment.center,
                                child: Transform(
                                  alignment: Alignment.center,
                                  transform: matriz,
                                  child: SizedBox(
                                    width: largura,
                                    height: altura,
                                    child: innerChild,
                                  ),
                                ),
                              );
                            },
                            child: child,
                          );
                        },
                        child: mapaWidget,
                      );
                    },
                  ),
                ),
              ),
              Positioned.fill(
                child: BuscaMapaOverlaysWidget(
                  controller: _controller,
                  theme: theme,
                  lojaFretesOnline: lojaFretesOnline,
                  barraBuscaKey: _barraBuscaKey,
                  buscaTextController: _buscaTextController,
                  buscaFocusNode: _buscaFocusNode,
                  onTracarRotaCorridaAtiva: _tracarRotaCorridaAtiva,
                  onAvancarEtapaCorrida: _avancarEtapaCorrida,
                  onAbrirCriarProjetoNoPonto: _abrirCriarProjetoNoPonto,
                ),
              ),
            ],
          ),
          ),
        );
      },
    );
  }
}
