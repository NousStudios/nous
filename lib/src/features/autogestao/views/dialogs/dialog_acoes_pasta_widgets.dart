import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/autogestao/models/pasta_social.dart';
import 'package:nous/src/features/autogestao/services/pastas_sociais_service.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/pdv/views/widgets/status_loja/bloco_trabalhadores_status_widget.dart';
import 'package:nous/src/features/timeline/views/dialogs/dialog_criar_story.dart';
import 'package:nous/src/features/timeline/views/dialogs/dialog_enviar_publicacao_chat.dart';
import 'package:nous/src/features/timeline/views/dialogs/dialog_republicar_entidade_opcoes.dart';

/// Diálogos modulares para os 4 ícones e botão Membros da tela de Pasta.
class DialogAcoesPastaHelper {
  DialogAcoesPastaHelper._();

  static Future<void> abrirMembros(
    BuildContext context, {
    required AppTheme theme,
    required PastaSocial pasta,
    required String cpfLogado,
  }) {
    final ehPastaNous = pasta.id == PastasSociaisService.idPastaNous;
    final participa = ehPastaNous || pasta.contemMembro(cpfLogado);
    final auth = context.read<AuthProvider>();

    final membrosFallback = ehPastaNous
        ? const <MembroLoja>[]
        : pasta.membrosCpfs.map((cpf) {
            final u = auth.buscarContaPorCpf(cpf);
            return MembroLoja(
              cpf: cpf,
              nome: u?.nomeExibicao.isNotEmpty == true
                  ? u!.nomeExibicao
                  : (u?.nome ?? 'Cidadão Nous'),
              papel: pasta.ehCriador(cpf)
                  ? PapelMembro.dono
                  : PapelMembro.funcionario,
              desde: pasta.criadaEm,
            );
          }).toList();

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
            maxWidth: 560,
            maxHeight: MediaQuery.sizeOf(dialogCtx).height * 0.90,
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.groups_outlined, color: theme.textColor),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        ehPastaNous
                            ? 'Usuários Nous'
                            : 'Membros de ${pasta.nome}',
                        style: theme.getTextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                      icon: Icon(Icons.close, color: theme.secondaryTextColor),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: SingleChildScrollView(
                    child: BlocoTrabalhadoresStatusWidget(
                      lojaId: ehPastaNous
                          ? PdvProvider.idLojaColetivaNous
                          : pasta.id,
                      membrosFallback: membrosFallback,
                      cpfLogado: cpfLogado,
                      theme: theme,
                      modoListaUsuarios: true,
                      tituloCustomizado: ehPastaNous
                          ? 'Lista de Usuários'
                          : 'Lista de Membros (${membrosFallback.length})',
                    ),
                  ),
                ),
                if (!ehPastaNous) ...[
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () async {
                      await PastasSociaisService.alternarParticipacao(
                        pasta: pasta,
                        cpfUsuario: cpfLogado,
                      );
                      if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          participa ? theme.dangerColor : theme.buttonColor,
                      foregroundColor: participa
                          ? theme.backgroundColor
                          : theme.buttonTextColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: Icon(
                      participa ? Icons.exit_to_app : Icons.group_add_outlined,
                      size: 17,
                    ),
                    label: Text(
                      participa ? 'Sair da Pasta' : 'Entrar na Pasta',
                      style: theme.getTextStyle(
                        fontWeight: FontWeight.bold,
                        color: participa
                            ? theme.backgroundColor
                            : theme.buttonTextColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Future<void> abrirMidias(
    BuildContext context, {
    required AppTheme theme,
    required PastaSocial pasta,
    required bool ehCriador,
  }) {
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
            maxWidth: 500,
            maxHeight: MediaQuery.sizeOf(dialogCtx).height * 0.90,
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.photo_library_outlined, color: theme.textColor),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Fotos e Mídias (${pasta.galeria.length})',
                        style: theme.getTextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                      icon: Icon(Icons.close, color: theme.secondaryTextColor),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: pasta.galeria.isEmpty
                      ? EstadoVazioContainer(
                          theme: theme,
                          mensagem: 'Nenhuma foto ou mídia publicada nesta pasta.',
                        )
                      : GridView.builder(
                          shrinkWrap: true,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                              ),
                          itemCount: pasta.galeria.length,
                          itemBuilder: (_, idx) {
                            final path = pasta.galeria[idx];
                            if (!File(path).existsSync()) {
                              return Container(
                                color: theme.backgroundColor,
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  color: theme.secondaryTextColor,
                                ),
                              );
                            }
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                File(path),
                                fit: BoxFit.cover,
                              ),
                            );
                          },
                        ),
                ),
                if (ehCriador) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final xfile = await ImagePicker().pickImage(
                        source: ImageSource.gallery,
                        imageQuality: 85,
                      );
                      if (xfile == null) return;
                      final salva = await ImagemService.salvarImagemLocal(
                        xfile.path,
                      );
                      if (salva != null) {
                        await PastasSociaisService.adicionarFotoGaleria(
                          pasta: pasta,
                          caminho: salva,
                        );
                        if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.textColor,
                      side: BorderSide(color: theme.borderColor),
                    ),
                    icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                    label: Text(
                      'Adicionar Foto',
                      style: theme.getTextStyle(
                        fontWeight: FontWeight.w600,
                        color: theme.textColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Future<void> abrirComentarios(
    BuildContext context, {
    required AppTheme theme,
    required PastaSocial pasta,
  }) {
    final ctrl = TextEditingController();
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
            maxWidth: 500,
            maxHeight: MediaQuery.sizeOf(dialogCtx).height * 0.90,
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.chat_bubble_outline, color: theme.textColor),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Comentários da Pasta (${pasta.comentarios.length})',
                        style: theme.getTextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                      icon: Icon(Icons.close, color: theme.secondaryTextColor),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: pasta.comentarios.isEmpty
                      ? EstadoVazioContainer(
                          theme: theme,
                          mensagem: 'Nenhum comentário nesta pasta ainda.',
                        )
                      : SingleChildScrollView(
                          child: Column(
                            children: pasta.comentarios.map((c) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: theme.backgroundColor.withValues(
                                      alpha: 0.4,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: theme.borderColor.withValues(
                                        alpha: 0.5,
                                      ),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        c.autorNome.isEmpty
                                            ? 'Cidadão Nous'
                                            : c.autorNome,
                                        style: theme.getTextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.bold,
                                          color: theme.textColor,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        c.texto,
                                        style: theme.getTextStyle(
                                          fontSize: 13,
                                          color: theme.textColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: ctrl,
                        style: theme.getTextStyle(
                          fontSize: 13.5,
                          color: theme.textColor,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Escrever comentário...',
                          hintStyle: theme.getTextStyle(
                            color: theme.secondaryTextColor,
                          ),
                          isDense: true,
                          filled: true,
                          fillColor: theme.backgroundColor.withValues(
                            alpha: 0.45,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: () async {
                        final texto = ctrl.text.trim();
                        if (texto.isEmpty) return;
                        final conta = context.read<AuthProvider>().contaAtual;
                        await PastasSociaisService.registrarComentario(
                          pasta: pasta,
                          autorCpf: conta?.cpf ?? '',
                          autorNome: conta?.nome ?? 'Cidadão Nous',
                          texto: texto,
                        );
                        if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                      },
                      icon: Icon(Icons.send_rounded, color: theme.textColor),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(() => ctrl.dispose());
  }

  static Future<void> abrirCompartilhar(
    BuildContext context, {
    required AppTheme theme,
    required PastaSocial pasta,
  }) {
    final saldoTexto =
        'R\$ ${pasta.saldoPublico.toStringAsFixed(2).replaceAll('.', ',')}';
    final resumo =
        'Pasta Nous: ${pasta.nome} • Saldo público: $saldoTexto\n${pasta.descricao}';

    return showDialog<void>(
      context: context,
      builder: (dialogCtx) => Dialog(
        backgroundColor: theme.cardBackgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Compartilhar Pasta',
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
                    await PastasSociaisService.registrarCompartilhamento(pasta);
                    if (!context.mounted) return;
                    await DialogEnviarPublicacaoChat.mostrar(
                      context,
                      theme: theme,
                      remetente: conta,
                      tituloDialogo: 'Compartilhar Pasta no Chat',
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
                      entidadeTipo: 'pasta',
                      entidadeId: pasta.id,
                      titulo: pasta.nome,
                      subtitulo: 'Saldo público: $saldoTexto',
                      onAntesPublicar: () =>
                          PastasSociaisService.registrarCompartilhamento(pasta),
                    );
                  },
                ),
                ListTile(
                  leading: Icon(
                    Icons.auto_stories_outlined,
                    color: theme.textColor,
                  ),
                  title: Text(
                    'Compartilhar no Story',
                    style: theme.getTextStyle(color: theme.textColor),
                  ),
                  onTap: () async {
                    Navigator.of(dialogCtx).pop();
                    final conta = context.read<AuthProvider>().contaAtual;
                    if (conta == null) return;
                    await PastasSociaisService.registrarCompartilhamento(pasta);
                    if (!context.mounted) return;
                    await DialogCriarStory.mostrar(
                      context,
                      theme: theme,
                      autor: conta,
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
                    await PastasSociaisService.registrarCompartilhamento(pasta);
                    if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Future<void> abrirDenuncia(
    BuildContext context, {
    required AppTheme theme,
    required PastaSocial pasta,
  }) async {
    final motivoCtrl = TextEditingController();
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardBackgroundColor,
        title: Text(
          'Denunciar Pasta',
          style: theme.getTextStyle(
            fontWeight: FontWeight.bold,
            color: theme.dangerColor,
          ),
        ),
        content: TextField(
          controller: motivoCtrl,
          maxLines: 3,
          style: theme.getTextStyle(color: theme.textColor),
          decoration: InputDecoration(
            hintText: 'Descreva a irregularidade encontrada...',
            hintStyle: theme.getTextStyle(color: theme.secondaryTextColor),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancelar',
              style: theme.getTextStyle(color: theme.secondaryTextColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Registrar Denúncia',
              style: theme.getTextStyle(
                color: theme.dangerColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    final motivo = motivoCtrl.text.trim();
    motivoCtrl.dispose();
    if (confirmou != true || motivo.isEmpty || !context.mounted) return;
    final conta = context.read<AuthProvider>().contaAtual;
    await PastasSociaisService.registrarDenuncia(
      pasta: pasta,
      autorCpf: conta?.cpf ?? '',
      autorNome: conta?.nome ?? 'Cidadão Nous',
      motivo: motivo,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Denúncia registrada com transparência na pasta.'),
        ),
      );
    }
  }
}
