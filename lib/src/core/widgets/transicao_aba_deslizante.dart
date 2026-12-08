import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Envolve o conteúdo de uma aba com arraste horizontal interativo (1:1 com o
/// dedo, com retorno elástico ao soltar antes do limiar) e transição direcional
/// suave (`SlideTransition` + `FadeTransition`).
class TransicaoAbaDeslizante<T> extends StatefulWidget {
  final List<T> abas;
  final T abaAtual;
  final ValueChanged<T> onTrocarAba;
  final Widget child;
  final bool habilitarArraste;
  final Duration duracao;

  /// Notifica o progresso contínuo do arraste (`-1.0` a `+1.0`):
  /// negativo ao puxar para a direita (aba anterior) e positivo ao puxar para
  /// a esquerda (próxima aba). Útil para mover indicadores de aba ao vivo.
  final ValueChanged<double>? onProgressoArraste;

  const TransicaoAbaDeslizante({
    super.key,
    required this.abas,
    required this.abaAtual,
    required this.onTrocarAba,
    required this.child,
    this.habilitarArraste = true,
    this.duracao = const Duration(milliseconds: 280),
    this.onProgressoArraste,
  });

  @override
  State<TransicaoAbaDeslizante<T>> createState() =>
      _TransicaoAbaDeslizanteState<T>();
}

class _TransicaoAbaDeslizanteState<T> extends State<TransicaoAbaDeslizante<T>>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dragController;
  int _direcao = 1;
  double _larguraContainer = 360.0;
  bool _arrastando = false;

  @override
  void initState() {
    super.initState();
    _dragController = AnimationController.unbounded(vsync: this, value: 0.0)
      ..addListener(_aoAtualizarDragController);
  }

  void _aoAtualizarDragController() {
    if (widget.onProgressoArraste != null) {
      // Inverte sinal: arrastar para esquerda (value < 0) = avançar (+progresso)
      widget.onProgressoArraste!(-_dragController.value);
    }
  }

  @override
  void dispose() {
    _dragController.removeListener(_aoAtualizarDragController);
    _dragController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant TransicaoAbaDeslizante<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.abaAtual != widget.abaAtual) {
      final idxAntigo = widget.abas.indexOf(oldWidget.abaAtual);
      final idxNovo = widget.abas.indexOf(widget.abaAtual);
      if (idxAntigo >= 0 && idxNovo >= 0 && idxAntigo != idxNovo) {
        _direcao = idxNovo > idxAntigo ? 1 : -1;
      }
      _dragController.value = 0.0;
    }
  }

  void _aoIniciarArraste(DragStartDetails details) {
    _dragController.stop();
    _arrastando = true;
    final largura = context.size?.width ?? 360.0;
    _larguraContainer = largura > 0 ? largura : 360.0;
  }

  void _aoAtualizarArraste(DragUpdateDetails details) {
    if (!widget.habilitarArraste || widget.abas.length <= 1) return;
    final idxAtual = widget.abas.indexOf(widget.abaAtual);
    if (idxAtual < 0) return;

    final deltaNorm = details.delta.dx / _larguraContainer;
    var novo = _dragController.value + deltaNorm;

    final naPrimeira = idxAtual == 0;
    final naUltima = idxAtual == widget.abas.length - 1;

    // Efeito elástico nas extremidades quando não há aba na direção
    if (naPrimeira && novo > 0) {
      novo = (_dragController.value + deltaNorm * 0.25).clamp(0.0, 0.18);
    } else if (naUltima && novo < 0) {
      novo = (_dragController.value + deltaNorm * 0.25).clamp(-0.18, 0.0);
    } else {
      novo = novo.clamp(-0.95, 0.95);
    }

    _dragController.value = novo;
  }

  void _aoTerminarArraste(DragEndDetails details) {
    _arrastando = false;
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

    final querAvancar = val <= -0.26 || vel <= -240;
    final querVoltar = val >= 0.26 || vel >= 240;

    if (querAvancar && idxAtual < widget.abas.length - 1) {
      _direcao = 1;
      _dragController.value = 0.0;
      widget.onTrocarAba(widget.abas[idxAtual + 1]);
      return;
    }

    if (querVoltar && idxAtual > 0) {
      _direcao = -1;
      _dragController.value = 0.0;
      widget.onTrocarAba(widget.abas[idxAtual - 1]);
      return;
    }

    _voltarAoCentro();
  }

  void _voltarAoCentro() {
    if (_dragController.value == 0.0) return;
    _dragController.animateTo(
      0.0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final chaveAtual = ValueKey<T>(widget.abaAtual);

    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: widget.habilitarArraste && widget.abas.length > 1
          ? <Type, GestureRecognizerFactory>{
              HorizontalDragGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                      HorizontalDragGestureRecognizer>(
                () => HorizontalDragGestureRecognizer(debugOwner: this),
                (HorizontalDragGestureRecognizer instance) {
                  instance
                    ..dragStartBehavior = DragStartBehavior.down
                    ..onStart = _aoIniciarArraste
                    ..onUpdate = _aoAtualizarArraste
                    ..onEnd = _aoTerminarArraste
                    ..onCancel = () {
                      _arrastando = false;
                      _voltarAoCentro();
                    };
                },
              ),
            }
          : const <Type, GestureRecognizerFactory>{},
      child: ClipRect(
        child: AnimatedBuilder(
          animation: _dragController,
          builder: (context, child) {
            final deslocamentoPx = _dragController.value * _larguraContainer;
            final opacidadeDrag =
                (1.0 - (_dragController.value.abs() * 0.25)).clamp(0.75, 1.0);
            return Transform.translate(
              offset: Offset(deslocamentoPx, 0),
              child: Opacity(
                opacity: _arrastando || _dragController.value != 0.0
                    ? opacidadeDrag
                    : 1.0,
                child: child,
              ),
            );
          },
          child: AnimatedSwitcher(
            duration: widget.duracao,
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            layoutBuilder: (currentChild, previousChildren) {
              return Stack(
                alignment: Alignment.topCenter,
                children: [
                  ...previousChildren,
                  ?currentChild,
                ],
              );
            },
            transitionBuilder: (child, animation) {
              final ehEntrada = child.key == chaveAtual;
              final inicioX = ehEntrada ? _direcao * 0.28 : -_direcao * 0.28;
              final offsetTween = Tween<Offset>(
                begin: Offset(inicioX, 0),
                end: Offset.zero,
              );
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: animation.drive(offsetTween),
                  child: child,
                ),
              );
            },
            child: KeyedSubtree(
              key: chaveAtual,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
