import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/floating_bottom_nav_bar.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/busca/controllers/busca_mapa_controller.dart';
import 'package:nous/src/features/busca/services/mapa_espelhamento_service.dart';
import 'package:nous/src/features/busca/services/mapa_geo_service.dart';
import 'package:nous/src/features/busca/services/mapa_tile_cache_service.dart';
import 'package:nous/src/features/busca/views/detalhes_produto_mercado_view.dart';
import 'package:nous/src/features/busca/views/dialogs/dialog_adicionar_carrinho_variantes.dart';
import 'package:nous/src/features/busca/views/dialogs/dialog_criar_projeto_mapa.dart';
import 'package:nous/src/features/busca/views/widgets/barra_busca_universal_mapa.dart';
import 'package:nous/src/features/busca/views/widgets/catalogo_produtos/grade_produtos_mercado_widget.dart';
import 'package:nous/src/features/busca/views/widgets/card_resumo_entidade_mapa.dart';
import 'package:nous/src/features/busca/views/widgets/card_resumo_rota_mapa.dart';
import 'package:nous/src/features/busca/views/widgets/hud_navegacao_ativa.dart';
import 'package:nous/src/features/busca/views/widgets/lista_resultados_busca_mapa.dart';
import 'package:nous/src/features/busca/views/widgets/marcadores_mapa_widget.dart';
import 'package:nous/src/features/busca/views/widgets/painel_rotas_mapa.dart';
import 'package:nous/src/features/delivery/models/corrida_frete.dart';
import 'package:nous/src/features/delivery/models/veiculo_motorista.dart';
import 'package:nous/src/features/delivery/services/delivery_service.dart';
import 'package:nous/src/features/delivery/views/dialogs/dialog_nova_rota_motorista.dart';
import 'package:nous/src/features/delivery/views/widgets/card_acompanhamento_solicitante_mapa.dart';
import 'package:nous/src/features/delivery/views/widgets/card_corrida_ativa_mapa.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/views/dados_perfil_view.dart';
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
      );
      if (!mounted) return;
      if (cpfUsuario.isNotEmpty) {
        DeliveryService.solicitarSincronizacaoCorridasRede();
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

  DateTime? _ultimoBroadcastGpsMotorista;

  void _transmitirGpsSeMotoristaOnline() {
    final pos = _controller.posicaoUsuario;
    if (pos == null || !mounted) return;
    final lojaOnline = _pdvProviderRef?.lojaFretesOnlineAtiva;
    final veiculo = lojaOnline?.configuracaoMotorista?.veiculoAtivo;
    if (lojaOnline == null || veiculo == null) return;

    final agora = DateTime.now();
    if (_ultimoBroadcastGpsMotorista != null &&
        agora.difference(_ultimoBroadcastGpsMotorista!).inSeconds < 5) {
      return;
    }
    _ultimoBroadcastGpsMotorista = agora;
    final auth = context.read<AuthProvider>();
    DeliveryService.transmitirPosicaoMotorista(
      cpf: auth.cpf,
      nome: auth.contaAtual?.nome ?? lojaOnline.nome,
      lojaId: lojaOnline.id,
      tipoVeiculo: veiculo.tipo,
      latitude: pos.latitude,
      longitude: pos.longitude,
    );
  }

  Future<void> _aoChegarNovaOfertaNoMapa() async {
    final oferta = DeliveryService.novaOfertaNotifier.value;
    if (oferta == null || !mounted) return;
    final lojaOnline = _pdvProviderRef?.lojaFretesOnlineAtiva;
    if (lojaOnline == null) return;
    DeliveryService.novaOfertaNotifier.value = null;

    final theme = ThemeController.currentTheme.value;
    final res = await DialogNovaRotaMotorista.mostrar(
      context,
      theme: theme,
      corrida: oferta,
    );
    if (res == null || !mounted) return;
    final auth = context.read<AuthProvider>();
    if (res.acao == AcaoOfertaRota.aceitar) {
      final aceita = await DeliveryService.aceitarCorrida(
        corrida: oferta,
        lojaMotorista: lojaOnline,
        motoristaCpf: auth.cpf,
        motoristaNome: auth.contaAtual?.nome ?? lojaOnline.nome,
      );
      if (mounted) _tracarRotaCorridaAtiva(aceita);
    } else if (res.acao == AcaoOfertaRota.negociar &&
        res.valorNegociado != null) {
      await DeliveryService.proporNovoValor(
        corrida: oferta,
        novoValor: res.valorNegociado!,
        lojaMotorista: lojaOnline,
        motoristaCpf: auth.cpf,
        motoristaNome: auth.contaAtual?.nome ?? lojaOnline.nome,
      );
    }
  }

  void _aoMudarEspelhamento() {
    if (!mounted) return;
    final esp = MapaEspelhamentoService.instancia;
    final estado = esp.estadoRemoto;
    if (estado != null) {
      _controller.aplicarEstadoEspelhado(estado);
      if (estado.ativo) return;
      esp.limparEstadoRemoto();
    }
    final posGpsRede = esp.ultimaPosicaoGpsRede;
    if (posGpsRede != null) {
      final mudou = _controller.posicaoUsuario == null ||
          MapaGeoService.distanciaMetros(_controller.posicaoUsuario!, posGpsRede) > 20;
      if (mudou) {
        _controller.posicaoUsuario = posGpsRede;
        _controller.origemRota = posGpsRede;
        _controller.origemRotaLabel = 'Seu local';
        if (esp.resumoGpsRede.isNotEmpty) {
          _controller.enderecoUsuarioResumo = esp.resumoGpsRede;
        }
        if (_controller.modoRota &&
            _controller.destinoRota != null &&
            _controller.rotaAtual == null) {
          _controller.tracarRotaPara(
            destino: _controller.destinoRota!,
            destinoLabel: _controller.destinoRotaLabel,
          );
        } else {
          _controller.atualizarPosicaoTempoReal(posGpsRede);
        }
      }
    }
  }

  void _aoMudarController() {
    if (!mounted) return;
    _transmitirGpsSeMotoristaOnline();
    if (_navegandoAoVivoNotifier.value != _controller.navegandoAoVivo) {
      _navegandoAoVivoNotifier.value = _controller.navegandoAoVivo;
    }
    if (_controller.navegandoAoVivo && _subGps == null) {
      try {
        _subGps = Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 8,
          ),
        ).listen((pos) {
          if (mounted) {
            _controller.atualizarPosicaoTempoReal(
              LatLng(pos.latitude, pos.longitude),
              headingGraus: pos.heading >= 0 ? pos.heading : null,
            );
          }
        });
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
    if (!mounted) return;
    _cameraAnimController?.dispose();
    final ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _cameraAnimController = ctrl;

    late final LatLng inicio;
    late final double zoomInicio;
    late final double rotInicio;
    try {
      inicio = _controller.mapController.camera.center;
      zoomInicio = _controller.mapController.camera.zoom;
      rotInicio = _controller.mapController.camera.rotation;
    } catch (_) {
      return;
    }

    final rotAlvo = rotacaoGraus ?? rotInicio;
    final diffRot = ((rotAlvo - rotInicio + 540) % 360) - 180;

    final latTween = Tween<double>(
      begin: inicio.latitude,
      end: destino.latitude,
    );
    final lngTween = Tween<double>(
      begin: inicio.longitude,
      end: destino.longitude,
    );
    final zoomTween = Tween<double>(begin: zoomInicio, end: zoomAlvo);
    final rotTween = Tween<double>(begin: rotInicio, end: rotInicio + diffRot);
    final curva = CurvedAnimation(parent: ctrl, curve: Curves.easeInOutCubic);

    ctrl.addListener(() {
      if (!mounted) return;
      try {
        _controller.mapController.moveAndRotate(
          LatLng(latTween.evaluate(curva), lngTween.evaluate(curva)),
          zoomTween.evaluate(curva),
          rotTween.evaluate(curva),
        );
      } catch (_) {}
    });
    ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        if (_cameraAnimController == ctrl) {
          _cameraAnimController = null;
        }
        ctrl.dispose();
      }
    });
    ctrl.forward();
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

  void _tracarRotaCorridaAtiva(CorridaFrete corrida) {
    final indoRetirar = corrida.status == StatusCorridaFrete.coletando ||
        corrida.status == StatusCorridaFrete.aceita;
    final lat = indoRetirar ? corrida.origemLat : corrida.destinoLat;
    final lng = indoRetirar ? corrida.origemLng : corrida.destinoLng;
    final endereco = indoRetirar
        ? '${corrida.origemEndereco}${corrida.origemNumero.isNotEmpty ? ', ${corrida.origemNumero}' : ''}'
        : '${corrida.destinoEndereco}${corrida.destinoNumero.isNotEmpty ? ', ${corrida.destinoNumero}' : ''}';
    if (lat != null && lng != null) {
      _controller.tracarRotaPara(
        destino: LatLng(lat, lng),
        destinoLabel: endereco.isNotEmpty ? endereco : 'Destino da Rota',
      );
    }
  }

  Future<void> _avancarEtapaCorrida(
    CorridaFrete corrida,
    AppTheme theme,
  ) async {
    final indoRetirar = corrida.status == StatusCorridaFrete.coletando ||
        corrida.status == StatusCorridaFrete.aceita;
    if (indoRetirar) {
      final atualizada = await DeliveryService.marcarRetirada(corrida);
      if (!mounted) return;
      _tracarRotaCorridaAtiva(atualizada);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: theme.cardBackgroundColor,
          content: Text(
            'Retirada confirmada! Rota para entrega traçada.',
            style: theme.getTextStyle(color: theme.textColor),
          ),
        ),
      );
    } else {
      if (corrida.codigoConfirmacaoEntrega.isNotEmpty) {
        final confirmado = await _confirmarCodigoEntrega(corrida, theme);
        if (!confirmado || !mounted) return;
      }
      await DeliveryService.concluirEntrega(corrida);
      if (!mounted) return;
      _controller.fecharModoRota();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: theme.cardBackgroundColor,
          content: Text(
            'Entrega concluída com sucesso!',
            style: theme.getTextStyle(color: theme.textColor),
          ),
        ),
      );
    }
  }

  Future<bool> _confirmarCodigoEntrega(
    CorridaFrete corrida,
    AppTheme theme,
  ) async {
    final codigoCtrl = TextEditingController();
    String? erro;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Dialog(
          backgroundColor: theme.cardBackgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: theme.borderColor),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Código de Entrega',
                    textAlign: TextAlign.center,
                    style: theme.getTextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Peça ao recebedor o código de 4 dígitos para confirmar a entrega.',
                    textAlign: TextAlign.center,
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: codigoCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    textAlign: TextAlign.center,
                    style: theme.getTextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: '0000',
                      errorText: erro,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: theme.borderColor),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: theme.borderColor),
                          ),
                          child: Text(
                            'Cancelar',
                            style: theme.getTextStyle(
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            if (codigoCtrl.text.trim() !=
                                corrida.codigoConfirmacaoEntrega) {
                              setModalState(
                                () => erro = 'Código incorreto. Tente novamente.',
                              );
                              return;
                            }
                            Navigator.of(ctx).pop(true);
                          },
                          style: OutlinedButton.styleFrom(
                            backgroundColor: theme.buttonColor,
                            foregroundColor: theme.buttonTextColor,
                            side: BorderSide(color: theme.borderColor),
                          ),
                          child: Text(
                            'Confirmar',
                            style: theme.getTextStyle(
                              fontWeight: FontWeight.bold,
                              color: theme.buttonTextColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    codigoCtrl.dispose();
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final lojaFretesOnline = context.watch<PdvProvider>().lojaFretesOnlineAtiva;
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final modoEscuro =
            theme.backgroundColor.computeLuminance() < 0.35;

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
                urlTemplate:
                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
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
                animation: _controller,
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
                            final qtd = (pontos.length * t)
                                .ceil()
                                .clamp(2, pontos.length);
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

        return Scaffold(
          backgroundColor: theme.backgroundColor,
          resizeToAvoidBottomInset: false,
          appBar: const CustomAppBar(
            title: 'Busca e Mapa',
            showBackButton: false,
          ),
          body: Stack(
            children: [
              // 1. Mapa Interativo isolado de rebuilds de texto/cards (fluidez)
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
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final temCardEntidade = _controller.lojaSelecionada != null ||
                        _controller.perfilSelecionado != null ||
                        _controller.projetoSelecionado != null ||
                        _controller.pontoMapaSelecionado != null;
                    final temCardRotaInferior = _controller.modoRota &&
                        _controller.rotaAtual != null &&
                        !_controller.navegandoAoVivo;

                    return Stack(
                      children: [

                  // 2. Topo: HUD de Navegação Ativa OU Catálogo Comercial (Produtos/Serviços) OU Painel de Rotas / Barra Universal
                  if (_controller.navegandoAoVivo)
                    Positioned.fill(
                      child: HudNavegacaoAtiva(
                        controller: _controller,
                        theme: theme,
                      ),
                    )
                  else if (_controller.exibirCatalogoComercial)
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
                                    key: _barraBuscaKey,
                                    controller: _controller,
                                    textController: _buscaTextController,
                                    focusNode: _buscaFocusNode,
                                    theme: theme,
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: GradeProdutosMercadoWidget(
                                controller: _controller,
                                theme: theme,
                                onAbrirDetalhes: (produto) {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => DetalhesProdutoMercadoView(
                                        produto: produto,
                                      ),
                                    ),
                                  );
                                },
                                onAdicionarAoCarrinho: (produto, _) {
                                  final pdv = context.read<PdvProvider>();
                                  showDialog<void>(
                                    context: context,
                                    builder: (ctx) =>
                                        DialogAdicionarCarrinhoVariantes(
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
                              if (_controller.modoRota)
                                PainelRotasMapa(
                                  controller: _controller,
                                  theme: theme,
                                )
                              else
                                BarraBuscaUniversalMapa(
                                  key: _barraBuscaKey,
                                  controller: _controller,
                                  textController: _buscaTextController,
                                  focusNode: _buscaFocusNode,
                                  theme: theme,
                                ),
                              if (_controller.painelBuscaExpandido &&
                                  !_controller.modoRota) ...[
                                const SizedBox(height: 8),
                                ListaResultadosBuscaMapa(
                                  controller: _controller,
                                  theme: theme,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),

                  // 3. Botões de Zoom Horizontais à Esquerda
                  if (!_controller.painelBuscaExpandido &&
                      !_controller.exibirCatalogoComercial &&
                      !_controller.navegandoAoVivo)
                    Positioned(
                      left: 14,
                      bottom: temCardRotaInferior
                          ? 186
                          : (temCardEntidade ? 190 : 94),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _botaoFlutuanteMapa(
                            theme: theme,
                            icone: Icons.remove_rounded,
                            tooltip: 'Afastar zoom',
                            tamanho: 36,
                            tamanhoIcone: 18,
                            onTap: () => _controller.alterarZoom(-1.2),
                          ),
                          const SizedBox(width: 8),
                          _botaoFlutuanteMapa(
                            theme: theme,
                            icone: Icons.add_rounded,
                            tooltip: 'Aproximar zoom',
                            tamanho: 36,
                            tamanhoIcone: 18,
                            onTap: () => _controller.alterarZoom(1.2),
                          ),
                        ],
                      ),
                    ),

                  // 4. Botões Flutuantes Direitos: Rota (cima) e Centralizar (baixo)
                  if (!_controller.painelBuscaExpandido &&
                      !_controller.exibirCatalogoComercial &&
                      !_controller.navegandoAoVivo)
                    Positioned(
                      right: 14,
                      bottom: temCardRotaInferior
                          ? 186
                          : (temCardEntidade ? 190 : 94),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (lojaFretesOnline != null) ...[
                            _botaoFlutuanteMapa(
                              theme: theme,
                              icone: lojaFretesOnline
                                      .configuracaoMotorista
                                      ?.veiculoAtivo
                                      ?.tipo
                                      .icone ??
                                  Icons.two_wheeler_rounded,
                              tooltip:
                                  'Gestão Fretes (${lojaFretesOnline.nome})',
                              ativo: true,
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => DadosPerfilView(
                                      lojaId: lojaFretesOnline.id,
                                      abaInicial: AbaLoja.gestao,
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 10),
                          ],
                          _botaoFlutuanteMapa(
                            theme: theme,
                            icone: Icons.alt_route_rounded,
                            tooltip: 'Rotas e Motoristas',
                            ativo: _controller.modoRota,
                            onTap: () {
                              if (_controller.modoRota) {
                                _controller.fecharModoRota();
                              } else {
                                _controller.abrirModoRota();
                              }
                            },
                          ),
                          const SizedBox(height: 10),
                          _botaoFlutuanteMapa(
                            theme: theme,
                            icone: Icons.my_location_rounded,
                            tooltip: 'Centralizar na minha localização',
                            onTap: _controller.centralizarNoUsuario,
                          ),
                        ],
                      ),
                    ),

                  // Card de corrida ativa do motorista (etapa 1: retirada -> etapa 2: entrega)
                  ValueListenableBuilder<CorridaFrete?>(
                    valueListenable: DeliveryService.corridaAtivaNotifier,
                    builder: (context, corridaAtiva, _) {
                      if (corridaAtiva == null ||
                          _controller.painelBuscaExpandido ||
                          _controller.exibirCatalogoComercial) {
                        return const SizedBox.shrink();
                      }
                      return Positioned(
                        left: 14,
                        right: 14,
                        bottom: temCardRotaInferior || temCardEntidade
                            ? 200
                            : 84,
                        child: CardCorridaAtivaMapa(
                          theme: theme,
                          corrida: corridaAtiva,
                          onAbrirRotaNoMapa: () =>
                              _tracarRotaCorridaAtiva(corridaAtiva),
                          onAvancarEtapa: () =>
                              _avancarEtapaCorrida(corridaAtiva, theme),
                        ),
                      );
                    },
                  ),

                  // Card de acompanhamento do solicitante (quando chamou motorista/frete)
                  ValueListenableBuilder<CorridaFrete?>(
                    valueListenable:
                        DeliveryService.corridaSolicitadaAtivaNotifier,
                    builder: (context, corridaSolicitada, _) {
                      if (corridaSolicitada == null ||
                          _controller.painelBuscaExpandido ||
                          _controller.exibirCatalogoComercial) {
                        return const SizedBox.shrink();
                      }
                      return Positioned(
                        left: 14,
                        right: 14,
                        bottom: temCardRotaInferior || temCardEntidade
                            ? 200
                            : 84,
                        child: CardAcompanhamentoSolicitanteMapa(
                          theme: theme,
                          corrida: corridaSolicitada,
                          onResponderNegociacao: (aceitar) async {
                            final atualizada =
                                await DeliveryService.responderNegociacao(
                              corrida: corridaSolicitada,
                              aceitar: aceitar,
                            );
                            DeliveryService
                                .corridaSolicitadaAtivaNotifier.value = atualizada;
                          },
                          onCancelarSolicitacao: () =>
                              DeliveryService.cancelarSolicitacao(
                            corridaSolicitada,
                          ),
                        ),
                      );
                    },
                  ),

                  // 4. Card Flutuante Inferior: Resumo da Rota (Iniciar) OU Entidade Selecionada
                  if (temCardRotaInferior && !_controller.painelBuscaExpandido)
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 84,
                      child: CardResumoRotaMapa(
                        controller: _controller,
                        theme: theme,
                      ),
                    )
                  else if (temCardEntidade &&
                      !_controller.painelBuscaExpandido &&
                      !_controller.navegandoAoVivo)
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 84,
                      child: CardResumoEntidadeMapa(
                        controller: _controller,
                        theme: theme,
                        onCriarProjetoNoPonto: () {
                          final ponto = _controller.pontoMapaSelecionado;
                          if (ponto != null) {
                            _abrirCriarProjetoNoPonto(ponto, theme);
                          }
                        },
                      ),
                    ),

                  // 5. Barra de Navegação Inferior Flutuante (oculta durante navegação ativa)
                  if (!_controller.navegandoAoVivo)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Center(
                        child: FloatingBottomNavBar(
                          maxWidth: 600,
                          slotSelecionado: 2,
                          subIndiceSelecionado: 0,
                        ),
                      ),
                    ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _botaoFlutuanteMapa({
    required AppTheme theme,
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
