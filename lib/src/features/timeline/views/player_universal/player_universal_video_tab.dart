import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/timeline/controllers/player_universal_controller.dart';
import 'package:nous/src/features/timeline/models/publicacao_social.dart';
import 'package:nous/src/features/timeline/views/player_universal/capa_midia_universal_widget.dart';

/// Aba de vídeos do Player Universal (destaque, seguindo e grade de vídeos da rede).
class PlayerUniversalVideoTab extends StatelessWidget {
  final AppTheme theme;
  final List<PublicacaoSocial> videos;
  final List<PublicacaoSocial> videosSeguindo;
  final Widget Function(AppTheme, String, String, IconData) buildCabecalhoSecao;
  final Widget Function(
    AppTheme,
    List<PublicacaoSocial>, {
    required void Function(PublicacaoSocial) aoTocar,
  }) buildCarrosselHorizontal;
  final void Function(AppTheme, PublicacaoSocial, List<PublicacaoSocial>) abrirVideo;

  const PlayerUniversalVideoTab({
    super.key,
    required this.theme,
    required this.videos,
    required this.videosSeguindo,
    required this.buildCabecalhoSecao,
    required this.buildCarrosselHorizontal,
    required this.abrirVideo,
  });

  @override
  Widget build(BuildContext context) {
    if (videos.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 40),
          EstadoVazioContainer(
            theme: theme,
            mensagem: 'Nenhum vídeo publicado na rede ainda',
          ),
        ],
      );
    }

    final principal = videos.first;
    final demais =
        videos.length > 1 ? videos.sublist(1) : <PublicacaoSocial>[];

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 108),
      children: [
        buildCabecalhoSecao(
          theme,
          'Sugestões de vídeos',
          'Baseado nas publicações da rede',
          Icons.ondemand_video_rounded,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _buildCardVideoDestaque(principal),
        ),
        if (videosSeguindo.isNotEmpty) ...[
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Text(
              'De quem você segue',
              style: TextStyle(
                color: theme.textColor,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          buildCarrosselHorizontal(
            theme,
            videosSeguindo,
            aoTocar: (pub) => abrirVideo(theme, pub, videos),
          ),
        ],
        if (demais.isNotEmpty) ...[
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Text(
              'Mais vídeos na rede',
              style: TextStyle(
                color: theme.textColor,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ...demais.take(10).map(
                (v) => Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: _buildCardVideoDestaque(v),
                ),
              ),
        ],
      ],
    );
  }

  Widget _buildCardVideoDestaque(PublicacaoSocial pub) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => abrirVideo(theme, pub, videos),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CapaMidiaUniversalWidget(
                  theme: theme,
                  publicacao: pub,
                  largura: double.infinity,
                  altura: double.infinity,
                  borderRadius: 12,
                  tamanhoIcone: 48,
                ),
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: theme.backgroundColor.withValues(alpha: 0.72),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: theme.borderColor.withValues(alpha: 0.7),
                    ),
                  ),
                  child: Icon(
                    Icons.play_arrow_rounded,
                    color: theme.textColor,
                    size: 28,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            PlayerUniversalController.obterTitulo(pub),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: theme.textColor,
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${pub.autorNome} · ${pub.totalVisualizacoesUnicas} visualizações',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: theme.secondaryTextColor,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
