import 'package:flutter/material.dart';

/// Envolve o conteúdo de uma aba com arraste horizontal interativo (1:1 com o
/// dedo) exibindo a aba atual e a aba vizinha lado a lado sem espaço vazio,
/// com retorno suave se soltar antes do limiar ou fixação contínua ao completar.
class TransicaoAbaDeslizante<T> extends StatefulWidget {
  final List<T> abas;
  final T abaAtual;
  final ValueChanged<T> onTrocarAba;
  final Widget Function(BuildContext context, T aba)? itemBuilder;
  final Widget? child;
  final bool habilitarArraste;
  final Duration duracao;

  /// Notifica o progresso contínuo do arraste (`-1.0` a `+1.0`):
  /// negativo ao puxar para a direita (aba anterior) e positivo ao puxar para
  /// a esquerda (próxima aba).
  final ValueChanged<double>? onProgressoArraste;

  /// Chamado assim que uma aba vizinha começa a ser revelada pelo arraste,
  /// permitindo pré-carregar dados em cache.
  final ValueChanged<T>? onPrepararAba;

  const TransicaoAbaDeslizante({
    super.key,
    required this.abas,
    required this.abaAtual,
    required this.onTrocarAba,
    this.itemBuilder,
    this.child,
    this.habilitarArraste = true,
    this.duracao = const Duration(milliseconds: 260),
    this.onProgressoArraste,
    this.onPrepararAba,
  }) : assert(itemBuilder != null || child != null);

  @override
  State<TransicaoAbaDeslizante<T>> createState() =>
      _TransicaoAbaDeslizanteState<T>();
}

