import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/estado_vazio_container.dart';
import 'package:nous/src/features/chat/models/conversa_chat.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/pdv/models/banner_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:nous/src/features/pdv/views/widgets/vitrine/vitrine_cabecalho_publico_widget.dart';
import 'package:nous/src/features/timeline/models/publicacao_social.dart';
import 'package:nous/src/features/timeline/services/timeline_service.dart';

/// Diálogo de compartilhamento de banner no estilo Instagram:
/// - Acima: busca e grade de contatos acessíveis pelo chat da loja
/// - Abaixo: submenu horizontal com ícones redondos (Copiar, Story, Linha do Tempo)
class CompartilharBannerDialog extends StatefulWidget {
  final Loja loja;
  final BannerLoja banner;

  const CompartilharBannerDialog({
    super.key,
    required this.loja,
    required this.banner,
  });

  static Future<void> mostrar(
    BuildContext context, {
    required Loja loja,
    required BannerLoja banner,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => CompartilharBannerDialog(loja: loja, banner: banner),
    );
  }

  @override
  State<CompartilharBannerDialog> createState() =>
      _CompartilharBannerDialogState();
}

class _CompartilharBannerDialogState extends State<CompartilharBannerDialog> {
  final _buscaCtrl = TextEditingController();
  final Set<String> _enviadosIds = {};
  List<ConversaChat> _conversas = [];
  bool _carregando = true;
  String _filtro = '';

  String get _textoPlano => [
        if (widget.banner.titulo.trim().isNotEmpty) widget.banner.titulo.trim(),
        if (widget.banner.texto.trim().isNotEmpty) widget.banner.texto.trim(),
      ].join('\n\n');

  String get _textoWhatsapp => [
        if (widget.banner.titulo.trim().isNotEmpty)
          '📢 *${widget.banner.titulo.trim()}*',
        if (widget.banner.texto.trim().isNotEmpty) widget.banner.texto.trim(),
      ].join('\n');

  @override
  void initState() {
    super.initState();
    _carregarConversas();
  }

  @override
  void dispose() {
    _buscaCtrl.dispose();
    super.dispose();
  }

  Future<void> _carregarConversas() async {
    final lista = await ChatService.obterTodasConversas(
      lojaId: widget.loja.id,
      incluirArquivadas: false,
    );
    if (!mounted) return;
    setState(() {
      _conversas = lista;
      _carregando = false;
    });
  }

