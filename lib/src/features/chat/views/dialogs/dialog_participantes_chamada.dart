import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/chat/models/chamada_sessao.dart';
import 'package:nous/src/features/chat/services/chamada_webrtc_service.dart';

/// Diálogo com a lista de participantes da chamada e controle individual de mute local.
class DialogParticipantesChamada {
  static Future<void> mostrar(
    BuildContext context, {
    required ChamadaSessao sessao,
    required ChamadaWebRtcService service,
  }) async {
    final idsParticipantes = <String>{
      if (sessao.destinatarioId.isNotEmpty) sessao.destinatarioId,
      ...sessao.participantesIds,
      ...service.streamsVideoRemotos.value.map((s) => s.id),
    }.toList();

    await showDialog<void>(
      context: context,
      builder: (ctx) => ValueListenableBuilder<AppTheme>(
        valueListenable: ThemeController.currentTheme,
        builder: (_, theme, _) => ValueListenableBuilder<Set<String>>(
          valueListenable: service.participantesMutadosLocalmente,
          builder: (_, mutados, _) => Dialog(
            backgroundColor: theme.cardBackgroundColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: theme.borderColor),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 420,
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.80,
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Participantes na Chamada',
                      style: theme.getTextStyle(
                        color: theme.textColor,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (idsParticipantes.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Aguardando participantes conectarem...',
                          style: theme.getTextStyle(
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: idsParticipantes.length,
                          itemBuilder: (_, i) {
                            final pid = idsParticipantes[i];
                            final mutado = mutados.contains(pid);
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: theme.backgroundColor,
                                child: Icon(
                                  Icons.person_rounded,
                                  color: theme.secondaryTextColor,
                                ),
                              ),
                              title: Text(
                                pid == sessao.destinatarioId
                                    ? sessao.destinatarioNome
                                    : pid,
                                style: theme.getTextStyle(
                                  color: theme.textColor,
                                ),
                              ),
                              trailing: IconButton(
                                tooltip: mutado
                                    ? 'Desmutar participante para mim'
                                    : 'Mutar participante para mim',
                                icon: Icon(
                                  mutado
                                      ? Icons.volume_off_rounded
                                      : Icons.volume_up_rounded,
                                  color: mutado
                                      ? theme.dangerColor
                                      : theme.buttonColor,
                                ),
                                onPressed: () =>
                                    service.alternarMuteParticipante(pid),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
