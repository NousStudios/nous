import 'dart:convert';
import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/chat/controllers/mensageria_controller.dart';
import 'package:nous/src/features/chat/models/conversa_chat.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/chat/views/dialogs/dialog_compartilhar_comanda.dart';
import 'package:nous/src/features/chat/views/widgets/visualizador_imagem_chat_dialog.dart';
import 'package:nous/src/features/chat/views/widgets/visualizador_pdf_chat_dialog.dart';
import 'package:nous/src/features/notificacoes/models/convite_loja.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/views/widgets/comanda_pedido_dialog.dart';

/// Delegado responsável por orquestrar ações de anexar arquivos, câmeras,
/// comandas, backups e modais da Mensageria Nous.
class MensageriaAcoesDelegate {
  static Future<String?> _salvarXFileImagem(
    XFile? xfile,
    String caminhoFoto,
  ) async {
    final salvo = await ImagemService.salvarImagemLocal(caminhoFoto);
    if (salvo != null) return salvo;
    if (xfile == null) return null;
    try {
      final bytes = await xfile.readAsBytes();
      if (bytes.isEmpty) return null;
      final extDetectada = ImagemService.detectarExtensaoPorBytes(bytes);
      if (extDetectada != null) {
        return await ImagemService.salvarBytesImagemLocal(
          bytes,
          extensaoOriginal: extDetectada,
        );
      }
      final extNome = p.extension(xfile.name.isNotEmpty ? xfile.name : caminhoFoto).replaceAll('.', '').toLowerCase();
      return await ImagemService.salvarBytesImagemLocal(
        bytes,
        extensaoOriginal: ImagemService.extensoesImagem.contains(extNome) ? extNome : 'jpg',
      );
    } catch (e) {
      debugPrint('[Mensageria] Fallback readAsBytes falhou: $e');
      return null;
    }
  }

