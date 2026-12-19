import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/chat/models/chamada_sessao.dart';
import 'package:nous/src/features/chat/services/chamada_webrtc_service.dart';

/// Diálogo com a lista de participantes online na chamada, troca rápida de foco
/// para o palco principal e controle individual de mute local (estilo Discord).
class DialogParticipantesChamada {
  static String _nomeAmigavel(
    String pid,
    ChamadaSessao sessao,
    int indice,
    int total,
  ) {
    if (pid == sessao.destinatarioId && sessao.destinatarioNome.isNotEmpty) {
      return sessao.destinatarioNome;
    }
    if (pid == sessao.remetenteId && sessao.remetenteNome.isNotEmpty) {
      return sessao.remetenteNome;
    }
    if (total == 1) {
      return sessao.destinatarioNome.isNotEmpty
          ? sessao.destinatarioNome
          : (sessao.remetenteNome.isNotEmpty
              ? sessao.remetenteNome
              : 'Participante');
    }
    return 'Participante ${indice + 1}';
  }

  static Future<void> mostrar(
    BuildContext context, {
    required ChamadaSessao sessao,
    required ChamadaWebRtcService service,
    String? idFocado,
    ValueChanged<String?>? onSelecionarFoco,
  }) async {
    final idsRemotos = <String>{
      if (sessao.destinatarioId.isNotEmpty) sessao.destinatarioId,
      ...sessao.participantesIds,
      ...service.streamsVideoRemotos.value.map((s) => s.id),
    }.toList();
    final totalOnline = 1 + idsRemotos.length;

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
                maxWidth: 440,
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.80,
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: theme.buttonColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Na chamada agora ($totalOnline)',
                            style: theme.getTextStyle(
                              color: theme.textColor,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Fechar',
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: Icon(
                            Icons.close_rounded,
                            color: theme.secondaryTextColor,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          _buildItemLocal(
                            ctx,
                            theme: theme,
                            sessao: sessao,
                            service: service,
                            emFoco: idFocado == 'local',
                            onFocar: onSelecionarFoco == null
                                ? null
                                : () {
                                    onSelecionarFoco('local');
                                    Navigator.of(ctx).pop();
                                  },
                          ),
                          if (idsRemotos.isEmpty)
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                'Aguardando outros participantes conectarem...',
                                style: theme.getTextStyle(
                                  color: theme.secondaryTextColor,
                                  fontSize: 13,
                                ),
                              ),
                            )
                          else
                            ...List.generate(idsRemotos.length, (i) {
                              final pid = idsRemotos[i];
                              final mutado = mutados.contains(pid);
                              final nome = _nomeAmigavel(
                                pid,
                                sessao,
                                i,
                                idsRemotos.length,
                              );
                              final emFoco = idFocado == pid ||
                                  (idFocado == null && i == 0);
                              final temVideo = service.streamsVideoRemotos.value
                                      .any((s) => s.id == pid) ||
                                  service.videoRemotoAtivo.value;

                              return ListTile(
                                contentPadding:
                                    const EdgeInsets.symmetric(horizontal: 6),
                                leading: Stack(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor: theme.backgroundColor,
                                      child: Icon(
                                        Icons.person_rounded,
                                        color: theme.secondaryTextColor,
                                      ),
                                    ),
                                    Positioned(
                                      right: 0,
                                      bottom: 0,
                                      child: Container(
                                        width: 11,
                                        height: 11,
                                        decoration: BoxDecoration(
                                          color: theme.buttonColor,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: theme.cardBackgroundColor,
                                            width: 1.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                title: Text(
                                  nome,
                                  style: theme.getTextStyle(
                                    color: theme.textColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  temVideo
                                      ? 'Online • Vídeo ativo'
                                      : 'Online • Apenas áudio',
                                  style: theme.getTextStyle(
                                    color: theme.secondaryTextColor,
                                    fontSize: 12,
                                  ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (onSelecionarFoco != null)
                                      IconButton(
                                        tooltip: emFoco
                                            ? 'Em destaque na tela'
                                            : 'Ver na tela principal',
                                        icon: Icon(
                                          emFoco
                                              ? Icons.push_pin_rounded
                                              : Icons.open_in_full_rounded,
                                          color: emFoco
                                              ? theme.buttonColor
                                              : theme.secondaryTextColor,
                                          size: 20,
                                        ),
                                        onPressed: () {
                                          onSelecionarFoco(pid);
                                          Navigator.of(ctx).pop();
                                        },
                                      ),
                                    IconButton(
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
                                  ],
                                ),
                              );
                            }),
                        ],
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

  static Widget _buildItemLocal(
    BuildContext context, {
    required AppTheme theme,
    required ChamadaSessao sessao,
    required ChamadaWebRtcService service,
    required bool emFoco,
    required VoidCallback? onFocar,
  }) {
    final statusLocal = [
      service.microfoneMutado ? 'Mic mutado' : 'Mic ativo',
      if (sessao.compartilhandoTela)
        'Transmitindo tela'
      else if (sessao.videoHabilitado && !service.cameraDesativada)
        'Câmera ligada'
      else
        'Câmera desligada',
    ].join(' • ');

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.borderColor.withValues(alpha: 0.5),
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 10),
        leading: CircleAvatar(
          backgroundColor: theme.buttonColor.withValues(alpha: 0.18),
          child: Icon(
            Icons.person_pin_rounded,
            color: theme.buttonColor,
          ),
        ),
        title: Text(
          'Você',
          style: theme.getTextStyle(
            color: theme.textColor,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          statusLocal,
          style: theme.getTextStyle(
            color: theme.secondaryTextColor,
            fontSize: 12,
          ),
        ),
        trailing: onFocar == null
            ? null
            : IconButton(
                tooltip: emFoco
                    ? 'Você está em destaque'
                    : 'Ver minha câmera em destaque',
                icon: Icon(
                  emFoco ? Icons.push_pin_rounded : Icons.open_in_full_rounded,
                  color: emFoco ? theme.buttonColor : theme.secondaryTextColor,
                  size: 20,
                ),
                onPressed: onFocar,
              ),
      ),
    );
  }
}
