import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/timeline/views/dialogs/dialog_enviar_publicacao_chat.dart';
import 'package:nous/src/features/timeline/views/dialogs/dialog_republicar_entidade_opcoes.dart';

/// Diálogo modular de compartilhamento de um Projeto Comunitário:
/// Enviar no Chat, Republicar no Feed (Republicações) ou Copiar Resumo.
class DialogCompartilharProjetoHelper {
  DialogCompartilharProjetoHelper._();

  static Future<void> abrir(
    BuildContext context, {
    required AppTheme theme,
    required ProjetoComunitario projeto,
  }) {
    final orcamentoTexto =
        'R\$ ${projeto.orcamentoSolicitado.toStringAsFixed(2).replaceAll('.', ',')}';
    final resumo =
        'Projeto Nous: ${projeto.titulo}\n${projeto.descricao}\nOrçamento solicitado: $orcamentoTexto | Votos: +${projeto.totalVotosPositivos} / -${projeto.totalVotosNegativos}';

    return showDialog<void>(
      context: context,
      builder: (dialogCtx) => Dialog(
        backgroundColor: theme.cardBackgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 420,
            maxHeight: MediaQuery.sizeOf(dialogCtx).height * 0.90,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Compartilhar Projeto',
                  style: theme.getTextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: Icon(Icons.chat_outlined, color: theme.textColor),
                  title: Text(
                    'Enviar no Chat',
                    style: theme.getTextStyle(color: theme.textColor),
                  ),
                  onTap: () async {
                    Navigator.of(dialogCtx).pop();
                    final conta = context.read<AuthProvider>().contaAtual;
                    if (conta == null) return;
                    await ProjetosComunitariosService
                        .registrarCompartilhamento(projeto);
                    if (!context.mounted) return;
                    await DialogEnviarPublicacaoChat.mostrar(
                      context,
                      theme: theme,
                      remetente: conta,
                      tituloDialogo: 'Compartilhar Projeto no Chat',
                      exibirBotaoStory: false,
                      aoEnviarParaDestino: (destino) async {
                        final msg = MensagemChat(
                          id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
                          conversaId: destino.conversaId,
                          remetenteId: conta.cpf,
                          remetenteNome: conta.nomeExibicao,
                          remetenteFoto: conta.fotoExibicao,
                          destinatarioId: destino.destinatarioId,
                          texto: resumo,
                          tipo: 'texto',
                          dataHora: DateTime.now(),
                          enviadaPorMim: true,
                          lida: true,
                        );
                        await ChatService.enviarMensagemInstantanea(msg);
                      },
                    );
                  },
                ),
                ListTile(
                  leading: Icon(Icons.repeat_rounded, color: theme.textColor),
                  title: Text(
                    'Republicar no Feed',
                    style: theme.getTextStyle(color: theme.textColor),
                  ),
                  onTap: () async {
                    Navigator.of(dialogCtx).pop();
                    final conta = context.read<AuthProvider>().contaAtual;
                    if (conta == null || !context.mounted) return;
                    await DialogRepublicarEntidadeOpcoes.mostrar(
                      context,
                      theme: theme,
                      usuario: conta,
                      entidadeTipo: 'projeto',
                      entidadeId: projeto.id,
                      titulo: projeto.titulo,
                      subtitulo:
                          'Orçamento: $orcamentoTexto • Votos: +${projeto.totalVotosPositivos} / -${projeto.totalVotosNegativos}',
                      onAntesPublicar: () => ProjetosComunitariosService
                          .registrarCompartilhamento(projeto),
                    );
                  },
                ),
                ListTile(
                  leading: Icon(Icons.copy_outlined, color: theme.textColor),
                  title: Text(
                    'Copiar Resumo',
                    style: theme.getTextStyle(color: theme.textColor),
                  ),
                  onTap: () async {
                    await Clipboard.setData(ClipboardData(text: resumo));
                    await ProjetosComunitariosService
                        .registrarCompartilhamento(projeto);
                    if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Resumo do projeto copiado para compartilhar.',
                          ),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
