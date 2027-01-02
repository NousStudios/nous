import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/chat/models/chamada_sessao.dart';
import 'package:nous/src/features/chat/services/chamada_webrtc_service.dart';

/// Modelo visual unificado de um participante exibível no palco da chamada.
class ParticipanteVideoPalco {
  final String id;
  final String nome;
  final RTCVideoRenderer renderer;
  final bool ehLocal;
  final bool mirror;
  final bool ehTela;
  final bool mutado;

  const ParticipanteVideoPalco({
    required this.id,
    required this.nome,
    required this.renderer,
    required this.ehLocal,
    required this.mirror,
    required this.ehTela,
    required this.mutado,
  });
}

/// Palco manipulável de vídeo estilo Discord: alterna entre Grade e Foco (Spotlight),
/// permite tocar em qualquer participante para trazê-lo para a tela principal e exibe
/// uma faixa horizontal de miniaturas rápidas no modo Foco.
class PalcoChamadaDiscord extends StatelessWidget {
  final ChamadaSessao sessao;
  final ChamadaWebRtcService service;
  final List<({String id, RTCVideoRenderer renderer})> streamsRemotos;
  final bool telaRemotaAtiva;
  final bool modoGrade;
  final String? idFocado;
  final ValueChanged<String?> onSelecionarFoco;

  const PalcoChamadaDiscord({
    super.key,
    required this.sessao,
    required this.service,
    required this.streamsRemotos,
    required this.telaRemotaAtiva,
    required this.modoGrade,
    required this.idFocado,
    required this.onSelecionarFoco,
  });

  String _nomeParaId(String id, int index) {
    if (id == sessao.destinatarioId && sessao.destinatarioNome.isNotEmpty) {
      return sessao.destinatarioNome;
    }
    if (id == sessao.remetenteId && sessao.remetenteNome.isNotEmpty) {
      return sessao.remetenteNome;
    }
    if (streamsRemotos.length == 1) {
      return sessao.destinatarioNome.isNotEmpty
          ? sessao.destinatarioNome
          : sessao.remetenteNome;
    }
    return 'Participante ${index + 1}';
  }

