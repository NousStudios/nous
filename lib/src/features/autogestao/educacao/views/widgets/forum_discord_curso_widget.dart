import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/formatadores_br.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/autogestao/educacao/models/curso_autogerido.dart';
import 'package:nous/src/features/autogestao/educacao/services/educacao_service.dart';
import 'package:nous/src/features/autogestao/educacao/views/dialogs/dialog_canais_e_cargos_curso.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';

/// Fórum de curso com estrutura visual de canais verticais inspirada no Discord:
/// barra esquerda retrátil (expande e recua inclusive em tela cheia) com criação,
/// edição, exclusão de canais e gerenciamento de cargos/permissões.
class ForumDiscordCursoWidget extends StatefulWidget {
  final AppTheme theme;
  final CursoAutogerido curso;
  final String cpfLogado;
  final String nomeLogado;
  final String fotoLogada;
  final VoidCallback onEntrarChamada;
  final bool telaCheia;

  const ForumDiscordCursoWidget({
    super.key,
    required this.theme,
    required this.curso,
    required this.cpfLogado,
    required this.nomeLogado,
    this.fotoLogada = '',
    required this.onEntrarChamada,
    this.telaCheia = false,
  });

  @override
  State<ForumDiscordCursoWidget> createState() =>
      _ForumDiscordCursoWidgetState();
}

class _ForumDiscordCursoWidgetState extends State<ForumDiscordCursoWidget> {
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollMensagens = ScrollController();

  late CursoAutogerido _cursoAtual;
  String _canalAtivoId = '';
  bool _sidebarExpandida = true;
  List<MensagemChat> _mensagens = const [];
  bool _carregando = true;

  List<CanalForumCurso> get _canais => _cursoAtual.canaisForumAtivos;

  CanalForumCurso get _canalAtivo {
    final encontrados = _canais.where((c) => c.id == _canalAtivoId);
    if (encontrados.isNotEmpty) return encontrados.first;
    return _canais.first;
  }

  String get _conversaIdCanal =>
      'curso_${_cursoAtual.id}_canal_${_canalAtivo.id}';

  @override
  void initState() {
    super.initState();
    _cursoAtual = widget.curso;
    _canalAtivoId = _cursoAtual.canaisForumAtivos.first.id;
    EducacaoService.versaoAtualizacao.addListener(_aoAtualizarCurso);
    ChatService.alteracoesChatNotifier.addListener(_aoAlterarChat);
    _carregarMensagens();
  }

