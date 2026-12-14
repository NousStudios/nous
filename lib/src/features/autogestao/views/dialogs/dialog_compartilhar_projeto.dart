import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/busca/models/projeto_comunitario.dart';
import 'package:nous/src/features/busca/services/projetos_comunitarios_service.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/timeline/views/dialogs/dialog_enviar_publicacao_chat.dart';
import 'package:nous/src/features/timeline/views/dialogs/dialog_republicar_entidade_opcoes.dart';

/// Diálogo modular estilo Instagram para compartilhar Projetos Comunitários:
/// contatos em lista acima + bolinhas abaixo (Seu Story, Feed, Transmissão e Copiar).
class DialogCompartilharProjetoHelper {
  DialogCompartilharProjetoHelper._();

  static Future<void> abrir(
    BuildContext context, {
    required AppTheme theme,
    required ProjetoComunitario projeto,
  }) async {
    final conta = context.read<AuthProvider>().contaAtual;
    if (conta == null) return;

    final orcamentoTexto =
        'R\$ ${projeto.orcamentoSolicitado.toStringAsFixed(2).replaceAll('.', ',')}';
    final resumo =
        'Projeto Nous (${projeto.categoria}): ${projeto.titulo}\n'
        '${projeto.descricao}\n'
        'Orçamento solicitado: $orcamentoTexto • Votos: +${projeto.totalVotosPositivos} / -${projeto.totalVotosNegativos}';
    final textoStory =
        '🏛️ Projeto na Ágora (${projeto.categoria})\n\n'
        '${projeto.titulo}\n'
        'Orçamento: $orcamentoTexto';

    await DialogEnviarPublicacaoChat.mostrar(
      context,
      theme: theme,
      remetente: conta,
      tituloDialogo: 'Compartilhar Projeto',
      exibirBotaoStory: true,
      textoInicialStory: textoStory,
      textoParaCopiar: resumo,
      onRepublicarFeed: () {
        if (!context.mounted) return;
        DialogRepublicarEntidadeOpcoes.mostrar(
          context,
          theme: theme,
          usuario: conta,
          entidadeTipo: 'projeto',
          entidadeId: projeto.id,
          titulo: projeto.titulo,
          subtitulo:
              'Orçamento: $orcamentoTexto • Votos: +${projeto.totalVotosPositivos} / -${projeto.totalVotosNegativos}',
          onAntesPublicar: () =>
              ProjetosComunitariosService.registrarCompartilhamento(projeto),
        );
      },
      aoEnviarParaDestino: (destino) async {
        await ProjetosComunitariosService.registrarCompartilhamento(projeto);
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
  }
}