  List<ParticipanteVideoPalco> _montarParticipantes({
    required bool cameraFrontal,
    required Set<String> mutadosLocais,
  }) {
    final lista = <ParticipanteVideoPalco>[];

    if (streamsRemotos.isNotEmpty) {
      for (var i = 0; i < streamsRemotos.length; i++) {
        final s = streamsRemotos[i];
        final nomeBase = _nomeParaId(s.id, i);
        lista.add(
          ParticipanteVideoPalco(
            id: s.id,
            nome: telaRemotaAtiva && streamsRemotos.length == 1
                ? 'Tela de $nomeBase'
                : nomeBase,
            renderer: s.renderer,
            ehLocal: false,
            mirror: false,
            ehTela: telaRemotaAtiva && streamsRemotos.length == 1,
            mutado: mutadosLocais.contains(s.id),
          ),
        );
      }
    } else {
      final nomeRemoto = sessao.destinatarioNome.isNotEmpty
          ? sessao.destinatarioNome
          : sessao.remetenteNome;
      lista.add(
        ParticipanteVideoPalco(
          id: sessao.destinatarioId.isNotEmpty
              ? sessao.destinatarioId
              : 'remoto_principal',
          nome: telaRemotaAtiva ? 'Tela de $nomeRemoto' : nomeRemoto,
          renderer: service.renderizadorRemoto,
          ehLocal: false,
          mirror: false,
          ehTela: telaRemotaAtiva,
          mutado: mutadosLocais.contains(sessao.destinatarioId),
        ),
      );
    }

    if (sessao.videoHabilitado || sessao.compartilhandoTela) {
      lista.add(
        ParticipanteVideoPalco(
          id: 'local',
          nome: sessao.compartilhandoTela ? 'Você (Tela)' : 'Você',
          renderer: service.renderizadorLocal,
          ehLocal: true,
          mirror: cameraFrontal && !sessao.compartilhandoTela,
          ehTela: sessao.compartilhandoTela,
          mutado: service.microfoneMutado,
        ),
      );
    }

    return lista;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: service.cameraFrontalAtiva,
      builder: (_, cameraFrontal, _) => ValueListenableBuilder<Set<String>>(
        valueListenable: service.participantesMutadosLocalmente,
        builder: (_, mutadosLocais, _) {
          final participantes = _montarParticipantes(
            cameraFrontal: cameraFrontal,
            mutadosLocais: mutadosLocais,
          );

          final usarGrade = modoGrade && participantes.length > 1;
          if (usarGrade) {
            return _buildGrade(participantes);
          }

          return _buildModoFoco(participantes);
        },
      ),
    );
  }

  Widget _buildGrade(List<ParticipanteVideoPalco> participantes) {
    final colunas = participantes.length <= 2
        ? 1
        : (participantes.length <= 4 ? 2 : 3);
    final ratio = colunas == 1 ? 16 / 10 : 16 / 11;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 82, 12, 114),
      child: GridView.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: colunas,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: ratio,
        ),
        itemCount: participantes.length,
        itemBuilder: (_, idx) {
          final p = participantes[idx];
          return _buildTile(
            p,
            selecionado: p.id == idFocado,
            permitirZoom: false,
            onTap: () => onSelecionarFoco(p.id),
          );
        },
      ),
    );
  }

  Widget _buildModoFoco(List<ParticipanteVideoPalco> participantes) {
    final principal = participantes.firstWhere(
      (p) => p.id == idFocado,
      orElse: () => participantes.first,
    );
    final outros =
        participantes.where((p) => p.id != principal.id).toList();
    final mostrarFaixa = outros.length > 1 || (idFocado == 'local' && outros.isNotEmpty);

    return Stack(
      children: [
        Positioned.fill(
          child: _buildTilePrincipal(principal),
        ),
        if (mostrarFaixa)
          Positioned(
            left: 12,
            right: 12,
            bottom: 112,
            height: 86,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: outros.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final item = outros[idx];
                return SizedBox(
                  width: 128,
                  child: _buildTile(
                    item,
                    selecionado: false,
                    permitirZoom: false,
                    compacto: true,
                    onTap: () => onSelecionarFoco(item.id),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildTilePrincipal(ParticipanteVideoPalco p) {
    final video = RTCVideoView(
      p.renderer,
      mirror: p.mirror,
      objectFit: p.ehTela
          ? RTCVideoViewObjectFit.RTCVideoViewObjectFitContain
          : RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        if (p.ehTela)
          InteractiveViewer(
            minScale: 1.0,
            maxScale: 4.0,
            child: video,
          )
        else
          video,
        Positioned(
          left: 16,
          bottom: 118,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.56),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  p.ehTela
                      ? Icons.screen_share_rounded
                      : (p.ehLocal ? Icons.person_pin_rounded : Icons.videocam_rounded),
                  color: p.ehTela ? Colors.greenAccent : Colors.white70,
                  size: 14,
                ),
                const SizedBox(width: 6),
                Text(
                  p.nome.isNotEmpty ? p.nome : 'Participante',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (p.mutado) ...[
                  const SizedBox(width: 6),
                  Icon(
                    Icons.mic_off_rounded,
                    color: ThemeController.currentTheme.value.dangerColor,
                    size: 13,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTile(
    ParticipanteVideoPalco p, {
    required bool selecionado,
    required bool permitirZoom,
    required VoidCallback onTap,
    bool compacto = false,
  }) {
    final video = RTCVideoView(
      p.renderer,
      mirror: p.mirror,
      objectFit: p.ehTela
          ? RTCVideoViewObjectFit.RTCVideoViewObjectFitContain
          : RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
    );

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: const Color(0xFF151C26),
          borderRadius: BorderRadius.circular(compacto ? 12 : 16),
          border: Border.all(
            color: selecionado
                ? const Color(0xFF5865F2)
                : Colors.white.withValues(alpha: 0.18),
            width: selecionado ? 2.4 : 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (permitirZoom)
              InteractiveViewer(minScale: 1.0, maxScale: 4.0, child: video)
            else
              video,
            if (!compacto)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.52),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.open_in_full_rounded,
                    color: Colors.white,
                    size: 13,
                  ),
                ),
              ),
            Positioned(
              left: 6,
              right: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.62),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    if (p.ehTela) ...[
                      const Icon(
                        Icons.screen_share_rounded,
                        color: Colors.greenAccent,
                        size: 12,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: Text(
                        p.nome.isNotEmpty ? p.nome : 'Participante',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: compacto ? 10 : 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (p.mutado)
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
      ),
    );
  }
}