  @override
  void didUpdateWidget(covariant ForumDiscordCursoWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.curso.id != widget.curso.id ||
        oldWidget.curso.atualizadaEm != widget.curso.atualizadaEm) {
      _cursoAtual = widget.curso;
      if (!_canais.any((c) => c.id == _canalAtivoId)) {
        _canalAtivoId = _canais.first.id;
      }
    }
  }

  @override
  void dispose() {
    EducacaoService.versaoAtualizacao.removeListener(_aoAtualizarCurso);
    ChatService.alteracoesChatNotifier.removeListener(_aoAlterarChat);
    _msgCtrl.dispose();
    _scrollMensagens.dispose();
    super.dispose();
  }

  Future<void> _aoAtualizarCurso() async {
    final atualizado = await EducacaoService.obterPorId(_cursoAtual.id);
    if (!mounted || atualizado == null) return;
    setState(() {
      _cursoAtual = atualizado;
      if (!_canais.any((c) => c.id == _canalAtivoId)) {
        _canalAtivoId = _canais.first.id;
      }
    });
  }

  void _aoAlterarChat() {
    if (mounted) _carregarMensagens();
  }

  Future<void> _carregarMensagens() async {
    final lista = await ChatService.carregarMensagens(_conversaIdCanal);
    if (!mounted) return;
    setState(() {
      _mensagens = lista;
      _carregando = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollMensagens.hasClients) {
        _scrollMensagens.jumpTo(_scrollMensagens.position.maxScrollExtent);
      }
    });
  }

  Future<void> _enviarMensagem() async {
    final texto = _msgCtrl.text.trim();
    if (texto.isEmpty) return;
    _msgCtrl.clear();

    final msg = MensagemChat(
      id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
      conversaId: _conversaIdCanal,
      remetenteId: widget.cpfLogado,
      remetenteNome:
          widget.nomeLogado.isNotEmpty ? widget.nomeLogado : 'Participante',
      remetenteFoto: widget.fotoLogada,
      texto: texto,
      dataHora: DateTime.now(),
      enviadaPorMim: true,
    );
    await ChatService.enviarMensagemInstantanea(msg);
    await _carregarMensagens();
  }

  void _abrirTelaCheia() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: widget.theme.backgroundColor,
          appBar: CustomAppBar(
            title: 'Fórum • ${_cursoAtual.titulo}',
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: ForumDiscordCursoWidget(
                theme: widget.theme,
                curso: _cursoAtual,
                cpfLogado: widget.cpfLogado,
                nomeLogado: widget.nomeLogado,
                fotoLogada: widget.fotoLogada,
                onEntrarChamada: widget.onEntrarChamada,
                telaCheia: true,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final podeCriar = _cursoAtual.usuarioPodeCriarCanais(widget.cpfLogado);
    final podeEditar = _cursoAtual.usuarioPodeEditarCanais(widget.cpfLogado);
    final podeExcluir = _cursoAtual.usuarioPodeExcluirCanais(widget.cpfLogado);
    final podeCargos = _cursoAtual.usuarioPodeGerenciarCargos(widget.cpfLogado);

    return LayoutBuilder(
      builder: (context, constraints) {
        final compacto = constraints.maxWidth < 520;
        final larguraSidebar = _sidebarExpandida ? (compacto ? 148.0 : 204.0) : 0.0;
        final alturaContainer = widget.telaCheia ? constraints.maxHeight : 460.0;

        return Container(
          height: alturaContainer,
          decoration: BoxDecoration(
            color: theme.cardBackgroundColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              // Coluna esquerda vertical retrátil estilo Discord (Canais e Cargos)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                width: larguraSidebar,
                decoration: BoxDecoration(
                  color: theme.backgroundColor.withValues(alpha: 0.55),
                  border: _sidebarExpandida
                      ? Border(right: BorderSide(color: theme.borderColor))
                      : null,
                ),
                child: _sidebarExpandida
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _cursoAtual.titulo,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.getTextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: theme.textColor,
                                    ),
                                  ),
                                ),
                                if (podeCargos)
                                  IconButton(
                                    tooltip: 'Cargos e Permissões',
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    icon: Icon(
                                      Icons.shield_outlined,
                                      size: 16,
                                      color: theme.textColor,
                                    ),
                                    onPressed: () {
                                      DialogCanaisECargosCurso
                                          .mostrarGerenciadorCargos(
                                        context,
                                        theme: theme,
                                        cursoInicial: _cursoAtual,
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ),
                          Divider(
                            height: 1,
                            color: theme.borderColor.withValues(alpha: 0.6),
                          ),
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 10,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      left: 6,
                                      right: 4,
                                      bottom: 6,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            'CANAIS DE TEXTO',
                                            style: theme
                                                .getTextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: theme.secondaryTextColor,
                                                )
                                                .copyWith(letterSpacing: 0.6),
                                          ),
                                        ),
                                        if (podeCriar)
                                          InkWell(
                                            onTap: () {
                                              DialogCanaisECargosCurso
                                                  .mostrarEditorCanal(
                                                context,
                                                theme: theme,
                                                curso: _cursoAtual,
                                              );
                                            },
                                            borderRadius:
                                                BorderRadius.circular(4),
                                            child: Padding(
                                              padding: const EdgeInsets.all(2),
                                              child: Icon(
                                                Icons.add_rounded,
                                                size: 15,
                                                color: theme.textColor,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  ..._canais.map((c) {
                                    final ativo = c.id == _canalAtivo.id;
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 2),
                                      child: InkWell(
                                        onTap: () {
                                          setState(() {
                                            _canalAtivoId = c.id;
                                            _carregando = true;
                                          });
                                          _carregarMensagens();
                                        },
                                        borderRadius: BorderRadius.circular(7),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: ativo
                                                ? theme.buttonColor.withValues(
                                                    alpha: 0.16,
                                                  )
                                                : Colors.transparent,
                                            borderRadius:
                                                BorderRadius.circular(7),
                                          ),
                                          child: Row(
                                            children: [
                                              Text(
                                                '#',
                                                style: theme.getTextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold,
                                                  color: ativo
                                                      ? theme.textColor
                                                      : theme
                                                          .secondaryTextColor,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  c.nome,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: theme.getTextStyle(
                                                    fontSize: 12,
                                                    fontWeight: ativo
                                                        ? FontWeight.w600
                                                        : FontWeight.normal,
                                                    color: ativo
                                                        ? theme.textColor
                                                        : theme
                                                            .secondaryTextColor,
                                                  ),
                                                ),
                                              ),
                                              if (podeEditar || podeExcluir)
                                                PopupMenuButton<String>(
                                                  padding: EdgeInsets.zero,
                                                  iconSize: 14,
                                                  icon: Icon(
                                                    Icons.more_vert,
                                                    size: 14,
                                                    color: theme
                                                        .secondaryTextColor,
                                                  ),
                                                  color:
                                                      theme.cardBackgroundColor,
                                                  onSelected: (acao) {
                                                    if (acao == 'editar') {
                                                      DialogCanaisECargosCurso
                                                          .mostrarEditorCanal(
                                                        context,
                                                        theme: theme,
                                                        curso: _cursoAtual,
                                                        existente: c,
                                                      );
                                                    } else if (acao ==
                                                        'excluir') {
                                                      DialogCanaisECargosCurso
                                                          .confirmarExclusaoCanal(
                                                        context,
                                                        theme: theme,
                                                        curso: _cursoAtual,
                                                        canal: c,
                                                      );
                                                    }
                                                  },
                                                  itemBuilder: (_) => [
                                                    if (podeEditar)
                                                      PopupMenuItem(
                                                        value: 'editar',
                                                        child: Text(
                                                          'Editar canal',
                                                          style: theme
                                                              .getTextStyle(
                                                            fontSize: 12,
                                                            color:
                                                                theme.textColor,
                                                          ),
                                                        ),
                                                      ),
                                                    if (podeExcluir &&
                                                        _canais.length > 1)
                                                      PopupMenuItem(
                                                        value: 'excluir',
                                                        child: Text(
                                                          'Excluir canal',
                                                          style: theme
                                                              .getTextStyle(
                                                            fontSize: 12,
                                                            color: theme
                                                                .dangerColor,
                                                          ),
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                  const SizedBox(height: 12),
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      left: 6,
                                      bottom: 6,
                                    ),
                                    child: Text(
                                      'VOZ E VÍDEO',
                                      style: theme
                                          .getTextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.bold,
                                            color: theme.secondaryTextColor,
                                          )
                                          .copyWith(letterSpacing: 0.6),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: widget.onEntrarChamada,
                                    borderRadius: BorderRadius.circular(7),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: theme.cardBackgroundColor
                                            .withValues(alpha: 0.5),
                                        borderRadius: BorderRadius.circular(7),
                                        border: Border.all(
                                          color: theme.borderColor.withValues(
                                            alpha: 0.6,
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.volume_up_outlined,
                                            size: 14,
                                            color: theme.textColor,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              'Sala ao Vivo',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.getTextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                color: theme.textColor,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),

              // Painel direito: Canal selecionado + botão expandir/recuar + mensagens
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: theme.borderColor.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: _sidebarExpandida
                                ? 'Recuar canais'
                                : 'Expandir canais',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            icon: Icon(
                              _sidebarExpandida
                                  ? Icons.menu_open_rounded
                                  : Icons.view_sidebar_outlined,
                              size: 18,
                              color: theme.textColor,
                            ),
                            onPressed: () => setState(
                              () => _sidebarExpandida = !_sidebarExpandida,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '# ${_canalAtivo.nome}',
                            style: theme.getTextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: theme.textColor,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _canalAtivo.descricao,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.getTextStyle(
                                fontSize: 11,
                                color: theme.secondaryTextColor,
                              ),
                            ),
                          ),
                          if (!widget.telaCheia)
                            IconButton(
                              tooltip: 'Abrir Fórum em Tela Cheia',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              icon: Icon(
                                Icons.open_in_full_rounded,
                                size: 16,
                                color: theme.secondaryTextColor,
                              ),
                              onPressed: _abrirTelaCheia,
                            ),
                        ],
                      ),
                    ),

                    // Mensagens do canal
                    Expanded(
                      child: _carregando
                          ? Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: theme.textColor,
                              ),
                            )
                          : _mensagens.isEmpty
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(20),
                                    child: Text(
                                      'Bem-vindo ao canal #${_canalAtivo.nome}!\n${_canalAtivo.descricao.isNotEmpty ? "${_canalAtivo.descricao}. " : ""}Envie a primeira mensagem abaixo.',
                                      textAlign: TextAlign.center,
                                      style: theme.getTextStyle(
                                        fontSize: 12,
                                        color: theme.secondaryTextColor,
                                      ),
                                    ),
                                  ),
                                )
                              : Scrollbar(
                                  controller: _scrollMensagens,
                                  child: ListView.builder(
                                    controller: _scrollMensagens,
                                    padding: const EdgeInsets.all(12),
                                    itemCount: _mensagens.length,
                                    itemBuilder: (context, index) {
                                      final m = _mensagens[index];
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 10,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Text(
                                                  m.remetenteNome,
                                                  style: theme.getTextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                    color: theme.textColor,
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  FormatadoresBr.dataHora(
                                                    m.dataHora,
                                                  ),
                                                  style: theme.getTextStyle(
                                                    fontSize: 10,
                                                    color: theme
                                                        .secondaryTextColor,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              m.texto,
                                              style: theme.getTextStyle(
                                                fontSize: 12.5,
                                                color: theme.textColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                    ),

                    // Campo de envio estilo Discord
                    Container(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(
                            color: theme.borderColor.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: ThemedTextField(
                              theme: theme,
                              controller: _msgCtrl,
                              label: 'Conversar em #${_canalAtivo.nome}',
                              onSubmitted: (_) => _enviarMensagem(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: 'Enviar',
                            onPressed: _enviarMensagem,
                            icon: Icon(
                              Icons.send_rounded,
                              color: theme.textColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
