import 'dart:io';

import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';

/// Miniatura da loja no mapa com animação de elevação, escala e halo pulsante
/// quando segurada e arrastada pelo usuário.
class MiniaturaLojaArrastavel extends StatefulWidget {
  final AppTheme theme;
  final String logoLoja;
  final String nomeLoja;
  final bool arrastando;
  final bool podeEditar;

  const MiniaturaLojaArrastavel({
    super.key,
    required this.theme,
    required this.logoLoja,
    required this.nomeLoja,
    required this.arrastando,
    required this.podeEditar,
  });

  @override
  State<MiniaturaLojaArrastavel> createState() =>
      _MiniaturaLojaArrastavelState();
}

class _MiniaturaLojaArrastavelState extends State<MiniaturaLojaArrastavel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _pulseAnim = CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    );
    if (widget.arrastando) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant MiniaturaLojaArrastavel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.arrastando && !oldWidget.arrastando) {
      _pulseController.repeat(reverse: true);
    } else if (!widget.arrastando && oldWidget.arrastando) {
      _pulseController.stop();
      _pulseController.reset();
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final arrastando = widget.arrastando;
    final caminhoLogo = ImagemService.resolverCaminhoExistente(widget.logoLoja);

    return MouseRegion(
      cursor: widget.podeEditar
          ? (arrastando ? SystemMouseCursors.grabbing : SystemMouseCursors.grab)
          : SystemMouseCursors.basic,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutBack,
        transform: Matrix4.translationValues(0, arrastando ? -14 : 0, 0),
        child: AnimatedScale(
          scale: arrastando ? 1.24 : 1.0,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutBack,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedBuilder(
                animation: _pulseAnim,
                builder: (context, child) {
                  final pulso = arrastando ? _pulseAnim.value : 0.0;
                  return Container(
                    padding: EdgeInsets.all(arrastando ? 5 + (pulso * 3) : 0),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: arrastando
                          ? theme.buttonColor
                              .withValues(alpha: 0.22 + (0.14 * pulso))
                          : Colors.transparent,
                    ),
                    child: child,
                  );
                },
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: theme.cardBackgroundColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: arrastando ? theme.buttonColor : theme.textColor,
                      width: arrastando ? 2.6 : 1.8,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black
                            .withValues(alpha: arrastando ? 0.52 : 0.4),
                        blurRadius: arrastando ? 14 : 6,
                        offset: Offset(0, arrastando ? 6 : 2),
                      ),
                    ],
                  ),
                  child: caminhoLogo != null
                      ? ClipOval(
                          child: Image.file(
                            File(caminhoLogo),
                            fit: BoxFit.cover,
                            cacheWidth: 112,
                            cacheHeight: 112,
                            filterQuality: FilterQuality.low,
                          ),
                        )
                      : Icon(
                          Icons.storefront_rounded,
                          size: 20,
                          color: theme.textColor,
                        ),
                ),
              ),
              if (widget.nomeLoja.trim().isNotEmpty) ...[
                const SizedBox(height: 2),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: arrastando
                        ? theme.buttonColor
                        : theme.cardBackgroundColor.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    widget.nomeLoja.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.getTextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color:
                          arrastando ? theme.buttonTextColor : theme.textColor,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
