import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/chat/models/chamada_sessao.dart';
import 'package:nous/src/features/chat/services/chamada_webrtc_service.dart';

/// Mini tela (PiP) da câmera ou tela compartilhada do próprio usuário.
/// Pode ser arrastada livremente com encaixe magnético nos 4 cantos,
/// redimensionada com toque duplo, focada no palco principal ou recolhida.
class PipCameraLocalArrastavel extends StatefulWidget {
  final ChamadaSessao sessao;
  final ChamadaWebRtcService service;
  final bool recolhido;
  final bool emFoco;
  final VoidCallback onAlternarRecolhido;
  final VoidCallback onFocarLocal;

  const PipCameraLocalArrastavel({
    super.key,
    required this.sessao,
    required this.service,
    required this.recolhido,
    required this.emFoco,
    required this.onAlternarRecolhido,
    required this.onFocarLocal,
  });

  @override
  State<PipCameraLocalArrastavel> createState() =>
      _PipCameraLocalArrastavelState();
}

class _PipCameraLocalArrastavelState extends State<PipCameraLocalArrastavel> {
  // Alinhamento normalizado: (0 = esquerda, 1 = direita), (0 = topo, 1 = base)
  double _alignX = 1.0;
  double _alignY = 0.0;
  Offset? _posicaoLivre;
  bool _expandido = false;
  bool _arrastando = false;

  static const double _margemLateral = 14.0;
  static const double _margemTopo = 78.0;
  static const double _margemBase = 114.0;

  double get _largura => _expandido ? 148.0 : 108.0;
  double get _altura => _expandido ? 208.0 : 152.0;

  Offset _calcularPosicaoEncaixada(Size area) {
    final maxLeft =
        (area.width - _largura - _margemLateral).clamp(_margemLateral, area.width);
    final maxTop =
        (area.height - _altura - _margemBase).clamp(_margemTopo, area.height);
    final left = _alignX < 0.5 ? _margemLateral : maxLeft;
    final top = _alignY < 0.5 ? _margemTopo : maxTop;
    return Offset(left, top);
  }

  void _encaixarNoCantoMaisProximo(Size area, Offset posicaoAtual) {
    final centroX = posicaoAtual.dx + (_largura / 2);
    final centroY = posicaoAtual.dy + (_altura / 2);
    setState(() {
      _alignX = centroX < (area.width / 2) ? 0.0 : 1.0;
      _alignY = centroY < (area.height / 2) ? 0.0 : 1.0;
      _posicaoLivre = null;
      _arrastando = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final area = constraints.biggest;

        if (widget.recolhido) {
          final top = _alignY < 0.5 ? _margemTopo : area.height - _margemBase - 42;
          return Stack(
            children: [
              Positioned(
                top: top.clamp(_margemTopo, area.height - 60),
                right: _alignX >= 0.5 ? 12 : null,
                left: _alignX < 0.5 ? 12 : null,
                child: _buildPilulaRecolhida(),
              ),
            ],
          );
        }

        final pos = _posicaoLivre ?? _calcularPosicaoEncaixada(area);
        final left = pos.dx.clamp(
          _margemLateral,
          (area.width - _largura - _margemLateral).clamp(_margemLateral, area.width),
        );
        final top = pos.dy.clamp(
          _margemTopo,
          (area.height - _altura - _margemBase).clamp(_margemTopo, area.height),
        );

        return Stack(
          children: [
            AnimatedPositioned(
              duration: _arrastando
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              left: left,
              top: top,
              width: _largura,
              height: _altura,
              child: GestureDetector(
                onTap: widget.onFocarLocal,
                onDoubleTap: () => setState(() => _expandido = !_expandido),
                onPanStart: (_) {
                  setState(() {
                    _arrastando = true;
                    _posicaoLivre = Offset(left, top);
                  });
                },
                onPanUpdate: (details) {
                  setState(() {
                    final base = _posicaoLivre ?? Offset(left, top);
                    _posicaoLivre = base + details.delta;
                  });
                },
                onPanEnd: (_) {
                  _encaixarNoCantoMaisProximo(area, _posicaoLivre ?? Offset(left, top));
                },
                child: _buildCardVideo(),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPilulaRecolhida() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.onAlternarRecolhido,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF1E2838).withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.25),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.picture_in_picture_alt_rounded,
                  color: Colors.white, size: 16),
              SizedBox(width: 6),
              Text(
                'Minha câmera',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardVideo() {
    final compartilhando = widget.sessao.compartilhandoTela;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: const Color(0xFF151C26),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: widget.emFoco
              ? const Color(0xFF5865F2)
              : (_arrastando
                  ? Colors.white.withValues(alpha: 0.75)
                  : Colors.white.withValues(alpha: 0.3)),
          width: widget.emFoco ? 2.4 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: _arrastando ? 0.65 : 0.45),
            blurRadius: _arrastando ? 18 : 10,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: widget.service.cameraFrontalAtiva,
            builder: (_, ehFrontal, _) {
              return RTCVideoView(
                widget.service.renderizadorLocal,
                mirror: ehFrontal && !compartilhando,
                objectFit: compartilhando
                    ? RTCVideoViewObjectFit.RTCVideoViewObjectFitContain
                    : RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              );
            },
          ),
          // Topo direito: recolher e redimensionar
          Positioned(
            top: 6,
            right: 6,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _botaoMini(
                  icone: _expandido
                      ? Icons.close_fullscreen_rounded
                      : Icons.open_in_full_rounded,
                  tooltip: _expandido ? 'Compactar' : 'Expandir',
                  onTap: () => setState(() => _expandido = !_expandido),
                ),
                const SizedBox(width: 4),
                _botaoMini(
                  icone: Icons.visibility_off_outlined,
                  tooltip: 'Ocultar miniatura',
                  onTap: widget.onAlternarRecolhido,
                ),
              ],
            ),
          ),
          // Rodapé: etiqueta Você + indicador de mic mutado
          Positioned(
            left: 6,
            right: 6,
            bottom: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      compartilhando ? 'Sua tela' : 'Você',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (widget.service.microfoneMutado)
                    Icon(
                      Icons.mic_off_rounded,
                      color: ThemeController.currentTheme.value.dangerColor,
                      size: 12,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _botaoMini({
    required IconData icone,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.58),
            shape: BoxShape.circle,
          ),
          child: Icon(icone, color: Colors.white, size: 13),
        ),
      ),
    );
  }
}
