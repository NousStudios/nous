import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/models/mapa_arquitetural.dart';

/// Esquema visual interativo nativo, fiel à versão web (`mapa.js`):
/// - Nível 1 (Ecossistema): `features/pdv` no centro (0, 0), demais `features`
///   na elipse interna (185x165) e `core/*` na elipse externa (315x245), com
///   anéis orbitais tracejados, anel interno em features e borda tracejada em core.
/// - Nível 2 (Módulo): constelação de clusters por camada em espiral áurea
///   (Phyllotaxis), destacando conexões de saída (sólidas) e entrada (tracejadas).
part 'mapa_grafo_visual_painter.dart';

class MapaGrafoVisualWidget extends StatefulWidget {
  final AppTheme theme;
  final MapaArquiteturalDados dados;
  final MapaArquiteturalModulo? moduloSelecionado;
  final MapaArquiteturalArquivo? arquivoSelecionado;
  final String? camadaSelecionada;
  final ValueChanged<MapaArquiteturalModulo> onSelecionarModulo;
  final ValueChanged<MapaArquiteturalArquivo> onSelecionarArquivo;
  final VoidCallback? onVoltarEcossistema;
  final double? altura;

  const MapaGrafoVisualWidget({
    super.key,
    required this.theme,
    required this.dados,
    this.moduloSelecionado,
    this.arquivoSelecionado,
    this.camadaSelecionada,
    required this.onSelecionarModulo,
    required this.onSelecionarArquivo,
    this.onVoltarEcossistema,
    this.altura,
  });

  @override
  State<MapaGrafoVisualWidget> createState() => _MapaGrafoVisualWidgetState();
}

