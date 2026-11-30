import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:nous/src/features/chat/models/chamada_sessao.dart';
import 'package:nous/src/features/chat/services/chamada_historico_service.dart';
import 'package:nous/src/features/chat/services/chamada_webrtc_service.dart';
import 'package:nous/src/features/chat/views/dialogs/dialog_participantes_chamada.dart';
import 'package:nous/src/features/chat/views/widgets/barra_controles_chamada.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';

class ChamadaAtivaView extends StatefulWidget {
  final ChamadaSessao sessao;

  const ChamadaAtivaView({
    super.key,
    required this.sessao,
  });

  static Future<void> abrir(BuildContext context, ChamadaSessao sessao) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ChamadaAtivaView(sessao: sessao),
      ),
    );
  }

  @override
  State<ChamadaAtivaView> createState() => _ChamadaAtivaViewState();
}

class _ChamadaAtivaViewState extends State<ChamadaAtivaView> {
  final _service = ChamadaWebRtcService.instancia;

  @override
  void initState() {
    super.initState();
    _service.chamadaMinimizada.value = false;

    _service.onChamadaEncerrada = () {
      if (mounted) {
        Navigator.of(context).maybePop();
      }
    };
  }

  @override
  void dispose() {
    if (_service.sessaoAtiva.value != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_service.sessaoAtiva.value != null) {
          _service.chamadaMinimizada.value = true;
        }
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ChamadaSessao?>(
      valueListenable: _service.sessaoAtiva,
      builder: (context, sessao, _) {
        final sessaoAtual = sessao ?? widget.sessao;
        final ehVideo = sessaoAtual.tipo == TipoChamada.video ||
            sessaoAtual.videoHabilitado ||
            sessaoAtual.compartilhandoTela;
        final estaConectada = sessaoAtual.estado == EstadoChamada.conectada;

        return Scaffold(
          backgroundColor: const Color(0xFF0F141C),
          body: SafeArea(
            child: Stack(
              children: [
                // 1. Área Principal (Vídeo/Tela Remoto ou Avatar Central de Voz)
                ValueListenableBuilder<bool>(
                  valueListenable: _service.videoRemotoAtivo,
                  builder: (context, videoRemoto, _) {
                    if ((ehVideo || videoRemoto) && estaConectada) {
                      return Positioned.fill(
                        child: ValueListenableBuilder<
                            List<({String id, RTCVideoRenderer renderer})>>(
                          valueListenable: _service.streamsVideoRemotos,
                          builder: (context, streams, _) {
                            if (streams.length > 1) {
                              return Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  80,
                                  12,
                                  110,
                                ),
                                child: GridView.builder(
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    crossAxisSpacing: 10,
                                    mainAxisSpacing: 10,
                                    childAspectRatio: 16 / 10,
                                  ),
                                  itemCount: streams.length,
                                  itemBuilder: (_, idx) => ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      color: Colors.black,
                                      child: InteractiveViewer(
                                        minScale: 1.0,
                                        maxScale: 4.0,
                                        child: RTCVideoView(
                                          streams[idx].renderer,
                                          mirror: false,
                                          objectFit: RTCVideoViewObjectFit
                                              .RTCVideoViewObjectFitContain,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }

                            return ValueListenableBuilder<bool>(
                              valueListenable: _service.telaRemotaAtiva,
                              builder: (context, telaRemota, _) {
                                final videoView = RTCVideoView(
                                  streams.isNotEmpty
                                      ? streams.first.renderer
                                      : _service.renderizadorRemoto,
                                  mirror: false,
                                  objectFit: telaRemota
                                      ? RTCVideoViewObjectFit
                                          .RTCVideoViewObjectFitContain
                                      : RTCVideoViewObjectFit
                                          .RTCVideoViewObjectFitCover,
                                );
                                if (telaRemota) {
                                  return InteractiveViewer(
                                    minScale: 1.0,
                                    maxScale: 4.0,
                                    child: videoView,
                                  );
                                }
                                return videoView;
                              },
                            );
                          },
                        ),
                      );
                    }
                    return _buildFundoVoz(sessaoAtual, estaConectada);
                  },
                ),

                // 2. PiP do Vídeo Local (Câmera ou Prévia da Tela Transmitida)
                if (sessaoAtual.videoHabilitado ||
                    sessaoAtual.compartilhandoTela)
                  Positioned(
                    top: 20,
                    right: 20,
                    width: 110,
                    height: 160,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.3),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.5),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ValueListenableBuilder<bool>(
                        valueListenable: _service.cameraFrontalAtiva,
                        builder: (context, ehFrontal, _) {
                          return RTCVideoView(
                            _service.renderizadorLocal,
                            mirror: ehFrontal && !sessaoAtual.compartilhandoTela,
                            objectFit: sessaoAtual.compartilhandoTela
                                ? RTCVideoViewObjectFit
                                    .RTCVideoViewObjectFitContain
                                : RTCVideoViewObjectFit
                                    .RTCVideoViewObjectFitCover,
                          );
                        },
                      ),
                    ),
                  ),

                // 3. Barra Superior com Botão Minimizar, Nome e Status/Qualidade
                Positioned(
                  top: 20,
                  left: 12,
                  right: ehVideo ? 140 : 20,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IconButton(
                        tooltip: 'Minimizar Chamada',
                        onPressed: () {
                          _service.chamadaMinimizada.value = true;
                          Navigator.of(context).maybePop();
                        },
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sessaoAtual.destinatarioNome.isNotEmpty
                                  ? sessaoAtual.destinatarioNome
                                  : sessaoAtual.remetenteNome,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                shadows: [
                                  Shadow(color: Colors.black87, blurRadius: 6),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            ValueListenableBuilder<String>(
                              valueListenable: _service.statusConexao,
                              builder: (context, statusRede, _) {
                                final reconectando = statusRede == 'reconectando';
                                return Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: reconectando
                                            ? Colors.orangeAccent
                                            : (estaConectada
                                                ? Colors.greenAccent
                                                : Colors.amberAccent),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (reconectando)
                                      Text(
                                        'Reconectando Wi-Fi...',
                                        style: TextStyle(
                                          color: Colors.orangeAccent
                                              .withValues(alpha: 0.95),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          shadows: const [
                                            Shadow(
                                              color: Colors.black87,
                                              blurRadius: 6,
                                            ),
                                          ],
                                        ),
                                      )
                                    else
                                      ValueListenableBuilder<int>(
                                        valueListenable:
                                            _service.segundosChamada,
                                        builder: (context, segundos, _) {
                                          return Text(
                                            estaConectada
                                                ? ChamadaHistoricoService
                                                    .formatarDuracao(segundos)
                                                : (sessaoAtual.estado ==
                                                        EstadoChamada.chamando
                                                    ? 'Chamando...'
                                                    : 'Conectando na rede local...'),
                                            style: TextStyle(
                                              color: Colors.white
                                                  .withValues(alpha: 0.8),
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                              shadows: const [
                                                Shadow(
                                                  color: Colors.black87,
                                                  blurRadius: 6,
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Participantes e Mute',
                        onPressed: () => DialogParticipantesChamada.mostrar(
                          context,
                          sessao: sessaoAtual,
                          service: _service,
                        ),
                        icon: const Icon(
                          Icons.people_outline_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ],
                  ),
                ),

                // 4. Barra Inferior de Controles da Chamada (Estilo WhatsApp)
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 30,
                  child: BarraControlesChamada(
                    sessao: sessaoAtual,
                    service: _service,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFundoVoz(ChamadaSessao sessao, bool estaConectada) {
    final foto = sessao.destinatarioFoto.isNotEmpty
        ? sessao.destinatarioFoto
        : sessao.remetenteFoto;

    final imageProvider = ImagemService.obterImageProvider(foto);

    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.center,
          radius: 1.2,
          colors: [
            Color(0xFF1E2838),
            Color(0xFF0F141C),
          ],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Avatar Pulsante com anéis de onda
            Stack(
              alignment: Alignment.center,
              children: [
                if (estaConectada)
                  Container(
                    width: 170,
                    height: 170,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.greenAccent.withValues(alpha: 0.2),
                        width: 2,
                      ),
                    ),
                  ),
                Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: estaConectada
                          ? Colors.greenAccent.withValues(alpha: 0.6)
                          : Colors.white24,
                      width: 3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: estaConectada
                            ? Colors.greenAccent.withValues(alpha: 0.25)
                            : Colors.black45,
                        blurRadius: 30,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                  child: CircleAvatar(
                    radius: 65,
                    backgroundColor: const Color(0xFF2A3649),
                    backgroundImage: imageProvider,
                    child: imageProvider == null
                        ? const Icon(
                            Icons.person_rounded,
                            size: 64,
                            color: Colors.white70,
                          )
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              sessao.destinatarioNome.isNotEmpty
                  ? sessao.destinatarioNome
                  : sessao.remetenteNome,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              sessao.tipo == TipoChamada.video
                  ? 'Chamada de Vídeo Nous'
                  : 'Chamada de Voz Nous (Rede Local)',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
