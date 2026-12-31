part of 'mapa_grafo_visual_widget.dart';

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
  final bool compacto;
  final double escalaAtual;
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
    required this.compacto,
    required this.escalaAtual,
    required this.focoModId,
    required this.focoArqId,
    required this.selecionadoModId,
    required this.selecionadoArqId,
  });

  @override
  void paint(Canvas canvas, Size size) {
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

    final retangulosEtiquetas = <Rect>[];
    final nosOrdenadosEtiqueta = [...cena.nos]..sort((a, b) {
        final prioA =
            (a.modulo.id == focoModId || a.modulo.id == selecionadoModId)
                ? 0
                : 1;
        final prioB =
            (b.modulo.id == focoModId || b.modulo.id == selecionadoModId)
                ? 0
                : 1;
        return prioA.compareTo(prioB);
      });
    for (final no in nosOrdenadosEtiqueta) {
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

      canvas.drawCircle(
        p,
        r,
        Paint()
          ..color = (isFoco ? theme.cardBackgroundColor : theme.backgroundColor)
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

      final nomeCurto = no.modulo.name.contains('/')
          ? no.modulo.name.split('/').last
          : no.modulo.name;
      final deveMostrarEtiqueta =
          !compacto || escalaAtual >= 1.35 || isFoco || isSel;
      if (deveMostrarEtiqueta) {
        _desenharEtiquetaSemColisao(
          canvas,
          compacto ? nomeCurto : no.modulo.name,
          Offset(p.dx, p.dy + r + 11),
          destaque: isFoco,
          alpha: alpha,
          ocupados: retangulosEtiquetas,
          fontSize: compacto ? 9.0 : 10.5,
          forcar: isFoco || isSel,
        );
      }
    }
  }

  void _pintarArquivos(Canvas canvas, _CenaArquivos cena) {
    final s = projecao.scale;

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

      if (isFoco || (ligado && (!compacto || escalaAtual >= 1.6))) {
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

  void _desenharEtiquetaSemColisao(
    Canvas canvas,
    String texto,
    Offset centro, {
    required bool destaque,
    required double alpha,
    required List<Rect> ocupados,
    double fontSize = 10.5,
    bool forcar = false,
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
    )..layout(maxWidth: 160);

    final rect = Rect.fromCenter(
      center: centro,
      width: tp.width + 12,
      height: tp.height + 5,
    );
    if (!forcar) {
      for (final o in ocupados) {
        if (rect.inflate(2).overlaps(o)) return;
      }
    }
    ocupados.add(rect);

    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(999));
    canvas.drawRRect(
      rrect,
      Paint()..color = theme.backgroundColor.withValues(alpha: 0.84 * alpha),
    );
    if (destaque) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = theme.borderColor.withValues(alpha: 0.6 * alpha),
      );
    }
    tp.paint(canvas, Offset(centro.dx - tp.width / 2, centro.dy - tp.height / 2));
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
        oldDelegate.compacto != compacto ||
        oldDelegate.escalaAtual != escalaAtual ||
        oldDelegate.theme != theme;
  }
}
