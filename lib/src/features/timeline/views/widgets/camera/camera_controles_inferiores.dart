import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/timeline/views/widgets/camera_criacao_view.dart';

/// Controles inferiores da câmera no estilo Instagram: disparador central foto/vídeo,
/// atalho de galeria e seletor deslizável minimalista entre Publicação e Story.
class CameraControlesInferiores extends StatelessWidget {
  final AppTheme theme;
  final bool gravandoVideo;
  final bool processando;
  final DestinoCapturaCamera destino;
  final String Function(DestinoCapturaCamera) rotuloDestino;
  final VoidCallback onTirarFoto;
  final VoidCallback onIniciarGravacaoVideo;
  final VoidCallback onPararGravacaoVideo;
  final VoidCallback onAbrirGaleria;
  final ValueChanged<DestinoCapturaCamera> onSelecionarDestino;

  const CameraControlesInferiores({
    super.key,
    required this.theme,
    required this.gravandoVideo,
    required this.processando,
    required this.destino,
    required this.rotuloDestino,
    required this.onTirarFoto,
    required this.onIniciarGravacaoVideo,
    required this.onPararGravacaoVideo,
    required this.onAbrirGaleria,
    required this.onSelecionarDestino,
  });

  bool get _ehStory => destino == DestinoCapturaCamera.story;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildDisparador(),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              _buildBotaoGaleria(),
              Expanded(
                child: Center(
                  child: _buildSeletorModoInstagram(),
                ),
              ),
              const SizedBox(width: 42),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _ehStory
              ? const SizedBox(width: double.infinity, height: 0)
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: _buildSubModosPublicacao(),
                ),
        ),
      ],
    );
  }

  Widget _buildDisparador() {
    return Tooltip(
      message: 'Toque para foto • Segure para gravar vídeo',
      child: GestureDetector(
        onTap: onTirarFoto,
        onLongPressStart: (_) => onIniciarGravacaoVideo(),
        onLongPressEnd: (_) => onPararGravacaoVideo(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          width: gravandoVideo ? 86 : 80,
          height: gravandoVideo ? 86 : 80,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: gravandoVideo ? theme.dangerColor : theme.textColor,
              width: 4,
            ),
            color: theme.backgroundColor.withValues(alpha: 0.12),
          ),
          alignment: Alignment.center,
          child: processando
              ? SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: theme.textColor,
                  ),
                )
              : AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  width: gravandoVideo ? 30 : 64,
                  height: gravandoVideo ? 30 : 64,
                  decoration: BoxDecoration(
                    color: gravandoVideo
                        ? theme.dangerColor
                        : theme.textColor.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(gravandoVideo ? 8 : 32),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildBotaoGaleria() {
    return InkWell(
      onTap: onAbrirGaleria,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: theme.backgroundColor.withValues(alpha: 0.48),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: theme.textColor.withValues(alpha: 0.6),
            width: 1.5,
          ),
        ),
        child: Icon(
          Icons.photo_library_outlined,
          color: theme.textColor,
          size: 20,
        ),
      ),
    );
  }

  Widget _buildSeletorModoInstagram() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) {
        final v = details.primaryVelocity ?? 0;
        if (v < -80 && _ehStory) {
          onSelecionarDestino(DestinoCapturaCamera.fotos);
        } else if (v > 80 && !_ehStory) {
          onSelecionarDestino(DestinoCapturaCamera.story);
        }
      },
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: theme.backgroundColor.withValues(alpha: 0.52),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: theme.textColor.withValues(alpha: 0.14),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildItemModo(
              label: 'STORY',
              ativo: _ehStory,
              onTap: () => onSelecionarDestino(DestinoCapturaCamera.story),
            ),
            const SizedBox(width: 2),
            _buildItemModo(
              label: 'PUBLICAÇÃO',
              ativo: !_ehStory,
              onTap: () {
                if (_ehStory) {
                  onSelecionarDestino(DestinoCapturaCamera.fotos);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemModo({
    required String label,
    required bool ativo,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: ativo
              ? theme.textColor.withValues(alpha: 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          style: theme
              .getTextStyle(
                fontSize: 12,
                fontWeight: ativo ? FontWeight.w700 : FontWeight.w500,
                color: ativo
                    ? theme.textColor
                    : theme.textColor.withValues(alpha: 0.52),
              )
              .copyWith(letterSpacing: 1.2),
          child: Text(label),
        ),
      ),
    );
  }

  Widget _buildSubModosPublicacao() {
    final subModos = DestinoCapturaCamera.values
        .where((d) => d != DestinoCapturaCamera.story)
        .toList();

    return Container(
      height: 36,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(20),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        itemCount: subModos.length,
        separatorBuilder: (_, _) => const SizedBox(width: 4),
        itemBuilder: (context, index) {
          final d = subModos[index];
          final ativo = destino == d;
          return GestureDetector(
            onTap: () => onSelecionarDestino(d),
            behavior: HitTestBehavior.opaque,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 180),
                      style: theme.getTextStyle(
                        fontSize: 12,
                        fontWeight: ativo ? FontWeight.w700 : FontWeight.w500,
                        color: ativo
                            ? theme.textColor
                            : theme.textColor.withValues(alpha: 0.52),
                      ),
                      child: Text(rotuloDestino(d)),
                    ),
                    const SizedBox(height: 3),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      width: ativo ? 18 : 0,
                      height: 2,
                      decoration: BoxDecoration(
                        color: theme.textColor,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
