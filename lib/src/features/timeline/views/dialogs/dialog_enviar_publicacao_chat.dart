import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/chat/models/conversa_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/timeline/controllers/player_universal_controller.dart';
import 'package:nous/src/features/timeline/models/publicacao_social.dart';
import 'package:nous/src/features/timeline/services/timeline_service.dart';
import 'package:nous/src/features/timeline/views/widgets/editor_story_view.dart';

/// Destino selecionado na lista de contatos/grupos do diálogo de envio no chat.
class DestinoEnvioChat {
  final String conversaId;
  final String destinatarioId;
  final String nome;
  final String subtitulo;
  final String foto;
  final bool ehGrupo;

  const DestinoEnvioChat({
    required this.conversaId,
    required this.destinatarioId,
    required this.nome,
    required this.subtitulo,
    required this.foto,
    this.ehGrupo = false,
  });
}

/// Seletor de contatos e conversas estilo WhatsApp para encaminhar/compartilhar
/// uma publicação (ou conteúdo personalizado, como imagem de pedido) no Chat.
class DialogEnviarPublicacaoChat extends StatefulWidget {
  final AppTheme theme;
  final PublicacaoSocial? publicacao;
  final UsuarioNous remetente;
  final String tituloDialogo;
  final bool exibirBotaoStory;
  final String? textoInicialStory;
  final String? textoParaCopiar;
  final VoidCallback? onRepublicarFeed;
  final VoidCallback? onEnviarTransmissao;
  final Future<void> Function(DestinoEnvioChat destino)? aoEnviarParaDestino;

  const DialogEnviarPublicacaoChat({
    super.key,
    required this.theme,
    this.publicacao,
    required this.remetente,
    this.tituloDialogo = 'Compartilhar',
    this.exibirBotaoStory = true,
    this.textoInicialStory,
    this.textoParaCopiar,
    this.onRepublicarFeed,
    this.onEnviarTransmissao,
    this.aoEnviarParaDestino,
  }) : assert(publicacao != null || aoEnviarParaDestino != null);

  static Future<bool?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    PublicacaoSocial? publicacao,
    required UsuarioNous remetente,
    String tituloDialogo = 'Compartilhar',
    bool exibirBotaoStory = true,
    String? textoInicialStory,
    String? textoParaCopiar,
    VoidCallback? onRepublicarFeed,
    VoidCallback? onEnviarTransmissao,
    Future<void> Function(DestinoEnvioChat destino)? aoEnviarParaDestino,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (_) => DialogEnviarPublicacaoChat(
        theme: theme,
        publicacao: publicacao,
        remetente: remetente,
        tituloDialogo: tituloDialogo,
        exibirBotaoStory: exibirBotaoStory,
        textoInicialStory: textoInicialStory,
        textoParaCopiar: textoParaCopiar,
        onRepublicarFeed: onRepublicarFeed,
        onEnviarTransmissao: onEnviarTransmissao,
        aoEnviarParaDestino: aoEnviarParaDestino,
      ),
    );
  }

  @override
  State<DialogEnviarPublicacaoChat> createState() =>
      _DialogEnviarPublicacaoChatState();
}

