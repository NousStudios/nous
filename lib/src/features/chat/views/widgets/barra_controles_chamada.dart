import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/contrast_helper.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/chat/models/chamada_sessao.dart';
import 'package:nous/src/features/chat/services/chamada_tela_helper.dart';
import 'package:nous/src/features/chat/services/chamada_webrtc_service.dart';
import 'package:nous/src/features/chat/views/dialogs/dialog_selecionar_fonte_tela.dart';

/// Barra inferior de controles da chamada ativa (microfone, viva-voz, câmera, tela e encerrar).
class BarraControlesChamada extends StatefulWidget {
  final ChamadaSessao sessao;
  final ChamadaWebRtcService service;

  const BarraControlesChamada({
    super.key,
    required this.sessao,
    required this.service,
  });

  @override
  State<BarraControlesChamada> createState() => _BarraControlesChamadaState();
}

class _BarraControlesChamadaState extends State<BarraControlesChamada> {
  ChamadaWebRtcService get _service => widget.service;

  @override
  Widget build(BuildContext context) {
    final theme = ThemeController.currentTheme.value;
    final sessao = widget.sessao;
    final cameraAtiva = sessao.videoHabilitado &&
        !sessao.compartilhandoTela &&
        !_service.cameraDesativada;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E2838).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.15),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _botaoAcao(
            icone: _service.microfoneMutado
                ? Icons.mic_off_rounded
                : Icons.mic_rounded,
            ativo: !_service.microfoneMutado,
            corAtiva: Colors.white24,
            corIcone:
                _service.microfoneMutado ? theme.dangerColor : Colors.white,
            tooltip: _service.microfoneMutado ? 'Desmutar' : 'Silenciar',
            onTap: () {
              setState(() {
                _service.alternarMicrofone();
              });
            },
          ),
          _botaoAcao(
            icone: _service.vivaVozAtivo
                ? Icons.volume_up_rounded
                : Icons.volume_down_rounded,
            ativo: _service.vivaVozAtivo,
            corAtiva: Colors.white24,
            corIcone: Colors.white,
            tooltip: 'Viva-Voz',
            onTap: () {
              setState(() {
                _service.alternarVivaVoz();
              });
            },
          ),
          _botaoAcao(
            icone: (_service.cameraDesativada ||
                    !sessao.videoHabilitado ||
                    sessao.compartilhandoTela)
                ? Icons.videocam_off_rounded
                : Icons.videocam_rounded,
            ativo: cameraAtiva,
            corAtiva: Colors.white24,
            corIcone: cameraAtiva ? Colors.white : Colors.white70,
            tooltip: cameraAtiva ? 'Desligar Vídeo' : 'Mudar para Vídeo',
            onTap: () async {
              await _service.alternarCamera();
              if (mounted) setState(() {});
            },
          ),
          _botaoAcao(
            icone: sessao.compartilhandoTela
                ? Icons.stop_screen_share_rounded
                : Icons.screen_share_rounded,
            ativo: sessao.compartilhandoTela,
            corAtiva: const Color(0xFF2E7D32),
            corIcone: Colors.white,
            tooltip: sessao.compartilhandoTela
                ? 'Parar Transmissão de Tela'
                : 'Transmitir Tela',
            onTap: () async {
              final estavaCompartilhando = sessao.compartilhandoTela;
              String? sourceId;
              if (!estavaCompartilhando) {
                final fontes = await ChamadaTelaHelper.listarFontesDesktop();
                if (fontes.length > 1 && context.mounted) {
                  sourceId = await DialogSelecionarFonteTela.mostrar(
                    context,
                    fontes: fontes,
                  );
                  if (sourceId == null) return;
                }
              }
              final ativo = await _service.alternarCompartilhamentoTela(
                sourceId: sourceId,
              );
              if (!context.mounted) return;
              if (!estavaCompartilhando && !ativo) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Não foi possível iniciar o compartilhamento de tela.',
                    ),
                  ),
                );
              }
              if (mounted) setState(() {});
            },
          ),
          if (sessao.videoHabilitado &&
              !_service.cameraDesativada &&
              !sessao.compartilhandoTela)
            _botaoAcao(
              icone: Icons.cameraswitch_rounded,
              ativo: true,
              corAtiva: Colors.white24,
              corIcone: Colors.white,
              tooltip: 'Inverter Câmera',
              onTap: () {
                _service.alternarCameraFrontalTraseira();
              },
            ),
          InkWell(
            onTap: () async {
              await _service.encerrarChamada(notificarRede: true);
              if (context.mounted) {
                Navigator.of(context).maybePop();
              }
            },
            borderRadius: BorderRadius.circular(30),
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: theme.dangerColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: theme.dangerColor,
                    blurRadius: 16,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Icon(
                Icons.call_end_rounded,
                color: getReadableTextColor(theme.dangerColor),
                size: 28,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _botaoAcao({
    required IconData icone,
    required bool ativo,
    required Color corAtiva,
    required Color corIcone,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: ativo ? corAtiva : Colors.white10,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icone,
            color: corIcone,
            size: 22,
          ),
        ),
      ),
    );
  }
}
