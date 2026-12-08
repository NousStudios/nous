import 'package:flutter/material.dart';

/// Envolve o conteúdo de uma aba com detecção de arraste horizontal e
/// transição direcional suave (`SlideTransition` + `FadeTransition`).
class TransicaoAbaDeslizante<T> extends StatefulWidget {
  final List<T> abas;
  final T abaAtual;
  final ValueChanged<T> onTrocarAba;
  final Widget child;
  final bool habilitarArraste;
  final Duration duracao;

  const TransicaoAbaDeslizante({
    super.key,
    required this.abas,
    required this.abaAtual,
    required this.onTrocarAba,
    required this.child,
    this.habilitarArraste = true,
    this.duracao = const Duration(milliseconds: 280),
  });

  @override
  State<TransicaoAbaDeslizante<T>> createState() =>
      _TransicaoAbaDeslizanteState<T>();
}

class _TransicaoAbaDeslizanteState<T> extends State<TransicaoAbaDeslizante<T>> {
  int _direcao = 1;
  double _deltaArraste = 0.0;

  @override
  void didUpdateWidget(covariant TransicaoAbaDeslizante<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.abaAtual != widget.abaAtual) {
      final idxAntigo = widget.abas.indexOf(oldWidget.abaAtual);
      final idxNovo = widget.abas.indexOf(widget.abaAtual);
      if (idxAntigo >= 0 && idxNovo >= 0 && idxAntigo != idxNovo) {
        _direcao = idxNovo > idxAntigo ? 1 : -1;
      }
    }
  }

  void _aoTerminarArraste(DragEndDetails details) {
    if (!widget.habilitarArraste || widget.abas.length <= 1) return;
    final vel = details.primaryVelocity ?? 0;
    final passouVelocidade = vel.abs() >= 220;
    final passouDistancia = _deltaArraste.abs() >= 48;
    if (!passouVelocidade && !passouDistancia) return;

    final idxAtual = widget.abas.indexOf(widget.abaAtual);
    if (idxAtual < 0) return;

    final avancar = passouVelocidade ? vel < 0 : _deltaArraste < 0;
    final novoIdx = avancar ? idxAtual + 1 : idxAtual - 1;
    if (novoIdx < 0 || novoIdx >= widget.abas.length) return;

    widget.onTrocarAba(widget.abas[novoIdx]);
  }

  @override
  Widget build(BuildContext context) {
    final chaveAtual = ValueKey<T>(widget.abaAtual);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (_) => _deltaArraste = 0.0,
      onHorizontalDragUpdate: (details) => _deltaArraste += details.delta.dx,
      onHorizontalDragEnd: _aoTerminarArraste,
      onHorizontalDragCancel: () => _deltaArraste = 0.0,
      child: ClipRect(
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
            final inicioX = ehEntrada ? _direcao * 0.20 : -_direcao * 0.20;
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
    );
  }
}