class _DialogEnviarPublicacaoChatState
    extends State<DialogEnviarPublicacaoChat> {
  final TextEditingController _buscaCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  List<DestinoEnvioChat> _destinos = [];
  final Set<String> _enviadosIds = {};
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregarDestinos();
  }

  @override
  void dispose() {
    _buscaCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _carregarDestinos() async {
    final meuCpf = widget.remetente.cpf.replaceAll(RegExp(r'\D'), '');
    final conversas = await ChatService.obterTodasConversas(cpfUsuario: meuCpf);
    final contas = await ContasNousService.carregarTodas();

    final mapaPorConversa = <String, DestinoEnvioChat>{};

    for (final ConversaChat c in conversas) {
      if (c.ehGrupo) {
        final titulo = c.nomeGrupo.isNotEmpty ? c.nomeGrupo : c.titulo;
        mapaPorConversa[c.id] = DestinoEnvioChat(
          conversaId: c.id,
          destinatarioId: c.id,
          nome: titulo.isNotEmpty ? titulo : 'Grupo Nous',
          subtitulo: 'Grupo • ${c.participantesIds.length} participantes',
          foto: c.foto,
          ehGrupo: true,
        );
      } else if (!c.ehLoja) {
        var outroCpf = c.identificador.replaceAll(RegExp(r'\D'), '');
        if (outroCpf.length != 11) {
          outroCpf = ChatService.extrairOutroCpf(c.id, meuCpf);
        }
        if (outroCpf.length == 11 && outroCpf != meuCpf) {
          final conta = contas
              .where((u) => u.cpf.replaceAll(RegExp(r'\D'), '') == outroCpf)
              .firstOrNull;
          final idCanonica =
              ChatService.conversaIdEntreUsuarios(meuCpf, outroCpf);
          mapaPorConversa[idCanonica] = DestinoEnvioChat(
            conversaId: idCanonica,
            destinatarioId: outroCpf,
            nome: conta?.nomeExibicao.isNotEmpty == true
                ? conta!.nomeExibicao
                : (c.titulo.isNotEmpty ? c.titulo : 'Cidadão Nous'),
            subtitulo: conta?.usernameExibicao.isNotEmpty == true
                ? conta!.usernameExibicao
                : 'Conversa recente',
            foto: conta?.fotoExibicao.isNotEmpty == true
                ? conta!.fotoExibicao
                : c.foto,
          );
        }
      }
    }

    for (final u in contas) {
      final cpfLimpo = u.cpf.replaceAll(RegExp(r'\D'), '');
      if (cpfLimpo.length != 11 || cpfLimpo == meuCpf) continue;
      final idCanonica = ChatService.conversaIdEntreUsuarios(meuCpf, cpfLimpo);
      mapaPorConversa.putIfAbsent(
        idCanonica,
        () => DestinoEnvioChat(
          conversaId: idCanonica,
          destinatarioId: cpfLimpo,
          nome: u.nomeExibicao,
          subtitulo: u.usernameExibicao.isNotEmpty
              ? u.usernameExibicao
              : 'Cidadão Nous',
          foto: u.fotoExibicao,
        ),
      );
    }

    if (!mounted) return;
    setState(() {
      _destinos = mapaPorConversa.values.toList();
      _carregando = false;
    });
  }

  Future<void> _enviarPara(DestinoEnvioChat item) async {
    if (_enviadosIds.contains(item.conversaId)) return;
    setState(() => _enviadosIds.add(item.conversaId));

    if (widget.aoEnviarParaDestino != null) {
      await widget.aoEnviarParaDestino!(item);
      return;
    }

    final pub = widget.publicacao;
    if (pub == null) return;

    await TimelineService.enviarPublicacaoNoChat(
      pub: pub,
      conversaId: item.conversaId,
      meuCpf: widget.remetente.cpf,
      meuNome: widget.remetente.nomeExibicao,
      minhaFoto: widget.remetente.fotoExibicao,
      destinatarioId: item.destinatarioId,
    );
  }

  Future<void> _postarNoStory() async {
    final pub = widget.publicacao;
    final txtStory = widget.textoInicialStory?.trim() ?? '';
    if (pub == null && txtStory.isEmpty) return;

    final nav = Navigator.of(context);
    String caminho = '';
    var ehVideo = false;
    if (pub != null && pub.midias.isNotEmpty) {
      final primeira = pub.midias.first;
      ehVideo = PlayerUniversalController.possuiVideo(pub);
      caminho =
          (await TimelineService.resolverCaminhoMidia(primeira.caminhoRelativo)) ??
              '';
    }
    if (!mounted) return;
    nav.pop(true);
    await EditorStoryView.mostrar(
      nav.context,
      theme: widget.theme,
      autor: widget.remetente,
      caminhoArquivo: caminho,
      ehVideo: ehVideo,
      abrirTextoAoEntrar: caminho.isEmpty && txtStory.isEmpty,
      textoInicial: txtStory.isNotEmpty ? txtStory : null,
    );
  }

  Future<void> _enviarParaGruposOuTodos() async {
    final grupos = _destinos.where((d) => d.ehGrupo).toList();
    final alvos = grupos.isNotEmpty ? grupos : _destinos.take(10).toList();
    for (final d in alvos) {
      if (!_enviadosIds.contains(d.conversaId)) {
        await _enviarPara(d);
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          grupos.isNotEmpty
              ? 'Enviado para ${alvos.length} grupo(s)/transmissão.'
              : 'Enviado em transmissão para ${alvos.length} contato(s).',
        ),
      ),
    );
  }

  Widget _bolinhaAcao(
    AppTheme theme, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: SizedBox(
        width: 72,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.backgroundColor.withValues(alpha: 0.5),
                border: Border.all(
                  color: theme.borderColor.withValues(alpha: 0.7),
                ),
              ),
              child: Icon(icon, size: 21, color: theme.textColor),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.getTextStyle(
                fontSize: 11,
                color: theme.textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final termo = _buscaCtrl.text.trim().toLowerCase();
    final filtrados = termo.isEmpty
        ? _destinos
        : _destinos
              .where(
                (d) =>
                    d.nome.toLowerCase().contains(termo) ||
                    d.subtitulo.toLowerCase().contains(termo),
              )
              .toList();

    return Dialog(
      backgroundColor: theme.cardBackgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.borderColor),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 430,
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  Center(
                    child: Text(
                      widget.tituloDialogo,
                      textAlign: TextAlign.center,
                      style: theme.getTextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.close, color: theme.secondaryTextColor),
                      onPressed: () =>
                          Navigator.of(context).pop(_enviadosIds.isNotEmpty),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ThemedTextField(
                theme: theme,
                controller: _buscaCtrl,
                label: 'Pesquisar contato ou grupo...',
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: _carregando
                    ? const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : filtrados.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          'Nenhum contato encontrado.',
                          textAlign: TextAlign.center,
                          style: theme.getTextStyle(
                            fontSize: 12.5,
                            color: theme.secondaryTextColor,
                          ),
                        ),
                      )
                    : Scrollbar(
                        controller: _scrollCtrl,
                        child: ListView.separated(
                          controller: _scrollCtrl,
                          shrinkWrap: true,
                          itemCount: filtrados.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            color: theme.borderColor.withValues(alpha: 0.25),
                          ),
                          itemBuilder: (_, i) {
                            final d = filtrados[i];
                            final enviado =
                                _enviadosIds.contains(d.conversaId);
                            final prov =
                                ImagemService.obterImageProvider(d.foto);
                            final inicial = d.nome.trim().isNotEmpty
                                ? d.nome.trim()[0].toUpperCase()
                                : '?';

                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              leading: CircleAvatar(
                                radius: 21,
                                backgroundColor: theme.borderColor.withValues(
                                  alpha: 0.35,
                                ),
                                backgroundImage: prov,
                                child: prov == null
                                    ? (d.ehGrupo
                                          ? Icon(
                                              Icons.groups_outlined,
                                              color: theme.textColor,
                                            )
                                          : Text(
                                              inicial,
                                              style: theme.getTextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.bold,
                                                color: theme.textColor,
                                              ),
                                            ))
                                    : null,
                              ),
                              title: Text(
                                d.nome,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.getTextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: theme.textColor,
                                ),
                              ),
                              subtitle: Text(
                                d.subtitulo,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.getTextStyle(
                                  fontSize: 11.5,
                                  color: theme.secondaryTextColor,
                                ),
                              ),
                              trailing: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: enviado
                                      ? Colors.transparent
                                      : theme.buttonColor,
                                  foregroundColor: enviado
                                      ? theme.secondaryTextColor
                                      : theme.buttonTextColor,
                                  elevation: 0,
                                  side: BorderSide(color: theme.borderColor),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 6,
                                  ),
                                  minimumSize: const Size(0, 32),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                onPressed:
                                    enviado ? null : () => _enviarPara(d),
                                child: Text(
                                  enviado ? 'Enviado ✓' : 'Enviar',
                                  style: theme.getTextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                    color: enviado
                                        ? theme.secondaryTextColor
                                        : theme.buttonTextColor,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
              ),
              if ((widget.exibirBotaoStory &&
                      (widget.publicacao != null ||
                          (widget.textoInicialStory?.trim().isNotEmpty ??
                              false))) ||
                  widget.onRepublicarFeed != null ||
                  widget.textoParaCopiar != null ||
                  _destinos.isNotEmpty) ...[
                const SizedBox(height: 10),
                Divider(
                  height: 1,
                  color: theme.borderColor.withValues(alpha: 0.4),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.exibirBotaoStory &&
                          (widget.publicacao != null ||
                              (widget.textoInicialStory?.trim().isNotEmpty ??
                                  false))) ...[
                        _bolinhaAcao(
                          theme,
                          icon: Icons.add_circle_outline_rounded,
                          label: 'Seu Story',
                          onTap: _postarNoStory,
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (widget.onRepublicarFeed != null) ...[
                        _bolinhaAcao(
                          theme,
                          icon: Icons.repeat_rounded,
                          label: 'Feed',
                          onTap: () {
                            Navigator.of(context).pop(true);
                            widget.onRepublicarFeed!();
                          },
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (_destinos.isNotEmpty) ...[
                        _bolinhaAcao(
                          theme,
                          icon: Icons.campaign_outlined,
                          label: 'Transmissão',
                          onTap: widget.onEnviarTransmissao ??
                              _enviarParaGruposOuTodos,
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (widget.textoParaCopiar != null &&
                          widget.textoParaCopiar!.trim().isNotEmpty)
                        _bolinhaAcao(
                          theme,
                          icon: Icons.copy_outlined,
                          label: 'Copiar',
                          onTap: () async {
                            await Clipboard.setData(
                              ClipboardData(text: widget.textoParaCopiar!),
                            );
                            if (!context.mounted) return;
                            Navigator.of(context).pop(true);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Resumo copiado.'),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
