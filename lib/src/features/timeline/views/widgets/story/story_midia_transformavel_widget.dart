import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/player_video_nous_widget.dart';

/// Renderiza a mídia de um Story (foto ou vídeo) com suporte a enquadramento
/// interativo estilo Instagram (pinça para zoom, arraste livre e rotação com dois dedos).
class StoryMidiaTransformavelWidget extends StatefulWidget {
  final AppTheme theme;
  final String caminhoArquivo;
  final bool ehVideo;
  final double escala;
  final double offsetX;
  final double offsetY;
  final double rotacao;
  final bool editavel;
  final bool pausado;
  final ValueChanged<Duration>? onDuracaoDetectada;
  final void Function(
    double escala,
    double offsetX,
    double offsetY,
    double rotacao,
  )? onTransformChanged;

  const StoryMidiaTransformavelWidget({
    super.key,
    required this.theme,
    required this.caminhoArquivo,
    required this.ehVideo,
    this.escala = 1.0,
    this.offsetX = 0.0,
    this.offsetY = 0.0,
    this.rotacao = 0.0,
    this.editavel = false,
    this.pausado = false,
    this.onDuracaoDetectada,
    this.onTransformChanged,
  });

  @override
  State<StoryMidiaTransformavelWidget> createState() =>
      _StoryMidiaTransformavelWidgetState();
}

class _StoryMidiaTransformavelWidgetState
    extends State<StoryMidiaTransformavelWidget> {
  double _escalaInicio = 1.0;
  double _rotacaoInicio = 0.0;
  Offset _focoInicio = Offset.zero;
  double _offsetXInicio = 0.0;
  double _offsetYInicio = 0.0;
  bool _emGesto = false;

  double _snapRotacao(double rad) {
    const tolerancia = 0.065; // ~3.7 graus
    for (final alvo in const [
      0.0,
      math.pi / 2,
      -math.pi / 2,
      math.pi,
      -math.pi,
    ]) {
      if ((rad - alvo).abs() < tolerancia) return alvo;
    }
    return rad;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite && constraints.maxWidth > 0
            ? constraints.maxWidth
            : 360.0;
        final h = constraints.maxHeight.isFinite && constraints.maxHeight > 0
            ? constraints.maxHeight
            : 640.0;

        final midia = widget.ehVideo
            ? AbsorbPointer(
                absorbing: widget.editavel,
                child: Center(
                  child: PlayerVideoNousWidget(
                    key: ValueKey('story_video_${widget.caminhoArquivo}'),
                    theme: widget.theme,
                    caminhoVideo: widget.caminhoArquivo,
                    aspectRatio: 9 / 16,
                    autoPlay: true,
                    pausado: widget.pausado,
                    onDuracaoDetectada: widget.onDuracaoDetectada,
                  ),
                ),
              )
            : Image.file(
                File(widget.caminhoArquivo),
                fit: BoxFit.contain,
                cacheWidth: 1080,
                errorBuilder: (_, _, _) => Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: widget.theme.secondaryTextColor.withValues(alpha: 0.6),
                    size: 48,
                  ),
                ),
              );

        final transformada = Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..translateByDouble(
              widget.offsetX * w,
              widget.offsetY * h,
              0.0,
              1.0,
            )
            ..rotateZ(widget.rotacao)
            ..scaleByDouble(widget.escala, widget.escala, 1.0, 1.0),
          child: SizedBox(
            width: w,
            height: h,
            child: midia,
          ),
        );

        if (!widget.editavel) {
          return ClipRect(child: transformada);
        }

        final alinhadoCentroX = widget.offsetX.abs() < 0.025;
        final alinhadoCentroY = widget.offsetY.abs() < 0.025;

        return Listener(
          onPointerSignal: (event) {
            if (event is PointerScrollEvent) {
              final delta = -event.scrollDelta.dy * 0.0015;
              final novaEscala = (widget.escala + delta).clamp(0.4, 4.0);
              widget.onTransformChanged?.call(
                novaEscala,
                widget.offsetX,
                widget.offsetY,
                widget.rotacao,
              );
            }
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onDoubleTap: () {
              // Duplo toque reseta o enquadramento ao padrão 1:1
              widget.onTransformChanged?.call(1.0, 0.0, 0.0, 0.0);
            },
            onScaleStart: (details) {
              _escalaInicio = widget.escala;
              _rotacaoInicio = widget.rotacao;
              _focoInicio = details.focalPoint;
              _offsetXInicio = widget.offsetX;
              _offsetYInicio = widget.offsetY;
              setState(() => _emGesto = true);
            },
            onScaleUpdate: (details) {
              final delta = details.focalPoint - _focoInicio;
              var novoX = (_offsetXInicio + delta.dx / w).clamp(-0.9, 0.9);
              var novoY = (_offsetYInicio + delta.dy / h).clamp(-0.9, 0.9);
              if (novoX.abs() < 0.02) novoX = 0.0;
              if (novoY.abs() < 0.02) novoY = 0.0;

              final novaEscala =
                  (_escalaInicio * details.scale).clamp(0.4, 4.0);
              final novaRotacao = details.pointerCount >= 2
                  ? _snapRotacao(_rotacaoInicio + details.rotation)
                  : widget.rotacao;

              widget.onTransformChanged?.call(
                novaEscala,
                novoX,
                novoY,
                novaRotacao,
              );
            },
            onScaleEnd: (_) {
              if (mounted) setState(() => _emGesto = false);
            },
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  transformada,
                  if (_emGesto && alinhadoCentroX)
                    Center(
                      child: Container(
                        width: 1,
                        height: h,
                        color: widget.theme.buttonColor.withValues(alpha: 0.7),
                      ),
                    ),
                  if (_emGesto && alinhadoCentroY)
                    Center(
                      child: Container(
                        width: w,
                        height: 1,
                        color: widget.theme.buttonColor.withValues(alpha: 0.7),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
