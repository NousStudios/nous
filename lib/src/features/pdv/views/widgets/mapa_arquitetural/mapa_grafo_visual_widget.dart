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
    _transform.dispose();
    super.dispose();
  }

  void _enquadrar() {
    _transform.value = Matrix4.identity();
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
                child: GestureDetector(
                  onTapUp: (d) => _aoTocar(d, cenaMod, cenaArq, proj),
                  child: InteractiveViewer(
                    transformationController: _transform,
                    minScale: 0.35,
                    maxScale: 4.5,
                    boundaryMargin: const EdgeInsets.all(700),
                    panEnabled: true,
                    scaleEnabled: true,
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
                  ],
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _legenda(theme, emModulo),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: theme.backgroundColor.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: theme.borderColor.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        emModulo
                            ? 'Arraste para mover • Toque em um ponto'
                            : 'Clique em um módulo para ampliar • Arraste para mover',
                        style: theme.getTextStyle(
                          fontSize: 10,
                          color: theme.secondaryTextColor,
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

  Widget _legenda(AppTheme theme, bool emModulo) {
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
                const SizedBox(width: 10),
                _dotLegenda(theme.textColor, 'Atenção'),
                const SizedBox(width: 10),
                _dotLegenda(theme.dangerColor, 'Acima do teto'),
              ]
            : [
                _dotLegenda(theme.textColor, 'Feature (anel sólido)'),
                const SizedBox(width: 10),
                _dotLegenda(theme.secondaryTextColor, 'Core (tracejado)'),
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

class _ProjeccaoMundo {
  final Offset boundsCenter;
  final Offset viewportCenter;
  final double scale;

  const _ProjeccaoMundo({
    required this.boundsCenter,
    required this.viewportCenter,
    required this.scale,
  });

  Offset paraTela(Offset mundo) =>
      (mundo - boundsCenter) * scale + viewportCenter;
}

class _CenaModulos {
  final List<_NoModuloPos> nos;
  final Map<String, _NoModuloPos> byId;
  final Rect bounds;

  const _CenaModulos({
    required this.nos,
    required this.byId,
    required this.bounds,
  });
}

class _NoModuloPos {
  final MapaArquiteturalModulo modulo;
  final Offset pos;
  final double raio;

  const _NoModuloPos({
    required this.modulo,
    required this.pos,
    required this.raio,
  });
}

class _ClusterSpec {
  final String key;
  final List<MapaArquiteturalArquivo> itens;
  final double passo;
  final double raio;
  double cx = 0;
  double cy = 0;

  _ClusterSpec({
    required this.key,
    required this.itens,
    required this.passo,
    required this.raio,
  });
}

class _ClusterPos {
  final String key;
  final String label;
  final int count;
  final Offset centro;
  final double raio;

  const _ClusterPos({
    required this.key,
    required this.label,
    required this.count,
    required this.centro,
    required this.raio,
  });
}

class _NoArquivoPos {
  final MapaArquiteturalArquivo arquivo;
  final Offset pos;
  final double raio;

  const _NoArquivoPos({
    required this.arquivo,
    required this.pos,
    required this.raio,
  });
}

class _CenaArquivos {
  final List<_ClusterPos> clusters;
  final List<_NoArquivoPos> nos;
  final Map<String, _NoArquivoPos> byId;
  final Rect bounds;

  const _CenaArquivos({
    required this.clusters,
    required this.nos,
    required this.byId,
    required this.bounds,
  });
}

class _GrafoSitePainter extends CustomPainter {
  final AppTheme theme;
  final MapaArquiteturalDados dados;
  final _ProjeccaoMundo projecao;
  final _CenaModulos? cenaModulos;
  final _CenaArquivos? cenaArquivos;
  final String focoModId;
  final String? focoArqId;
  final String? selecionadoModId;
  final String? selecionadoArqId;

  const _GrafoSitePainter({
    required this.theme,
    required this.dados,
    required this.projecao,
    required this.cenaModulos,
    required this.cenaArquivos,
    required this.focoModId,
    required this.focoArqId,
    required this.selecionadoModId,
    required this.selecionadoArqId,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Fundo sutil de pontos (mesma textura editorial do site)
    final dot = Paint()..color = theme.borderColor.withValues(alpha: 0.08);
    for (double x = 24; x < size.width; x += 36) {
      for (double y = 24; y < size.height; y += 36) {
        canvas.drawCircle(Offset(x, y), 0.9, dot);
      }
    }

    if (cenaModulos != null) {
      _pintarEcossistema(canvas, cenaModulos!);
    } else if (cenaArquivos != null) {
      _pintarArquivos(canvas, cenaArquivos!);
    }
  }

  void _pintarEcossistema(Canvas canvas, _CenaModulos cena) {
    final centro = projecao.paraTela(Offset.zero);
    final s = projecao.scale;

    // 1. Anéis orbitais tracejados [4, 6] idênticos ao site
    _desenharElipseTracejada(
      canvas,
      centro,
      185 * s,
      165 * s,
      theme.borderColor.withValues(alpha: 0.22),
      1.0,
    );
    _desenharElipseTracejada(
      canvas,
      centro,
      315 * s,
      245 * s,
      theme.borderColor.withValues(alpha: 0.12),
      1.0,
    );

    // 2. Arestas curvas (saídas sólidas, entradas tracejadas [4, 4])
    for (final origem in cena.nos) {
      for (final entry in origem.modulo.deps.entries) {
        final destino = cena.byId[entry.key];
        if (destino == null) continue;
        final peso = entry.value;
        final p1 = projecao.paraTela(origem.pos);
        final p2 = projecao.paraTela(destino.pos);
        final ligada =
            origem.modulo.id == focoModId || destino.modulo.id == focoModId;

        if (ligada) {
          final ehSaida = origem.modulo.id == focoModId;
          final paint = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = (0.9 + peso / 48).clamp(1.1, 3.2)
            ..color = ehSaida
                ? theme.textColor.withValues(alpha: 0.78)
                : theme.secondaryTextColor.withValues(alpha: 0.42);
          _desenharCurva(canvas, p1, p2, 0.12, paint, tracejada: !ehSaida);
        } else {
          final paint = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.9
            ..color = theme.borderColor.withValues(alpha: 0.11);
          _desenharCurva(canvas, p1, p2, 0.12, paint, tracejada: false);
        }
      }
    }

    // 3. Nós (Features com anel interno; Core com borda tracejada [3, 3])
    for (final no in cena.nos) {
      final p = projecao.paraTela(no.pos);
      final r = (no.raio * s).clamp(14.0, 52.0);
      final isFoco = no.modulo.id == focoModId;
      final isSel = no.modulo.id == selecionadoModId;
      final conectado = isFoco ||
          no.modulo.deps.containsKey(focoModId) ||
          (cena.byId[focoModId]?.modulo.deps.containsKey(no.modulo.id) ?? false);

      final alpha = conectado ? 1.0 : 0.3;

      if (isFoco || isSel) {
        final halo = Paint()
          ..shader = RadialGradient(
            colors: [
              theme.textColor.withValues(alpha: 0.24),
              theme.textColor.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: p, radius: r * 2.2));
        canvas.drawCircle(p, r * 2.2, halo);
      }

      // Corpo do círculo
      canvas.drawCircle(
        p,
        r,
        Paint()
          ..color = (isFoco
                  ? theme.cardBackgroundColor
                  : theme.backgroundColor)
              .withValues(alpha: alpha * 0.96),
      );

      if (no.modulo.ehFeature) {
        canvas.drawCircle(
          p,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = isFoco ? 2.2 : 1.4
            ..color = (isFoco
                    ? theme.textColor
                    : theme.textColor.withValues(alpha: 0.52))
                .withValues(alpha: alpha),
        );
        // Anel interno sutil
        canvas.drawCircle(
          p,
          math.max(3, r - 4.5),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0
            ..color = theme.textColor.withValues(alpha: 0.14 * alpha),
        );
      } else {
        _desenharCirculoTracejado(
          canvas,
          p,
          r,
          (isFoco ? theme.textColor : theme.secondaryTextColor)
              .withValues(alpha: (isFoco ? 1.0 : 0.62) * alpha),
          isFoco ? 2.0 : 1.3,
          dash: 3.0,
          gap: 3.0,
        );
      }

      if (r > 15) {
        _desenharTexto(
          canvas,
          '${no.modulo.files}',
          p,
          fontSize: (r * 0.42).clamp(10.0, 13.0),
          fontWeight: FontWeight.w600,
          color: theme.textColor.withValues(alpha: (isFoco ? 1.0 : 0.8) * alpha),
        );
      }

      _desenharEtiqueta(
        canvas,
        no.modulo.name,
        Offset(p.dx, p.dy + r + 13),
        destaque: isFoco,
        alpha: alpha,
      );
    }
  }

  void _pintarArquivos(Canvas canvas, _CenaArquivos cena) {
    final s = projecao.scale;

    // 1. Anéis e etiquetas dos clusters por camada
    for (final c in cena.clusters) {
      final p = projecao.paraTela(c.centro);
      final r = c.raio * s;

      canvas.drawCircle(
        p,
        r,
        Paint()..color = theme.textColor.withValues(alpha: 0.018),
      );
      _desenharCirculoTracejado(
        canvas,
        p,
        r,
        theme.borderColor.withValues(alpha: 0.22),
        1.0,
        dash: 4.0,
        gap: 6.0,
      );

      _desenharEtiqueta(
        canvas,
        '${c.label} · ${c.count}',
        Offset(p.dx, p.dy - r - 10),
        destaque: false,
        alpha: 0.85,
        fontSize: 9.5,
      );
    }

    // 2. Conexões internas entre arquivos
    final usados = focoArqId != null
        ? (dados.arquivosPorId[focoArqId!]?.deps.toSet() ?? const <String>{})
        : const <String>{};
    final usadosPor = focoArqId != null
        ? (dados.usadoPor[focoArqId!]?.toSet() ?? const <String>{})
        : const <String>{};

    for (final origem in cena.nos) {
      for (final depId in origem.arquivo.deps) {
        final destino = cena.byId[depId];
        if (destino == null) continue;
        final ehSaida = origem.arquivo.id == focoArqId;
        final ehEntrada = depId == focoArqId;
        final destacar = ehSaida || ehEntrada;
        if (!destacar && cena.nos.length > 120) continue;

        final p1 = projecao.paraTela(origem.pos);
        final p2 = projecao.paraTela(destino.pos);
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = destacar ? 1.8 : 0.7
          ..color = destacar
              ? (ehSaida
                  ? theme.textColor.withValues(alpha: 0.82)
                  : theme.secondaryTextColor.withValues(alpha: 0.55))
              : theme.borderColor.withValues(alpha: 0.14);
        _desenharCurva(canvas, p1, p2, 0.10, paint, tracejada: ehEntrada);
      }
    }

    // 3. Nós dos arquivos
    for (final no in cena.nos) {
      final id = no.arquivo.id;
      final p = projecao.paraTela(no.pos);
      final r = (no.raio * s).clamp(3.2, 14.0);
      final isFoco = id == focoArqId || id == selecionadoArqId;
      final ligado = usados.contains(id) || usadosPor.contains(id);
      final esmaecido = focoArqId != null && !isFoco && !ligado;

      final corBase = switch (no.arquivo.saude) {
        SaudeArquivoMapa.acimaTeto => theme.dangerColor,
        SaudeArquivoMapa.atencao => theme.textColor,
        SaudeArquivoMapa.saudavel => theme.secondaryTextColor,
      };
      final alpha = esmaecido ? 0.22 : (isFoco ? 1.0 : 0.86);

      if (isFoco || ligado) {
        canvas.drawCircle(
          p,
          r + (isFoco ? 6 : 3.5),
          Paint()
            ..color = theme.textColor.withValues(alpha: isFoco ? 0.22 : 0.10),
        );
      }

      canvas.drawCircle(p, r, Paint()..color = corBase.withValues(alpha: alpha));

      if (isFoco || ligado) {
        _desenharEtiqueta(
          canvas,
          no.arquivo.file,
          Offset(p.dx, p.dy - r - 10),
          destaque: isFoco,
          alpha: 1.0,
          fontSize: isFoco ? 10.0 : 8.5,
        );
      }
    }
  }

  void _desenharElipseTracejada(
    Canvas canvas,
    Offset centro,
    double rx,
    double ry,
    Color cor,
    double strokeWidth,
  ) {
    final path = Path()
      ..addOval(Rect.fromCenter(center: centro, width: rx * 2, height: ry * 2));
    _desenharPathTracejado(canvas, path, cor, strokeWidth, dash: 4.0, gap: 6.0);
  }

  void _desenharCirculoTracejado(
    Canvas canvas,
    Offset centro,
    double r,
    Color cor,
    double strokeWidth, {
    required double dash,
    required double gap,
  }) {
    final path = Path()..addOval(Rect.fromCircle(center: centro, radius: r));
    _desenharPathTracejado(canvas, path, cor, strokeWidth, dash: dash, gap: gap);
  }

  void _desenharCurva(
    Canvas canvas,
    Offset p1,
    Offset p2,
    double curvatura,
    Paint paint, {
    required bool tracejada,
  }) {
    final mid = (p1 + p2) * 0.5;
    final dir = p2 - p1;
    final ctrl = Offset(mid.dx - dir.dy * curvatura, mid.dy + dir.dx * curvatura);
    final path = Path()
      ..moveTo(p1.dx, p1.dy)
      ..quadraticBezierTo(ctrl.dx, ctrl.dy, p2.dx, p2.dy);
    if (tracejada) {
      _desenharPathTracejado(
        canvas,
        path,
        paint.color,
        paint.strokeWidth,
        dash: 4.0,
        gap: 4.0,
      );
    } else {
      canvas.drawPath(path, paint);
    }
  }

  void _desenharPathTracejado(
    Canvas canvas,
    Path path,
    Color cor,
    double strokeWidth, {
    required double dash,
    required double gap,
  }) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = cor;
    for (final metric in path.computeMetrics()) {
      double dist = 0;
      while (dist < metric.length) {
        final end = math.min(dist + dash, metric.length);
        canvas.drawPath(metric.extractPath(dist, end), paint);
        dist += dash + gap;
      }
    }
  }

  void _desenharEtiqueta(
    Canvas canvas,
    String texto,
    Offset centro, {
    required bool destaque,
    required double alpha,
    double fontSize = 10.5,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: texto,
        style: theme.getTextStyle(
          fontSize: fontSize,
          fontWeight: destaque ? FontWeight.w700 : FontWeight.w500,
          color: (destaque ? theme.textColor : theme.secondaryTextColor)
              .withValues(alpha: alpha),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: 180);

    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: centro,
        width: tp.width + 12,
        height: tp.height + 5,
      ),
      const Radius.circular(999),
    );
    canvas.drawRRect(
      rect,
      Paint()..color = theme.backgroundColor.withValues(alpha: 0.78 * alpha),
    );
    if (destaque) {
      canvas.drawRRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = theme.borderColor.withValues(alpha: 0.6 * alpha),
      );
    }
    tp.paint(canvas, Offset(centro.dx - tp.width / 2, centro.dy - tp.height / 2));
  }

  void _desenharTexto(
    Canvas canvas,
    String texto,
    Offset centro, {
    required double fontSize,
    required FontWeight fontWeight,
    required Color color,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: texto,
        style: theme.getTextStyle(
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    tp.paint(canvas, Offset(centro.dx - tp.width / 2, centro.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _GrafoSitePainter oldDelegate) {
    return oldDelegate.focoModId != focoModId ||
        oldDelegate.focoArqId != focoArqId ||
        oldDelegate.selecionadoModId != selecionadoModId ||
        oldDelegate.selecionadoArqId != selecionadoArqId ||
        oldDelegate.cenaModulos != cenaModulos ||
        oldDelegate.cenaArquivos != cenaArquivos ||
        oldDelegate.theme != theme;
  }
}