class _MapaGrafoVisualWidgetState extends State<MapaGrafoVisualWidget> {
  final TransformationController _transform = TransformationController();
  String? _hoverModId;
  String? _hoverArqId;
  double _escalaAtual = 1.0;
  bool _emTelaCheiaInterna = false;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_aoMudarTransformacao);
  }

  void _aoMudarTransformacao() {
    final novaEscala = _transform.value.getMaxScaleOnAxis();
    if ((novaEscala - _escalaAtual).abs() >= 0.08) {
      setState(() => _escalaAtual = novaEscala);
    }
  }

  static const List<String> _ordemCamadas = [
    'views',
    'widgets',
    'dialogs',
    'state',
    'services',
    'models',
    'outros',
  ];

  static String _rotuloCurtoCluster(String key) {
    switch (key) {
      case 'views':
        return 'VIEWS';
      case 'widgets':
        return 'WIDGETS';
      case 'dialogs':
        return 'DIALOGS';
      case 'state':
        return 'ESTADO';
      case 'services':
        return 'SERVICES';
      case 'models':
        return 'MODELS';
      default:
        return 'OUTROS';
    }
  }

  @override
  void didUpdateWidget(covariant MapaGrafoVisualWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.moduloSelecionado?.id != widget.moduloSelecionado?.id) {
      _enquadrar();
    }
  }

  @override
  void dispose() {
    _transform.removeListener(_aoMudarTransformacao);
    _transform.dispose();
    super.dispose();
  }

  void _enquadrar() {
    _transform.value = Matrix4.identity();
    if (_escalaAtual != 1.0 && mounted) {
      setState(() => _escalaAtual = 1.0);
    }
  }

  void _alternarDuploToque(Offset localPos, Size viewport) {
    final escala = _transform.value.getMaxScaleOnAxis();
    if (escala > 1.35) {
      _enquadrar();
      return;
    }
    const fator = 2.2;
    final tx = viewport.width / 2 - localPos.dx * fator;
    final ty = viewport.height / 2 - localPos.dy * fator;
    _transform.value = Matrix4.identity()
      ..translateByDouble(tx, ty, 0, 1)
      ..scaleByDouble(fator, fator, 1, 1);
  }

  void _abrirTelaCheia() {
    if (_emTelaCheiaInterna) return;
    _emTelaCheiaInterna = true;
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (ctx) => Scaffold(
              backgroundColor: widget.theme.backgroundColor,
              appBar: AppBar(
                backgroundColor: widget.theme.backgroundColor,
                surfaceTintColor: Colors.transparent,
                iconTheme: IconThemeData(color: widget.theme.textColor),
                title: Text(
                  widget.moduloSelecionado != null
                      ? (widget.moduloSelecionado!.label.isNotEmpty
                          ? widget.moduloSelecionado!.label
                          : widget.moduloSelecionado!.name)
                      : 'Mapa do Ecossistema',
                  style: widget.theme.getTextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: widget.theme.textColor,
                  ),
                ),
              ),
              body: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: MapaGrafoVisualWidget(
                    theme: widget.theme,
                    dados: widget.dados,
                    moduloSelecionado: widget.moduloSelecionado,
                    arquivoSelecionado: widget.arquivoSelecionado,
                    camadaSelecionada: widget.camadaSelecionada,
                    onSelecionarModulo: (m) {
                      widget.onSelecionarModulo(m);
                      Navigator.of(ctx).pop();
                    },
                    onSelecionarArquivo: (a) {
                      widget.onSelecionarArquivo(a);
                      Navigator.of(ctx).pop();
                    },
                    onVoltarEcossistema: widget.onVoltarEcossistema,
                  ),
                ),
              ),
            ),
          ),
        )
        .whenComplete(() {
      _emTelaCheiaInterna = false;
    });
  }

  void _ajustarZoom(double fator, Size viewport) {
    final atual = _transform.value.clone();
    final center = Offset(viewport.width / 2, viewport.height / 2);
    final novo = Matrix4.identity()
      ..translateByDouble(center.dx, center.dy, 0, 1)
      ..scaleByDouble(fator, fator, 1, 1)
      ..translateByDouble(-center.dx, -center.dy, 0, 1)
      ..multiply(atual);
    final escala = novo.getMaxScaleOnAxis();
    if (escala >= 0.35 && escala <= 4.5) {
      _transform.value = novo;
    }
  }

  // Layout idêntico ao mapa.js: pdv no centro, features na elipse interna, core na externa
  _CenaModulos _calcularCenaModulos() {
    final nos = <_NoModuloPos>[];
    final byId = <String, _NoModuloPos>{};

    final modulos = widget.dados.modulos;
    final pdv = modulos.where((m) => m.id == 'features/pdv').firstOrNull;
    final feats =
        modulos.where((m) => m.ehFeature && m.id != 'features/pdv').toList();
    final cores = modulos.where((m) => !m.ehFeature).toList();

    double calcRaio(int files) =>
        (16 + math.sqrt(files.toDouble()) * 1.55).clamp(22.0, 48.0);

    if (pdv != null) {
      final n = _NoModuloPos(
        modulo: pdv,
        pos: Offset.zero,
        raio: calcRaio(pdv.files),
      );
      nos.add(n);
      byId[pdv.id] = n;
    }

    for (var i = 0; i < feats.length; i++) {
      final a = (i / math.max(1, feats.length)) * math.pi * 2 - math.pi / 2;
      final m = feats[i];
      final n = _NoModuloPos(
        modulo: m,
        pos: Offset(math.cos(a) * 185, math.sin(a) * 165),
        raio: calcRaio(m.files),
      );
      nos.add(n);
      byId[m.id] = n;
    }

    for (var i = 0; i < cores.length; i++) {
      final a = (i / math.max(1, cores.length)) * math.pi * 2 - math.pi / 3.2;
      final m = cores[i];
      final n = _NoModuloPos(
        modulo: m,
        pos: Offset(math.cos(a) * 315, math.sin(a) * 245),
        raio: calcRaio(m.files),
      );
      nos.add(n);
      byId[m.id] = n;
    }

    final bounds = Rect.fromLTRB(-395, -315, 395, 325);
    return _CenaModulos(nos: nos, byId: byId, bounds: bounds);
  }

  // Layout em constelação de clusters (Phyllotaxis) idêntico ao mapa.js
  _CenaArquivos _calcularCenaArquivos(MapaArquiteturalModulo mod) {
    final todos = widget.dados.arquivosPorModulo[mod.id] ??
        const <MapaArquiteturalArquivo>[];
    final porCamada = <String, List<MapaArquiteturalArquivo>>{
      for (final c in _ordemCamadas) c: [],
    };
    for (final a in todos) {
      final key = porCamada.containsKey(a.layer) ? a.layer : 'outros';
      porCamada[key]!.add(a);
    }

    final specs = <_ClusterSpec>[];
    for (final key in _ordemCamadas) {
      final itens = porCamada[key]!;
      if (itens.isEmpty) continue;
      if (widget.camadaSelecionada != null && key != widget.camadaSelecionada) {
        continue;
      }
      final n = itens.length;
      final passo = n > 80 ? 19.0 : (n > 25 ? 23.0 : 29.0);
      final raio = math.max(58.0, math.sqrt(n.toDouble()) * passo + 28.0);
      specs.add(_ClusterSpec(key: key, itens: itens, passo: passo, raio: raio));
    }

    if (specs.isEmpty) {
      return _CenaArquivos(
        clusters: const [],
        nos: const [],
        byId: const {},
        bounds: const Rect.fromLTRB(-220, -180, 220, 180),
      );
    }

    if (specs.length == 1) {
      specs[0].cx = 0;
      specs[0].cy = 0;
    } else {
      const folga = 44.0;
      final perimetro =
          specs.fold<double>(0, (acc, s) => acc + s.raio * 2 + folga);
      final raioOrbita = math.max(150.0, perimetro / (math.pi * 2));
      var angAtual = -math.pi / 2;
      for (final s in specs) {
        final arco = (s.raio * 2 + folga) / raioOrbita;
        final angCentro = angAtual + arco / 2;
        s.cx = math.cos(angCentro) * raioOrbita;
        s.cy = math.sin(angCentro) * raioOrbita;
        angAtual += arco;
      }
    }

    final goldenAngle = math.pi * (3 - math.sqrt(5));
    final clusters = <_ClusterPos>[];
    final nos = <_NoArquivoPos>[];
    final byId = <String, _NoArquivoPos>{};

    for (final s in specs) {
      clusters.add(
        _ClusterPos(
          key: s.key,
          label: _rotuloCurtoCluster(s.key),
          count: s.itens.length,
          centro: Offset(s.cx, s.cy),
          raio: s.raio,
        ),
      );

      final ordenados = [...s.itens]..sort((a, b) {
          final inA = widget.dados.usadoPor[a.id]?.length ?? 0;
          final inB = widget.dados.usadoPor[b.id]?.length ?? 0;
          final scoreA = (inA + a.deps.length) * 40 + a.lines;
          final scoreB = (inB + b.deps.length) * 40 + b.lines;
          return scoreB.compareTo(scoreA);
        });

      for (var idx = 0; idx < ordenados.length; idx++) {
        final a = ordenados[idx];
        final dist = idx == 0 ? 0.0 : math.sqrt(idx.toDouble()) * s.passo * 0.92;
        final ang = idx * goldenAngle;
        final pos = Offset(s.cx + math.cos(ang) * dist, s.cy + math.sin(ang) * dist);
        final r = (4.2 + math.sqrt(a.lines.toDouble()) * 0.31).clamp(4.5, 13.5);
        final node = _NoArquivoPos(arquivo: a, pos: pos, raio: r);
        nos.add(node);
        byId[a.id] = node;
      }
    }

    var minX = double.infinity;
    var maxX = -double.infinity;
    var minY = double.infinity;
    var maxY = -double.infinity;
    for (final c in clusters) {
      minX = math.min(minX, c.centro.dx - c.raio - 36);
      maxX = math.max(maxX, c.centro.dx + c.raio + 36);
      minY = math.min(minY, c.centro.dy - c.raio - 42);
      maxY = math.max(maxY, c.centro.dy + c.raio + 36);
    }

    return _CenaArquivos(
      clusters: clusters,
      nos: nos,
      byId: byId,
      bounds: Rect.fromLTRB(minX, minY, maxX, maxY),
    );
  }

  _ProjeccaoMundo _projecao(Rect bounds, Size viewport) {
    const pad = 20.0;
    final wUtil = math.max(10.0, viewport.width - pad * 2);
    final hUtil = math.max(10.0, viewport.height - pad * 2);
    final scale = math.min(wUtil / bounds.width, hUtil / bounds.height);
    final centerViewport = Offset(viewport.width / 2, viewport.height / 2);
    return _ProjeccaoMundo(
      boundsCenter: bounds.center,
      viewportCenter: centerViewport,
      scale: scale,
    );
  }

  Offset _telaParaMundo(Offset local, _ProjeccaoMundo proj) {
    final inv = Matrix4.inverted(_transform.value);
    final ptSemZoom = MatrixUtils.transformPoint(inv, local);
    return (ptSemZoom - proj.viewportCenter) / proj.scale + proj.boundsCenter;
  }

  void _atualizarHover(
    Offset local,
    _CenaModulos? cenaMod,
    _CenaArquivos? cenaArq,
    _ProjeccaoMundo proj,
  ) {
    final mundo = _telaParaMundo(local, proj);
    if (cenaMod != null) {
      String? achado;
      for (final n in cenaMod.nos.reversed) {
        if ((mundo - n.pos).distance <= n.raio + 10) {
          achado = n.modulo.id;
          break;
        }
      }
      if (achado != _hoverModId) {
        setState(() => _hoverModId = achado);
      }
    } else if (cenaArq != null) {
      String? achado;
      var menor = 20.0;
      for (final n in cenaArq.nos) {
        final d = (mundo - n.pos).distance;
        if (d <= n.raio + 8 && d < menor) {
          menor = d;
          achado = n.arquivo.id;
        }
      }
      if (achado != _hoverArqId) {
        setState(() => _hoverArqId = achado);
      }
    }
  }

  void _aoTocar(
    TapUpDetails details,
    _CenaModulos? cenaMod,
    _CenaArquivos? cenaArq,
    _ProjeccaoMundo proj,
  ) {
    final mundo = _telaParaMundo(details.localPosition, proj);
    if (cenaMod != null) {
      for (final n in cenaMod.nos.reversed) {
        if ((mundo - n.pos).distance <= n.raio + 12) {
          widget.onSelecionarModulo(n.modulo);
          return;
        }
      }
    } else if (cenaArq != null) {
      _NoArquivoPos? maisProximo;
      var menor = 22.0;
      for (final n in cenaArq.nos) {
        final d = (mundo - n.pos).distance;
        if (d <= n.raio + 9 && d < menor) {
          menor = d;
          maisProximo = n;
        }
      }
      if (maisProximo != null) {
        widget.onSelecionarArquivo(maisProximo.arquivo);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final emModulo = widget.moduloSelecionado != null;
    final cenaMod = emModulo ? null : _calcularCenaModulos();
    final cenaArq = emModulo ? _calcularCenaArquivos(widget.moduloSelecionado!) : null;
    final bounds = emModulo ? cenaArq!.bounds : cenaMod!.bounds;

    final container = Container(
      height: widget.altura,
      decoration: BoxDecoration(
        color: theme.backgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.hardEdge,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final viewport = Size(
            constraints.maxWidth.isFinite ? constraints.maxWidth : 800,
            constraints.maxHeight.isFinite ? constraints.maxHeight : 420,
          );
          final compacto = viewport.width < 600;
          final proj = _projecao(bounds, viewport);

          return Stack(
            children: [
              MouseRegion(
                onHover: (e) => _atualizarHover(e.localPosition, cenaMod, cenaArq, proj),
                onExit: (_) {
                  if (_hoverModId != null || _hoverArqId != null) {
                    setState(() {
                      _hoverModId = null;
                      _hoverArqId = null;
                    });
                  }
                },
                child: InteractiveViewer(
                  transformationController: _transform,
                  panAxis: PanAxis.free,
                  trackpadScrollCausesScale: true,
                  minScale: 0.45,
                  maxScale: 5.0,
                  boundaryMargin: const EdgeInsets.all(700),
                  panEnabled: true,
                  scaleEnabled: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) {
                      // Converte do espaço já transformado para o espaço da tela
                      final ptTela = MatrixUtils.transformPoint(
                        _transform.value,
                        d.localPosition,
                      );
                      _aoTocar(
                        TapUpDetails(
                          kind: d.kind,
                          globalPosition: d.globalPosition,
                          localPosition: ptTela,
                        ),
                        cenaMod,
                        cenaArq,
                        proj,
                      );
                    },
                    onDoubleTapDown: (d) => _alternarDuploToque(
                      d.localPosition,
                      viewport,
                    ),
                    child: SizedBox(
                      width: viewport.width,
                      height: viewport.height,
                      child: CustomPaint(
                        painter: _GrafoSitePainter(
                          theme: theme,
                          dados: widget.dados,
                          projecao: proj,
                          cenaModulos: cenaMod,
                          cenaArquivos: cenaArq,
                          compacto: compacto,
                          escalaAtual: _escalaAtual,
                          focoModId: _hoverModId ?? widget.moduloSelecionado?.id ?? 'features/pdv',
                          focoArqId: _hoverArqId ?? widget.arquivoSelecionado?.id,
                          selecionadoModId: widget.moduloSelecionado?.id,
                          selecionadoArqId: widget.arquivoSelecionado?.id,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (emModulo && widget.onVoltarEcossistema != null)
                Positioned(
                  top: 12,
                  left: 12,
                  child: _botaoTexto(
                    theme: theme,
                    icone: Icons.arrow_back_rounded,
                    rotulo: 'Ecossistema',
                    onTap: () {
                      _enquadrar();
                      widget.onVoltarEcossistema!();
                    },
                  ),
                ),
              Positioned(
                top: 12,
                right: 12,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _botaoIcone(
                      theme: theme,
                      icone: Icons.add_rounded,
                      tooltip: 'Ampliar',
                      onTap: () => _ajustarZoom(1.25, viewport),
                    ),
                    const SizedBox(width: 6),
                    _botaoIcone(
                      theme: theme,
                      icone: Icons.remove_rounded,
                      tooltip: 'Reduzir',
                      onTap: () => _ajustarZoom(0.8, viewport),
                    ),
                    const SizedBox(width: 6),
                    _botaoIcone(
                      theme: theme,
                      icone: Icons.center_focus_strong_rounded,
                      tooltip: 'Enquadrar',
                      onTap: _enquadrar,
                    ),
                    if (compacto && widget.altura != null) ...[
                      const SizedBox(width: 6),
                      _botaoIcone(
                        theme: theme,
                        icone: Icons.open_in_full_rounded,
                        tooltip: 'Abrir em tela cheia',
                        onTap: _abrirTelaCheia,
                      ),
                    ],
                  ],
                ),
              ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 8,
                child: compacto
                    ? Align(
                        alignment: Alignment.centerLeft,
                        child: _legenda(theme, emModulo, compacto: true),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _legenda(theme, emModulo),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    theme.backgroundColor.withValues(alpha: 0.78),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color:
                                      theme.borderColor.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                emModulo
                                    ? 'Arraste para mover • Toque em um ponto'
                                    : 'Clique em um módulo para ampliar • Arraste para mover',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.getTextStyle(
                                  fontSize: 10,
                                  color: theme.secondaryTextColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );

    return container;
  }

  Widget _legenda(AppTheme theme, bool emModulo, {bool compacto = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: emModulo
            ? [
                _dotLegenda(theme.secondaryTextColor, 'Saudável'),
                const SizedBox(width: 8),
                _dotLegenda(theme.textColor, 'Atenção'),
                const SizedBox(width: 8),
                _dotLegenda(theme.dangerColor, compacto ? 'Teto' : 'Acima do teto'),
              ]
            : [
                _dotLegenda(theme.textColor, compacto ? 'Feature' : 'Feature (anel sólido)'),
                const SizedBox(width: 10),
                _dotLegenda(theme.secondaryTextColor, compacto ? 'Core' : 'Core (tracejado)'),
              ],
      ),
    );
  }

  Widget _dotLegenda(Color cor, String texto) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          texto,
          style: widget.theme.getTextStyle(
            fontSize: 10,
            color: widget.theme.secondaryTextColor,
          ),
        ),
      ],
    );
  }

  Widget _botaoIcone({
    required AppTheme theme,
    required IconData icone,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: theme.backgroundColor.withValues(alpha: 0.84),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: theme.borderColor.withValues(alpha: 0.45)),
          ),
          child: Icon(icone, size: 16, color: theme.textColor),
        ),
      ),
    );
  }

  Widget _botaoTexto({
    required AppTheme theme,
    required IconData icone,
    required String rotulo,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: theme.backgroundColor.withValues(alpha: 0.84),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: theme.borderColor.withValues(alpha: 0.45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icone, size: 14, color: theme.textColor),
            const SizedBox(width: 5),
            Text(
              rotulo,
              style: theme.getTextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: theme.textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