  void _avisar(AppTheme theme, String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: theme.cardBackgroundColor,
        duration: const Duration(seconds: 2),
        content: Text(msg, style: theme.getTextStyle(color: theme.textColor)),
      ),
    );
  }

  Future<void> _enviarParaConversa(
    AppTheme theme,
    ConversaChat conv,
  ) async {
    if (_enviadosIds.contains(conv.id)) return;
    final agora = RelogioRedeService.agora();
    final msg = MensagemChat(
      id: 'msg_${agora.millisecondsSinceEpoch}_${gerarIdUnico()}',
      conversaId: conv.id,
      remetenteId: widget.loja.id,
      remetenteNome: widget.loja.nome.trim().isNotEmpty
          ? widget.loja.nome
          : 'Loja',
      destinatarioId: conv.identificador.isNotEmpty ? conv.identificador : conv.id,
      texto: _textoWhatsapp,
      dataHora: agora,
      enviadaPorMim: true,
      tipo: 'texto',
      statusEnvio: 'enviada',
      atualizadaEm: agora.toUtc(),
    );
    await ChatService.salvarMensagem(msg);
    if (ServidorRedeLocal().ativo) {
      ServidorRedeLocal().notificarTodos({
        'tipo': 'mensagem_chat',
        'lojaId': widget.loja.id,
        'conversaId': conv.id,
        'mensagem': msg.toJson(),
      });
    }
    if (!mounted) return;
    setState(() => _enviadosIds.add(conv.id));
    _avisar(theme, 'Banner enviado para ${conv.titulo}!');
  }

  Future<void> _acaoCopiar(AppTheme theme) async {
    await Clipboard.setData(ClipboardData(text: _textoWhatsapp));
    if (!mounted) return;
    _avisar(theme, 'Banner copiado!');
    Navigator.of(context).pop();
  }

  Future<void> _acaoStory(AppTheme theme) async {
    final cpfLoja =
        VitrineCabecalhoPublicoWidget.cpfSocialDaLoja(widget.loja.id);
    await TimelineService.criarStory(
      autorCpf: cpfLoja,
      autorNome: widget.loja.nome,
      autorFoto: widget.loja.logo,
      tituloDestaque: widget.banner.titulo.trim(),
      tipoMidia: 'texto',
      texto: _textoPlano,
      corFundoHex: '#111111',
    );
    if (!mounted) return;
    _avisar(theme, 'Banner adicionado ao Story da Vitrine!');
    Navigator.of(context).pop();
  }

  Future<void> _acaoTimeline(AppTheme theme) async {
    final cpfLoja =
        VitrineCabecalhoPublicoWidget.cpfSocialDaLoja(widget.loja.id);
    await TimelineService.criarPublicacao(
      autorCpf: cpfLoja,
      autorNome: widget.loja.nome,
      autorFoto: widget.loja.logo,
      tipo: TipoFeedSocial.escritos,
      texto: _textoPlano,
      lojaIdTag: widget.loja.id,
    );
    if (!mounted) return;
    _avisar(theme, 'Banner publicado na Linha do Tempo!');
    Navigator.of(context).pop();
  }

  Widget _avatarContato(AppTheme theme, ConversaChat conv, bool enviado) {
    final fotoResolvida = conv.foto.trim().isNotEmpty
        ? ImagemService.resolverCaminhoExistente(conv.foto)
        : null;
    final iniciais = conv.titulo.trim().isNotEmpty
        ? conv.titulo.trim().characters.first.toUpperCase()
        : '?';

    return Stack(
      children: [
        Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: theme.backgroundColor,
            border: Border.all(
              color: enviado ? theme.buttonColor : theme.borderColor,
              width: enviado ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: fotoResolvida != null
              ? Image.file(
                  File(fotoResolvida),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Center(
                    child: Text(
                      iniciais,
                      style: theme.getTextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                  ),
                )
              : Center(
                  child: Text(
                    iniciais,
                    style: theme.getTextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                ),
        ),
        if (enviado)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.buttonColor,
                border: Border.all(color: theme.cardBackgroundColor, width: 2),
              ),
              child: Icon(
                Icons.check,
                size: 12,
                color: theme.buttonTextColor,
              ),
            ),
          ),
      ],
    );
  }

  Widget _botaoRedondoAcao(
    AppTheme theme, {
    required IconData icone,
    required String rotulo,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.backgroundColor,
                border: Border.all(color: theme.borderColor),
              ),
              child: Icon(icone, color: theme.textColor, size: 22),
            ),
            const SizedBox(height: 6),
            Text(
              rotulo,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.getTextStyle(
                fontSize: 11.5,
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
    return ValueListenableBuilder<AppTheme>(
      valueListenable: ThemeController.currentTheme,
      builder: (context, theme, _) {
        final filtradas = _conversas.where((c) {
          if (_filtro.isEmpty) return true;
          return c.titulo.toLowerCase().contains(_filtro);
        }).toList();

        return Dialog(
          backgroundColor: theme.cardBackgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: theme.borderColor),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 420,
              maxHeight: MediaQuery.sizeOf(context).height * 0.90,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Compartilhar Banner',
                          style: theme.getTextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, color: theme.secondaryTextColor),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: _buscaCtrl,
                    style: theme.getTextStyle(color: theme.textColor),
                    onChanged: (v) =>
                        setState(() => _filtro = v.trim().toLowerCase()),
                    decoration: InputDecoration(
                      hintText: 'Pesquisar contato no chat...',
                      hintStyle:
                          theme.getTextStyle(color: theme.secondaryTextColor),
                      prefixIcon: Icon(
                        Icons.search,
                        size: 18,
                        color: theme.secondaryTextColor,
                      ),
                      isDense: true,
                      filled: true,
                      fillColor: theme.backgroundColor.withValues(alpha: 0.5),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: theme.borderColor.withValues(alpha: 0.6),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: theme.textColor),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: _carregando
                      ? const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      : filtradas.isEmpty
                          ? Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: EstadoVazioContainer(
                                theme: theme,
                                mensagem:
                                    'Nenhum contato encontrado no chat desta loja.',
                              ),
                            )
                          : GridView.builder(
                              shrinkWrap: true,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                childAspectRatio: 0.86,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 10,
                              ),
                              itemCount: filtradas.length,
                              itemBuilder: (_, idx) {
                                final conv = filtradas[idx];
                                final enviado = _enviadosIds.contains(conv.id);
                                return InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () => _enviarParaConversa(theme, conv),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      _avatarContato(theme, conv, enviado),
                                      const SizedBox(height: 6),
                                      Text(
                                        enviado ? 'Enviado' : conv.titulo,
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.getTextStyle(
                                          fontSize: 11.5,
                                          color: enviado
                                              ? theme.secondaryTextColor
                                              : theme.textColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                ),
                const SizedBox(height: 8),
                Divider(
                  height: 1,
                  color: theme.borderColor.withValues(alpha: 0.6),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _botaoRedondoAcao(
                        theme,
                        icone: Icons.copy_rounded,
                        rotulo: 'Copiar',
                        onTap: () => _acaoCopiar(theme),
                      ),
                      _botaoRedondoAcao(
                        theme,
                        icone: Icons.amp_stories_outlined,
                        rotulo: 'Story',
                        onTap: () => _acaoStory(theme),
                      ),
                      _botaoRedondoAcao(
                        theme,
                        icone: Icons.dynamic_feed_outlined,
                        rotulo: 'Linha do Tempo',
                        onTap: () => _acaoTimeline(theme),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