class _TransicaoAbaDeslizanteState<T> extends State<TransicaoAbaDeslizante<T>>
    with TickerProviderStateMixin {
  late final AnimationController _dragController;
  late final AnimationController _clickController;

  double _larguraContainer = 360.0;
  bool _animandoConclusaoArraste = false;
  bool _ignorarProximoDidUpdate = false;
  T? _ultimaAbaPreparada;

  T? _abaSaindoPorClique;
  int _direcaoClique = 1;

  @override
  void initState() {
    super.initState();
    _dragController = AnimationController.unbounded(vsync: this, value: 0.0)
      ..addListener(_aoAtualizarDrag);
    _clickController = AnimationController(
      vsync: this,
      duration: widget.duracao,
      value: 1.0,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && _abaSaindoPorClique != null) {
          setState(() => _abaSaindoPorClique = null);
        }
      });
  }

  void _aoAtualizarDrag() {
    if (widget.onProgressoArraste != null) {
      widget.onProgressoArraste!(-_dragController.value);
    }
  }

  @override
  void dispose() {
    _dragController.removeListener(_aoAtualizarDrag);
    _dragController.dispose();
    _clickController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant TransicaoAbaDeslizante<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.abaAtual != widget.abaAtual) {
      if (_ignorarProximoDidUpdate) {
        _ignorarProximoDidUpdate = false;
        _ultimaAbaPreparada = null;
        return;
      }
      final idxAntigo = widget.abas.indexOf(oldWidget.abaAtual);
      final idxNovo = widget.abas.indexOf(widget.abaAtual);
      if (idxAntigo >= 0 && idxNovo >= 0 && idxAntigo != idxNovo) {
        _direcaoClique = idxNovo > idxAntigo ? 1 : -1;
        _abaSaindoPorClique = oldWidget.abaAtual;
        _dragController.value = 0.0;
        _clickController.forward(from: 0.0);
      } else {
        _abaSaindoPorClique = null;
        _dragController.value = 0.0;
      }
      _ultimaAbaPreparada = null;
    }
  }

  void _aoIniciarArraste(DragStartDetails details) {
    if (_animandoConclusaoArraste) return;
    _dragController.stop();
    if (_abaSaindoPorClique != null) {
      _clickController.stop();
      setState(() => _abaSaindoPorClique = null);
    }
    final largura = context.size?.width ?? 360.0;
    _larguraContainer = largura > 0 ? largura : 360.0;
    _ultimaAbaPreparada = null;
  }

  void _aoAtualizarArraste(DragUpdateDetails details) {
    if (!widget.habilitarArraste ||
        widget.abas.length <= 1 ||
        _animandoConclusaoArraste) {
      return;
    }
    final idxAtual = widget.abas.indexOf(widget.abaAtual);
    if (idxAtual < 0) return;

    final deltaNorm = details.delta.dx / _larguraContainer;
    var novo = _dragController.value + deltaNorm;

    final naPrimeira = idxAtual == 0;
    final naUltima = idxAtual == widget.abas.length - 1;

    if (naPrimeira && novo > 0) {
      novo = (_dragController.value + deltaNorm * 0.25).clamp(0.0, 0.16);
    } else if (naUltima && novo < 0) {
      novo = (_dragController.value + deltaNorm * 0.25).clamp(-0.16, 0.0);
    } else {
      novo = novo.clamp(-0.98, 0.98);
    }

    _dragController.value = novo;

    if (novo < -0.01 && idxAtual + 1 < widget.abas.length) {
      final vizinha = widget.abas[idxAtual + 1];
      if (_ultimaAbaPreparada != vizinha) {
        _ultimaAbaPreparada = vizinha;
        widget.onPrepararAba?.call(vizinha);
      }
    } else if (novo > 0.01 && idxAtual - 1 >= 0) {
      final vizinha = widget.abas[idxAtual - 1];
      if (_ultimaAbaPreparada != vizinha) {
        _ultimaAbaPreparada = vizinha;
        widget.onPrepararAba?.call(vizinha);
      }
    }
  }

  Future<void> _aoTerminarArraste(DragEndDetails details) async {
    if (_animandoConclusaoArraste) return;
    if (!widget.habilitarArraste || widget.abas.length <= 1) {
      _voltarAoCentro();
      return;
    }

    final idxAtual = widget.abas.indexOf(widget.abaAtual);
    if (idxAtual < 0) {
      _voltarAoCentro();
      return;
    }

    final vel = details.primaryVelocity ?? 0.0;
    final val = _dragController.value;

    final querAvancar = val <= -0.24 || vel <= -220;
    final querVoltar = val >= 0.24 || vel >= 220;

    if (querAvancar && idxAtual < widget.abas.length - 1) {
      await _completarTroca(widget.abas[idxAtual + 1], -1.0);
      return;
    }

    if (querVoltar && idxAtual > 0) {
      await _completarTroca(widget.abas[idxAtual - 1], 1.0);
      return;
    }

    _voltarAoCentro();
  }

  Future<void> _completarTroca(T destino, double alvo) async {
    _animandoConclusaoArraste = true;
    widget.onPrepararAba?.call(destino);
    try {
      await _dragController.animateTo(
        alvo,
        duration: const Duration(milliseconds: 190),
        curve: Curves.easeOutCubic,
      );
      if (!mounted) return;
      _ignorarProximoDidUpdate = true;
      _dragController.value = 0.0;
      widget.onTrocarAba(destino);
    } finally {
      _animandoConclusaoArraste = false;
      _ultimaAbaPreparada = null;
    }
  }

  void _voltarAoCentro() {
    if (_dragController.value == 0.0) return;
    _dragController.animateTo(
      0.0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _construirItem(BuildContext context, T aba) {
    if (widget.itemBuilder != null) {
      return widget.itemBuilder!(context, aba);
    }
    return widget.child!;
  }

  Widget _construirStackTransicao(
    BuildContext context, {
    required double offsetAtual,
    required T? abaSecundaria,
    required double offsetSecundaria,
    required bool alturaLimitada,
  }) {
    Widget? filhoSecundario;
    if (abaSecundaria != null) {
      final itemSecundario = _construirItem(context, abaSecundaria);
      filhoSecundario = Positioned.fill(
        child: IgnorePointer(
          child: Transform.translate(
            offset: Offset(offsetSecundaria, 0),
            child: alturaLimitada
                ? Align(
                    alignment: Alignment.topCenter,
                    child: itemSecundario,
                  )
                : OverflowBox(
                    alignment: Alignment.topCenter,
                    minWidth: _larguraContainer,
                    maxWidth: _larguraContainer,
                    minHeight: 0,
                    maxHeight: double.infinity,
                    child: itemSecundario,
                  ),
          ),
        ),
      );
    }

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Transform.translate(
          offset: Offset(offsetAtual, 0),
          child: _construirItem(context, widget.abaAtual),
        ),
        ?filhoSecundario,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final podeArrastar = widget.habilitarArraste && widget.abas.length > 1;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: podeArrastar ? _aoIniciarArraste : null,
      onHorizontalDragUpdate: podeArrastar ? _aoAtualizarArraste : null,
      onHorizontalDragEnd: podeArrastar ? _aoTerminarArraste : null,
      onHorizontalDragCancel: podeArrastar ? _voltarAoCentro : null,
      child: ClipRect(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth.isFinite && constraints.maxWidth > 0) {
              _larguraContainer = constraints.maxWidth;
            }
            final alturaLimitada = constraints.hasBoundedHeight;
            return AnimatedBuilder(
              animation: Listenable.merge([_dragController, _clickController]),
              builder: (context, _) {
                final idxAtual = widget.abas.indexOf(widget.abaAtual);
                final dragVal = _dragController.value;

                // Caso 1: Transição por clique na barra de abas
                if (_abaSaindoPorClique != null &&
                    _clickController.isAnimating) {
                  final t =
                      Curves.easeOutCubic.transform(_clickController.value);
                  final offsetAtual =
                      _direcaoClique * (1.0 - t) * _larguraContainer;
                  final offsetSaindo = -_direcaoClique * t * _larguraContainer;
                  return _construirStackTransicao(
                    context,
                    offsetAtual: offsetAtual,
                    abaSecundaria: _abaSaindoPorClique as T,
                    offsetSecundaria: offsetSaindo,
                    alturaLimitada: alturaLimitada,
                  );
                }

                // Caso 2: Parado na aba atual
                if (dragVal == 0.0 || idxAtual < 0) {
                  return KeyedSubtree(
                    key: ValueKey<T>(widget.abaAtual),
                    child: _construirItem(context, widget.abaAtual),
                  );
                }

                // Caso 3: Arrastando ao vivo — aba atual + aba vizinha lado a lado
                T? abaVizinha;
                double offsetVizinha = 0.0;
                if (dragVal < 0 && idxAtual + 1 < widget.abas.length) {
                  abaVizinha = widget.abas[idxAtual + 1];
                  offsetVizinha = (dragVal + 1.0) * _larguraContainer;
                } else if (dragVal > 0 && idxAtual - 1 >= 0) {
                  abaVizinha = widget.abas[idxAtual - 1];
                  offsetVizinha = (dragVal - 1.0) * _larguraContainer;
                }

                final offsetAtual = dragVal * _larguraContainer;

                return _construirStackTransicao(
                  context,
                  offsetAtual: offsetAtual,
                  abaSecundaria: abaVizinha,
                  offsetSecundaria: offsetVizinha,
                  alturaLimitada: alturaLimitada,
                );
              },
            );
          },
        ),
      ),
    );
  }
}
