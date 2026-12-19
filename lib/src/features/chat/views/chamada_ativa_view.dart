import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:nous/src/features/chat/models/chamada_sessao.dart';
import 'package:nous/src/features/chat/services/chamada_historico_service.dart';
import 'package:nous/src/features/chat/services/chamada_webrtc_service.dart';
import 'package:nous/src/features/chat/views/dialogs/dialog_participantes_chamada.dart';
import 'package:nous/src/features/chat/views/widgets/barra_controles_chamada.dart';
import 'package:nous/src/features/chat/views/widgets/chamada/palco_chamada_discord.dart';
import 'package:nous/src/features/chat/views/widgets/chamada/pip_camera_local_arrastavel.dart';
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

  bool _modoGrade = false;
  bool _pipRecolhido = false;
  String? _idParticipanteFocado;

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

  int _contarOnline(
    ChamadaSessao sessao,
    List<({String id, RTCVideoRenderer renderer})> streams,
  ) {
    final idsRemotos = <String>{
      if (sessao.destinatarioId.isNotEmpty) sessao.destinatarioId,
      ...sessao.participantesIds,
      ...streams.map((s) => s.id),
    };
    return 1 + idsRemotos.length;
  }

  void _alternarFoco(String? novoId) {
    setState(() {
      if (novoId == null) {
        _idParticipanteFocado = null;
      } else if (_modoGrade) {
        _idParticipanteFocado = novoId;
        _modoGrade = false;
      } else if (_idParticipanteFocado == novoId && novoId == 'local') {
        _idParticipanteFocado = null;
      } else {
        _idParticipanteFocado = novoId;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ChamadaSessao?>(
      valueListenable: _service.sessaoAtiva,
      builder: (context, sessao, _) {
        final sessaoAtual = sessao ?? widget.sessao;
        final temVideoLocal = sessaoAtual.videoHabilitado ||
            sessaoAtual.compartilhandoTela;
        final ehVideo = sessaoAtual.tipo == TipoChamada.video || temVideoLocal;
        final estaConectada = sessaoAtual.estado == EstadoChamada.conectada;

        return Scaffold(
          backgroundColor: const Color(0xFF0F141C),
          body: SafeArea(
            child: ValueListenableBuilder<bool>(
              valueListenable: _service.videoRemotoAtivo,
              builder: (context, videoRemoto, _) => ValueListenableBuilder<
                  List<({String id, RTCVideoRenderer renderer})>>(
                valueListenable: _service.streamsVideoRemotos,
                builder: (context, streams, _) {
                  final mostrarPalcoVideo =
                      (ehVideo || videoRemoto) && estaConectada;
                  final mostrarPipLocal = temVideoLocal &&
                      (!mostrarPalcoVideo ||
                          (!_modoGrade && _idParticipanteFocado != 'local'));
                  final totalOnline = _contarOnline(sessaoAtual, streams);

                  return Stack(
                    children: [
                      // 1. Área Principal (Palco manipulável estilo Discord ou Fundo de Voz)
                      if (mostrarPalcoVideo)
                        Positioned.fill(
                          child: ValueListenableBuilder<bool>(
                            valueListenable: _service.telaRemotaAtiva,
                            builder: (_, telaRemota, _) => PalcoChamadaDiscord(
                              sessao: sessaoAtual,
                              service: _service,
                              streamsRemotos: streams,
                              telaRemotaAtiva: telaRemota,
                              modoGrade: _modoGrade,
                              idFocado: _idParticipanteFocado,
                              onSelecionarFoco: _alternarFoco,
                            ),
                          ),
                        )
                      else
                        _buildFundoVoz(sessaoAtual, estaConectada),

                      // 2. Mini tela (PiP) local arrastável, redimensionável e recolhível
                      if (mostrarPipLocal)
                        Positioned.fill(
                          child: PipCameraLocalArrastavel(
                            sessao: sessaoAtual,
                            service: _service,
                            recolhido: _pipRecolhido,
                            emFoco: _idParticipanteFocado == 'local',
                            onAlternarRecolhido: () =>
                                setState(() => _pipRecolhido = !_pipRecolhido),
                            onFocarLocal: () => _alternarFoco('local'),
                          ),
                        ),

                      // 3. Barra Superior com Minimizar, Nome, Status, Layout e Badge Online
                      Positioned(
                        top: 14,
                        left: 10,
                        right: 12,
                        child: _buildBarraSuperior(
                          context,
                          sessaoAtual: sessaoAtual,
                          estaConectada: estaConectada,
                          mostrarPalcoVideo: mostrarPalcoVideo,
                          totalOnline: totalOnline,
                        ),
                      ),

                      // 4. Barra Inferior de Controles da Chamada
                      Positioned(
                        left: 20,
                        right: 20,
                        bottom: 28,
                        child: BarraControlesChamada(
                          sessao: sessaoAtual,
                          service: _service,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBarraSuperior(
    BuildContext context, {
    required ChamadaSessao sessaoAtual,
    required bool estaConectada,
    required bool mostrarPalcoVideo,
    required int totalOnline,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF0F141C).withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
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
              size: 28,
            ),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  sessaoAtual.destinatarioNome.isNotEmpty
                      ? sessaoAtual.destinatarioNome
                      : sessaoAtual.remetenteNome,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    shadows: [Shadow(color: Colors.black87, blurRadius: 6)],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                ValueListenableBuilder<String>(
                  valueListenable: _service.statusConexao,
                  builder: (context, statusRede, _) {
                    final reconectando = statusRede == 'reconectando';
                    return Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: reconectando
                                ? Colors.orangeAccent
                                : (estaConectada
                                    ? Colors.greenAccent
                                    : Colors.amberAccent),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (reconectando)
                          Text(
                            'Reconectando...',
                            style: TextStyle(
                              color: Colors.orangeAccent.withValues(alpha: 0.95),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          )
                        else
                          ValueListenableBuilder<int>(
                            valueListenable: _service.segundosChamada,
                            builder: (_, segundos, _) => Text(
                              estaConectada
                                  ? ChamadaHistoricoService.formatarDuracao(
                                      segundos,
                                    )
                                  : (sessaoAtual.estado == EstadoChamada.chamando
                                      ? 'Chamando...'
                                      : 'Conectando...'),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          if (mostrarPalcoVideo)
            IconButton(
              tooltip: _modoGrade
                  ? 'Alternar para Foco (Palco)'
                  : 'Alternar para Grade',
              onPressed: () => setState(() => _modoGrade = !_modoGrade),
              icon: Icon(
                _modoGrade
                    ? Icons.crop_free_rounded
                    : Icons.grid_view_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
          const SizedBox(width: 4),
          // Badge Online estilo Discord com contagem de participantes
          Tooltip(
            message: 'Participantes online e foco',
            child: InkWell(
              onTap: () => DialogParticipantesChamada.mostrar(
                context,
                sessao: sessaoAtual,
                service: _service,
                idFocado: _idParticipanteFocado,
                onSelecionarFoco: _alternarFoco,
              ),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E2838).withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Colors.greenAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Icon(
                      Icons.people_alt_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$totalOnline',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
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