  static Future<void> capturarFotoCamera({
    required BuildContext context,
    required MensageriaController controller,
  }) async {
    final auth = context.read<AuthProvider>();
    try {
      XFile? xfileSelecionado;
      String? caminhoFoto;
      bool falhaImagePicker = false;
      try {
        final picker = ImagePicker();
        final foto = await picker.pickImage(
          source: ImageSource.camera,
          maxWidth: 1080,
          maxHeight: 1080,
          imageQuality: 70,
        );
        if (foto != null) {
          xfileSelecionado = foto;
          caminhoFoto = foto.path;
        } else {
          // Usuário cancelou ou fechou a câmera: retorna imediatamente ao chat
          return;
        }
      } catch (e) {
        falhaImagePicker = true;
        debugPrint(
          '[Mensageria] Falha ao abrir câmera via ImagePicker, tentando fallback: $e',
        );
      }

      // Fallback para openFile do file_selector SOMENTE no Windows/Linux/macOS se o ImagePicker falhou
      if (caminhoFoto == null &&
          falhaImagePicker &&
          (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
        const grupo = XTypeGroup(
          label: 'Câmera / Imagens',
          extensions: ['jpg', 'jpeg', 'png', 'webp'],
        );
        final arquivo = await openFile(acceptedTypeGroups: const [grupo]);
        if (arquivo == null) return;
        xfileSelecionado = arquivo;
        caminhoFoto = arquivo.path;
      }

      if (caminhoFoto == null) return;

      final salvo = await _salvarXFileImagem(xfileSelecionado, caminhoFoto);
      if (salvo == null) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Não foi possível carregar a imagem da câmera.'),
            ),
          );
        }
        return;
      }

      final tamanho = await File(salvo).length();
      await controller.enviarMensagem(
        texto: '',
        tipo: 'imagem',
        caminhoAnexo: salvo,
        nomeAnexo: p.basename(caminhoFoto),
        tamanhoAnexo: tamanho,
        auth: auth,
      );
    } catch (e) {
      debugPrint('[Mensageria] Erro ao capturar foto: $e');
    }
  }

  static bool _ehExtensaoVideo(String caminhoOuNome) {
    final c = caminhoOuNome.toLowerCase();
    return c.endsWith('.mp4') ||
        c.endsWith('.mov') ||
        c.endsWith('.mkv') ||
        c.endsWith('.webm') ||
        c.endsWith('.m4v') ||
        c.endsWith('.3gp');
  }

  static Future<void> anexarFoto({
    required BuildContext context,
    required MensageriaController controller,
  }) async {
    final auth = context.read<AuthProvider>();
    try {
      List<XFile> selecionados = [];
      bool falhaImagePicker = false;
      try {
        final picker = ImagePicker();
        final midias = await picker.pickMultipleMedia(
          maxWidth: 1080,
          maxHeight: 1080,
          imageQuality: 70,
        );
        if (midias.isNotEmpty) {
          selecionados = midias;
        } else {
          // Usuário cancelou ou fechou a galeria: retorna imediatamente ao chat
          return;
        }
      } catch (e) {
        falhaImagePicker = true;
        debugPrint('[Mensageria] Falha ao abrir galeria via ImagePicker: $e');
      }

      // Fallback para openFiles do file_selector SOMENTE no Windows/Linux/macOS se o ImagePicker falhou
      if (selecionados.isEmpty &&
          falhaImagePicker &&
          (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
        const grupo = XTypeGroup(
          label: 'Imagens e Vídeos',
          extensions: [
            'jpg',
            'jpeg',
            'png',
            'webp',
            'gif',
            'bmp',
            'mp4',
            'mov',
            'webm',
            'mkv',
          ],
        );
        final arquivos = await openFiles(acceptedTypeGroups: const [grupo]);
        if (arquivos.isEmpty) return;
        selecionados = arquivos;
      }

      if (selecionados.isEmpty) return;

      for (final xfile in selecionados) {
        final caminhoOrigem = xfile.path;
        final nomeArquivo =
            xfile.name.isNotEmpty ? xfile.name : p.basename(caminhoOrigem);
        final ehVideo = _ehExtensaoVideo(nomeArquivo) ||
            _ehExtensaoVideo(caminhoOrigem);

        if (ehVideo) {
          final salvoVideo = await ImagemService.salvarAnexoLocal(
            caminhoOrigem,
            'anexos_chat',
          );
          if (salvoVideo == null) continue;
          final tamanho = await File(salvoVideo).length();
          await controller.enviarMensagem(
            texto: '',
            tipo: 'video',
            caminhoAnexo: salvoVideo,
            nomeAnexo: nomeArquivo,
            tamanhoAnexo: tamanho,
            auth: auth,
          );
        } else {
          final salvo = await _salvarXFileImagem(xfile, caminhoOrigem);
          if (salvo == null) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Não foi possível anexar esta imagem.'),
                ),
              );
            }
            continue;
          }
          final tamanho = await File(salvo).length();
          await controller.enviarMensagem(
            texto: '',
            tipo: 'imagem',
            caminhoAnexo: salvo,
            nomeAnexo: nomeArquivo,
            tamanhoAnexo: tamanho,
            auth: auth,
          );
        }
      }
    } catch (e) {
      debugPrint('[Mensageria] Erro ao anexar foto/vídeo: $e');
    }
  }

  static Future<void> compartilharContato({
    required BuildContext context,
    required MensageriaController controller,
    required AppTheme theme,
  }) async {
    final contatos = controller.todosContatosDisponiveis
        .where((c) => !c.ehLoja && !c.ehGrupo)
        .toList();

    if (contatos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: theme.cardBackgroundColor,
          content: Text(
            'Nenhum contato disponível para compartilhar.',
            style: theme.getTextStyle(color: theme.textColor),
          ),
        ),
      );
      return;
    }

    final selecionado = await showDialog<ConversaChat>(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: theme.cardBackgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: theme.borderColor),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 380,
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.78,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Compartilhar Contato',
                    style: theme.getTextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: ListView.separated(
                      itemCount: contatos.length,
                      separatorBuilder: (context, index) => Divider(
                        color: theme.borderColor.withValues(alpha: 0.3),
                      ),
                      itemBuilder: (_, idx) {
                        final c = contatos[idx];
                        return ListTile(
                          title: Text(
                            c.titulo,
                            style: theme.getTextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                          subtitle: Text(
                            c.subtitulo,
                            style: theme.getTextStyle(
                              fontSize: 11,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                          onTap: () => Navigator.pop(ctx, c),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        'Cancelar',
                        style: theme.getTextStyle(
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (selecionado != null && context.mounted) {
      final auth = context.read<AuthProvider>();
      final textoCartao =
          '👤 Contato Nous: ${selecionado.titulo} (${selecionado.subtitulo.isNotEmpty ? selecionado.subtitulo : "@usuario"})';
      await controller.enviarMensagem(
        texto: textoCartao,
        tipo: 'texto',
        auth: auth,
      );
    }
  }

  static Future<void> anexarArquivo({
    required BuildContext context,
    required MensageriaController controller,
  }) async {
    final auth = context.read<AuthProvider>();
    try {
      const grupo = XTypeGroup(
        label: 'Documentos e Arquivos',
        extensions: ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'txt', 'zip', 'csv'],
      );
      final arquivo = await openFile(acceptedTypeGroups: const [grupo]);
      if (arquivo == null) return;

      final salvo = await ChatService.salvarArquivoAnexo(arquivo.path);
      if (salvo == null) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Não foi possível anexar este arquivo.'),
            ),
          );
        }
        return;
      }

      final tamanho = await File(salvo).length();
      await controller.enviarMensagem(
        texto: '',
        tipo: 'arquivo',
        caminhoAnexo: salvo,
        nomeAnexo: p.basename(arquivo.path),
        tamanhoAnexo: tamanho,
        auth: auth,
      );
    } catch (e) {
      debugPrint('[Mensageria] Erro ao anexar arquivo: $e');
    }
  }

  static void abrirDialogCompartilharComanda({
    required BuildContext context,
    required AppTheme theme,
    required MensageriaController controller,
    required bool modoLoja,
    required String? lojaId,
  }) {
    final pdv = context.read<PdvProvider>();
    List<PedidoLoja> pedidos = [];

    if (modoLoja && lojaId != null) {
      final loja = pdv.buscarPorId(lojaId);
      if (loja != null) {
        pedidos = List<PedidoLoja>.from(loja.pedidosLoja);
      }
    } else {
      final todasLojas = [...pdv.lojasQueAdministro, ...pdv.lojasQueParticipo];
      for (final l in todasLojas) {
        pedidos.addAll(l.pedidosLoja);
      }
    }

    pedidos.sort((a, b) => b.dataHora.compareTo(a.dataHora));

    DialogCompartilharComanda.mostrar(
      context,
      theme: theme,
      pedidos: pedidos,
      onCompartilhar: (p) {
        final numStr = p.numero.toString().padLeft(4, '0');
        final auth = context.read<AuthProvider>();
        controller.enviarMensagem(
          texto: 'Pedido #$numStr • R\$ ${p.valor.toStringAsFixed(2)}',
          tipo: 'comanda',
          pedidoId: p.id,
          dadosPedidoJson: jsonEncode(p.toJson()),
          auth: auth,
        );
      },
    );
  }

  static void abrirComandaDoChat({
    required BuildContext context,
    required MensagemChat msg,
    required String? lojaId,
  }) {
    final pdv = context.read<PdvProvider>();
    PedidoLoja? pedidoEfetivo;
    String lojaIdEfetiva = lojaId ?? '';

    if (msg.dadosPedidoJson.isNotEmpty) {
      try {
        final mapa = jsonDecode(msg.dadosPedidoJson) as Map<String, dynamic>;
        pedidoEfetivo = PedidoLoja.fromJson(mapa);
        if (lojaIdEfetiva.isEmpty && pedidoEfetivo.lojaId.isNotEmpty) {
          lojaIdEfetiva = pedidoEfetivo.lojaId;
        }
      } catch (_) {}
    }

    if (lojaIdEfetiva.isEmpty &&
        msg.conversaId.startsWith('loja_') &&
        msg.conversaId.contains('_usuario_')) {
      lojaIdEfetiva = msg.conversaId.substring(
        'loja_'.length,
        msg.conversaId.indexOf('_usuario_'),
      );
    }

    if (msg.pedidoId.isNotEmpty) {
      final lojaAlvo = lojaIdEfetiva.isNotEmpty ? pdv.buscarPorId(lojaIdEfetiva) : null;
      if (lojaAlvo != null) {
        final achado = lojaAlvo.pedidosLoja
            .where((p) => p.id == msg.pedidoId)
            .firstOrNull;
        if (achado != null) {
          pedidoEfetivo = achado;
          lojaIdEfetiva = lojaAlvo.id;
        }
      } else {
        for (final l in pdv.lojas) {
          final achado = l.pedidosLoja
              .where((p) => p.id == msg.pedidoId)
              .firstOrNull;
          if (achado != null) {
            pedidoEfetivo = achado;
            lojaIdEfetiva = l.id;
            break;
          }
        }
      }
    }

    if (pedidoEfetivo != null) {
      ComandaPedidoDialog.mostrar(
        context,
        lojaId: lojaIdEfetiva,
        pedido: pedidoEfetivo,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dados da comanda não disponíveis.')),
      );
    }
  }

  static Future<void> abrirArquivo(
    BuildContext context,
    String caminho, {
    AppTheme? theme,
    String nomeArquivo = '',
  }) async {
    try {
      final resolvido =
          ImagemService.resolverCaminhoExistente(caminho) ?? caminho;
      final f = File(resolvido);
      if (!f.existsSync()) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Arquivo não encontrado no disco local.'),
            ),
          );
        }
        return;
      }

      if (resolvido.toLowerCase().endsWith('.pdf') ||
          nomeArquivo.toLowerCase().endsWith('.pdf')) {
        if (!context.mounted) return;
        final temaEfetivo = theme ?? ThemeController.currentTheme.value;
        await VisualizadorPdfChatDialog.abrir(
          context,
          caminho: resolvido,
          theme: temaEfetivo,
          nomeArquivo: nomeArquivo,
          tamanhoBytes: f.lengthSync(),
        );
        return;
      }
      if (Platform.isWindows) {
        await Process.run('explorer', [f.path]);
      } else if (Platform.isLinux) {
        await Process.run('xdg-open', [f.path]);
      } else if (Platform.isMacOS) {
        await Process.run('open', [f.path]);
      } else if (Platform.isAndroid || Platform.isIOS) {
        await launchUrl(
          Uri.file(f.path),
          mode: LaunchMode.externalApplication,
        );
      }
    } catch (e) {
      debugPrint('[Mensageria] Erro ao abrir arquivo: $e');
    }
  }

  static void visualizarFotoAmpliada({
    required BuildContext context,
    required AppTheme theme,
    required String caminho,
    List<String>? galeriaCaminhos,
  }) {
    VisualizadorImagemChatDialog.abrir(
      context,
      caminho: caminho,
      galeriaCaminhos: galeriaCaminhos,
      theme: theme,
    );
  }

  static Future<void> exportarBackupConversa(
    BuildContext context,
    ConversaChat conversa,
  ) async {
    try {
      final mapa = {
        'conversa': conversa.toJson(),
        'mensagens': conversa.mensagens.map((m) => m.toJson()).toList(),
        'exportadoEm': DateTime.now().toIso8601String(),
      };
      final textoJson = const JsonEncoder.withIndent('  ').convert(mapa);
      const grupo = XTypeGroup(
        label: 'Backup Conversa JSON',
        extensions: ['json'],
      );
      final local = await getSaveLocation(
        suggestedName: 'chat_backup_${conversa.id}.json',
        acceptedTypeGroups: const [grupo],
      );
      if (local == null) return;

      final arquivo = File(local.path);
      await arquivo.writeAsString(textoJson);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup da conversa salvo em: ${local.path}')),
        );
      }
    } catch (e) {
      debugPrint('[Mensageria] Erro ao exportar backup da conversa: $e');
    }
  }

  static void solicitarExclusaoConversa({
    required BuildContext context,
    required MensageriaController controller,
    required ConversaChat conversa,
    required String? lojaId,
  }) {
    solicitarExclusaoConversasEmLote(
      context: context,
      controller: controller,
      conversas: [conversa],
      lojaId: lojaId,
    );
  }

  static void solicitarExclusaoConversasEmLote({
    required BuildContext context,
    required MensageriaController controller,
    required List<ConversaChat> conversas,
    required String? lojaId,
  }) {
    if (conversas.isEmpty) return;
    final auth = context.read<AuthProvider>();
    final notif = context.read<NotificacoesProvider>();
    final pdv = context.read<PdvProvider>();
    final contaLogada = auth.contaAtual;
    final meuCpf = ChatService.normalizarCpf(contaLogada?.cpf ?? '');
    final agoraMs = DateTime.now().millisecondsSinceEpoch;

    final idsExcluir = <String>[];
    for (var i = 0; i < conversas.length; i++) {
      final conversa = conversas[i];
      idsExcluir.add(conversa.id);
      if (!conversa.ehGrupo && !conversa.ehLoja) {
        final cpfDest = ChatService.normalizarCpf(conversa.identificador);
        if (cpfDest.length == 11 && cpfDest != meuCpf) {
          final convite = ConviteLoja(
            id: 'exc_conv_${agoraMs}_${i}_${conversa.id.hashCode.abs()}',
            lojaId: conversa.id,
            nomeLoja: conversa.titulo,
            cpfConvidante: contaLogada?.cpf ?? '',
            nomeConvidante: contaLogada?.nomeExibicao ?? 'Usuário',
            cpfConvidado: cpfDest,
            papel: PapelMembro.funcionario,
            dataHora: DateTime.now(),
            tipo: TipoNotificacao.solicitacaoExclusaoConversa,
          );
          notif.enviarConvite(convite);
        }
      }
    }

    final idsSet = idsExcluir.toSet();
    ChatService.excluirConversasLocalEmLote(
      idsExcluir,
      cpfExcluiu: contaLogada?.cpf,
    ).then((_) {
      if (context.mounted) {
        final selecionadaId = controller.conversaSelecionada?.id;
        if (selecionadaId != null && idsSet.contains(selecionadaId)) {
          controller.selecionarConversa(null);
        }
        controller.recarregarConversas(
          auth: auth,
          pdv: pdv,
          manterSelecionada: false,
        );
        final msg = idsExcluir.length == 1
            ? 'Conversa excluída do seu lado.'
            : '${idsExcluir.length} conversas excluídas do seu lado.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
    });
  }

  static void solicitarSaidaDoGrupo({
    required BuildContext context,
    required MensageriaController controller,
    required ConversaChat conversa,
  }) {
    final auth = context.read<AuthProvider>();
    final contaLogada = auth.contaAtual;
    final meuCpf = ChatService.normalizarCpf(contaLogada?.cpf ?? '');
    final meuNome = contaLogada?.nomeExibicao ?? 'Usuário';

    final msgSaida = MensagemChat(
      id: 'msg_saida_${DateTime.now().millisecondsSinceEpoch}_${gerarIdUnico()}',
      conversaId: conversa.id,
      remetenteId: 'sistema',
      remetenteNome: 'Sistema',
      destinatarioId: 'todos',
      texto: '$meuNome saiu do grupo',
      dataHora: DateTime.now(),
      statusEnvio: 'entregue',
      entregue: true,
    );
    ChatService.salvarMensagem(msgSaida);
    ChatService.despacharMensagemParaRede(msgSaida);

    final novosParticipantes = List<String>.from(conversa.participantesIds);
    novosParticipantes.removeWhere(
      (p) => ChatService.normalizarCpf(p) == meuCpf,
    );

    final grupoAtualizado = conversa.copyWith(
      participantesIds: novosParticipantes,
      ultimaMensagem: '$meuNome saiu do grupo',
      dataHoraUltimaMensagem: DateTime.now(),
    );
    ChatService.despacharConversaAtualizada(grupoAtualizado);
    ChatService.excluirConversaLocal(conversa.id, originadoDaRede: true).then((_) {
      if (context.mounted) {
        if (controller.conversaSelecionada?.id == conversa.id) {
          controller.selecionarConversa(null);
        }
        final pdv = context.read<PdvProvider>();
        controller.recarregarConversas(
          auth: auth,
          pdv: pdv,
          manterSelecionada: false,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Você saiu do grupo "${conversa.titulo}".')),
        );
      }
    });
  }

  static Future<String?> selecionarFotoGrupo() async {
    try {
      const grupo = XTypeGroup(
        label: 'Imagens',
        extensions: ['jpg', 'jpeg', 'png', 'webp'],
      );
      final arquivo = await openFile(acceptedTypeGroups: const [grupo]);
      if (arquivo == null) return null;
      return await ImagemService.salvarImagemLocal(arquivo.path);
    } catch (e) {
      debugPrint('[Mensageria] Erro ao selecionar foto do grupo: $e');
      return null;
    }
  }

  static Future<void> encaminharMensagem({
    required MensagemChat msgOriginal,
    required ConversaChat destino,
    required AuthProvider auth,
    required bool modoLoja,
    String? lojaId,
    String? nomeLoja,
    String? logoLoja,
    String? usuarioCpf,
    String? usuarioNome,
  }) async {
    final conta = auth.contaAtual;
    final cpfLimpo = ChatService.normalizarCpf(usuarioCpf ?? conta?.cpf ?? '');
    final lidLimpo = (lojaId ?? '').startsWith('loja_')
        ? (lojaId ?? '').substring(5)
        : (lojaId ?? '');
    final remetenteId = modoLoja
        ? (lidLimpo.isNotEmpty ? 'loja_$lidLimpo' : 'loja')
        : (cpfLimpo.isNotEmpty ? cpfLimpo : 'usuario');
    final remetenteNome = modoLoja
        ? (nomeLoja ?? 'Loja')
        : (usuarioNome ?? conta?.nomeExibicao ?? 'Usuário');
    final remetenteFoto = modoLoja
        ? (logoLoja ?? '')
        : (conta?.fotoExibicao ?? auth.buscarFotoPorCpf(conta?.cpf ?? ''));

    final destinoGarantido = await ChatService.obterOuCriarConversa(
      id: destino.id,
      titulo: destino.titulo,
      subtitulo: destino.subtitulo,
      foto: destino.foto,
      identificador: destino.identificador,
      ehLoja: destino.ehLoja,
      ehGrupo: destino.ehGrupo,
      lojaId: destino.lojaId ?? (modoLoja ? lidLimpo : null),
      cpfUsuario: cpfLimpo.isNotEmpty ? cpfLimpo : null,
      participantesIds: destino.participantesIds,
    );

    final agora = RelogioRedeService.agora();
    final encaminhada = MensagemChat(
      id: 'msg_${agora.millisecondsSinceEpoch}_${msgOriginal.id.hashCode.abs()}',
      conversaId: destinoGarantido.id,
      remetenteId: remetenteId,
      remetenteNome: remetenteNome,
      remetenteFoto: remetenteFoto,
      destinatarioId: destinoGarantido.identificador.isNotEmpty
          ? destinoGarantido.identificador
          : destinoGarantido.id,
      texto: msgOriginal.texto,
      dataHora: agora,
      enviadaPorMim: true,
      lida: true,
      tipo: msgOriginal.tipo,
      caminhoAnexo: msgOriginal.caminhoAnexo,
      nomeAnexo: msgOriginal.nomeAnexo,
      tamanhoAnexo: msgOriginal.tamanhoAnexo,
      pedidoId: msgOriginal.pedidoId,
      dadosPedidoJson: msgOriginal.dadosPedidoJson,
      statusEnvio: 'enviada',
    );

    await ChatService.enviarMensagemInstantanea(encaminhada);
  }
}
