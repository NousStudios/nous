import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/chat/controllers/helpers/mensageria_acoes_mensagem_helper.dart';
import 'package:nous/src/features/chat/controllers/helpers/mensageria_filtros_e_busca_helper.dart';
import 'package:nous/src/features/chat/controllers/helpers/mensageria_filtros_helper.dart';
import 'package:nous/src/features/chat/controllers/helpers/mensageria_fluxo_conversa_helper.dart';
import 'package:nous/src/features/chat/controllers/helpers/mensageria_inicializacao_helper.dart';
import 'package:nous/src/features/chat/controllers/helpers/mensageria_solicitacoes_helper.dart';
import 'package:nous/src/features/chat/models/conversa_chat.dart';
import 'package:nous/src/features/chat/models/filtro_chat_personalizado.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/chat/services/mensageria_acoes_delegate.dart';
import 'package:nous/src/features/chat/services/montador_conversas_chat.dart';
import 'package:nous/src/features/chat/services/resolvedor_foto_chat.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';

/// Orquestrador de estado reativo da Mensageria Nous.
/// Modularizado seguindo a arquitetura limpa (< 600 linhas).
class MensageriaController extends ChangeNotifier {
  bool modoLoja = false;
  String? lojaId;
  String? nomeLoja;
  String? logoLoja;
  String? operadorNome;
  String? operadorCpf;
  String? usuarioNome;
  String? usuarioCpf;
  String? usuarioFoto;
  String? usuarioApelido;
  String? conversaInicialId;

  List<ConversaChat> _conversas = [];
  List<ConversaChat> _todosContatosDisponiveis = [];
  ConversaChat? _conversaSelecionada;
  bool _carregando = false;
  Map<String, String> _titulosCustomizados = {};
  final Map<String, UsuarioNous> _usuariosNousPorCpf = {};
  final MensageriaFiltrosEBuscaHelper _filtrosHelper =
      MensageriaFiltrosEBuscaHelper();

  bool get exibindoSolicitacoes => _filtrosHelper.exibindoSolicitacoes;
  AbaNavegacaoMensageria get abaAtiva => _filtrosHelper.abaAtiva;
  TipoFiltroChat get filtroAtivo => _filtrosHelper.filtroAtivo;
  String? get filtroPersonalizadoId => _filtrosHelper.filtroPersonalizadoId;
  List<FiltroChatPersonalizado> get filtrosPersonalizados =>
      _filtrosHelper.filtrosPersonalizados;

  int get totalConversasNaoLidas =>
      _conversas.fold<int>(0, (acc, c) => acc + c.naoLidasCount);

  List<ConversaChat> get conversas => _conversas;
  List<ConversaChat> get todosContatosDisponiveis => _todosContatosDisponiveis;
  ConversaChat? get conversaSelecionada => _conversaSelecionada;
  String get termoBusca => _filtrosHelper.termoBusca;
  bool get carregando => _carregando;
  Map<String, String> get titulosCustomizados => _titulosCustomizados;
  Map<String, UsuarioNous> get usuariosNousPorCpf => _usuariosNousPorCpf;

  bool _disposed = false;
  bool get isDisposed => _disposed;
  Timer? _timerPollingLeve;
  int _versaoRecargaConversas = 0;

  @override
  void dispose() {
    _timerPollingLeve?.cancel();
    _timerPollingLeve = null;
    ChatService.idConversaAtiva = null;
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) {
      super.notifyListeners();
    }
  }

  String get idVisualizador {
    if (modoLoja) {
      final lid = lojaId ?? '';
      if (lid.isEmpty) return 'loja';
      return lid.startsWith('loja_') ? lid : 'loja_$lid';
    }
    return usuarioCpf ?? 'usuario';
  }

  MensagemChat? _mensagemRespondendo;
  MensagemChat? get mensagemRespondendo => _mensagemRespondendo;

  void definirMensagemRespondendo(MensagemChat? msg) {
    _mensagemRespondendo = msg;
    notifyListeners();
  }

  void configurar({
    required bool modoLoja,
    String? lojaId,
    String? nomeLoja,
    String? logoLoja,
    String? operadorNome,
    String? operadorCpf,
    String? usuarioNome,
    String? usuarioCpf,
    String? usuarioFoto,
    String? usuarioApelido,
    String? conversaInicialId,
  }) {
    this.modoLoja = modoLoja;
    this.lojaId = lojaId;
    this.nomeLoja = nomeLoja;
    this.logoLoja = logoLoja;
    this.operadorNome = operadorNome;
    this.operadorCpf = operadorCpf;
    this.usuarioNome = usuarioNome;
    this.usuarioCpf = usuarioCpf;
    this.usuarioFoto = usuarioFoto;
    this.usuarioApelido = usuarioApelido;
    this.conversaInicialId = conversaInicialId;
    if (this.usuarioCpf != null) {
      MensageriaSolicitacoesHelper.carregarAceitas(this.usuarioCpf!);
    }
  }

  bool ehSolicitacao(ConversaChat c, {UsuarioNous? contaLogada}) =>
      _filtrosHelper.ehSolicitacao(
        c,
        modoLoja: modoLoja,
        meuCpf: usuarioCpf ?? '',
        contaLogada: contaLogada,
      );

  int totalSolicitacoes({UsuarioNous? contaLogada}) =>
      _filtrosHelper.totalSolicitacoes(
        _conversas,
        modoLoja: modoLoja,
        meuCpf: usuarioCpf ?? '',
        contaLogada: contaLogada,
      );

  void alternarExibindoSolicitacoes(bool valor) {
    _filtrosHelper.alternarExibindoSolicitacoes(valor);
    notifyListeners();
  }

  Future<void> aceitarSolicitacao(ConversaChat c) async {
    await _filtrosHelper.aceitarSolicitacao(c, meuCpf: usuarioCpf ?? '');
    notifyListeners();
  }

  Future<void> recusarSolicitacao(
    ConversaChat c, {
    required AuthProvider auth,
    required PdvProvider pdv,
  }) async {
    await _filtrosHelper.recusarSolicitacao(c);
    if (_conversaSelecionada?.id == c.id) {
      _conversaSelecionada = null;
    }
    await recarregarConversas(auth: auth, pdv: pdv, manterSelecionada: false);
  }

  void atualizarTermoBusca(String termo) {
    _filtrosHelper.atualizarTermoBusca(termo);
    notifyListeners();
  }

  String resumoMensagem(MensagemChat msg) =>
      MontadorConversasChat.resumoMensagem(msg);

  bool combinaBusca(ConversaChat c, String termo) =>
      _filtrosHelper.combinaBusca(
        c,
        termo,
        modoLoja: modoLoja,
        operadorCpf: operadorCpf,
        usuarioCpf: usuarioCpf,
        usuariosNousPorCpf: _usuariosNousPorCpf,
      );

  void selecionarAba(AbaNavegacaoMensageria aba) {
    if (_filtrosHelper.selecionarAba(aba)) {
      notifyListeners();
    }
  }

  void selecionarFiltro(TipoFiltroChat tipo, {String? personalizadoId}) {
    _filtrosHelper.selecionarFiltro(tipo, personalizadoId: personalizadoId);
    notifyListeners();
  }

  Future<void> carregarFiltrosPersonalizados() async {
    await _filtrosHelper.carregarFiltrosPersonalizados();
    notifyListeners();
  }

  Future<FiltroChatPersonalizado> criarFiltroPersonalizado(String nome) async {
    final novo = await _filtrosHelper.criarFiltroPersonalizado(nome);
    notifyListeners();
    return novo;
  }

  Future<void> renomearFiltroPersonalizado(
    FiltroChatPersonalizado filtro,
    String novoNome,
  ) async {
    await _filtrosHelper.renomearFiltroPersonalizado(filtro, novoNome);
    notifyListeners();
  }

  Future<void> excluirFiltroPersonalizado(String filtroId) async {
    await _filtrosHelper.excluirFiltroPersonalizado(filtroId);
    notifyListeners();
  }

  Future<void> alternarConversaNoFiltro({
    required String filtroId,
    required String conversaId,
  }) async {
    final alterou = await _filtrosHelper.alternarConversaNoFiltro(
      filtroId: filtroId,
      conversaId: conversaId,
    );
    if (alterou) notifyListeners();
  }

  Future<void> alternarFavoritaConversa(ConversaChat c) async {
    final res = await _filtrosHelper.alternarFavoritaConversa(
      conversa: c,
      conversas: _conversas,
      conversaSelecionada: _conversaSelecionada,
    );
    _conversas = res.conversas;
    _conversaSelecionada = res.selecionada;
    notifyListeners();
  }

  List<ConversaChat> obterConversasFiltradas({UsuarioNous? contaLogada}) =>
      _filtrosHelper.obterConversasFiltradas(
        conversas: _conversas,
        todosContatosDisponiveis: _todosContatosDisponiveis,
        modoLoja: modoLoja,
        operadorCpf: operadorCpf,
        usuarioCpf: usuarioCpf,
        usuariosNousPorCpf: _usuariosNousPorCpf,
        contaLogada: contaLogada,
      );

  bool _conversaInicialConsumida = false;
  static bool _manutencaoChatExecutadaNaSessao = false;

  Future<void> inicializar({
    required AuthProvider auth,
    required PdvProvider pdv,
  }) async {
    if (_disposed) return;
    try {
      final identidade =
          await MensageriaInicializacaoHelper.resolverIdentidadeUsuario(
        auth: auth,
        pdv: pdv,
        usuarioCpf: usuarioCpf,
        usuarioNome: usuarioNome,
        usuarioFoto: usuarioFoto,
        usuarioApelido: usuarioApelido,
        isDisposed: () => _disposed,
      );
      if (_disposed) return;
      usuarioCpf = identidade.usuarioCpf;
      usuarioNome = identidade.usuarioNome;
      usuarioFoto = identidade.usuarioFoto;
      usuarioApelido = identidade.usuarioApelido;

      _carregando = true;
      notifyListeners();

      if (usuarioCpf != null && usuarioCpf!.isNotEmpty) {
        await MensageriaSolicitacoesHelper.carregarAceitas(usuarioCpf!);
      }
      await carregarFiltrosPersonalizados();
      if (_disposed) return;
      await recarregarConversas(auth: auth, pdv: pdv, manterSelecionada: false);
      if (_disposed) return;

      if (conversaInicialId != null &&
          conversaInicialId!.isNotEmpty &&
          !_conversaInicialConsumida) {
        _conversaInicialConsumida = true;
        await MensageriaInicializacaoHelper.abrirConversaInicialSeHouver(
          conversaInicialId: conversaInicialId,
          conversas: _conversas,
          todosContatosDisponiveis: _todosContatosDisponiveis,
          auth: auth,
          pdv: pdv,
          usuarioCpf: usuarioCpf,
          onAbrir: selecionarOuIniciarConversa,
        );
      }

      sincronizarComRedeLocal(auth: auth, pdv: pdv);
      _iniciarPollingLeve(auth: auth);

      if (!_manutencaoChatExecutadaNaSessao) {
        _manutencaoChatExecutadaNaSessao = true;
        MensageriaInicializacaoHelper.executarManutencaoSessao();
      }
    } finally {
      _carregando = false;
      notifyListeners();
    }
  }

  void _iniciarPollingLeve({required AuthProvider auth}) {
    _timerPollingLeve?.cancel();
    _timerPollingLeve = Timer.periodic(const Duration(seconds: 25), (_) {
      if (_disposed) return;
      MensageriaInicializacaoHelper.executarTickPolling(
        auth: auth,
        modoLoja: modoLoja,
        lojaId: lojaId,
        usuarioCpf: usuarioCpf,
      );
    });
  }

  void sincronizarComRedeLocal({
    required AuthProvider auth,
    required PdvProvider pdv,
  }) {
    MensageriaInicializacaoHelper.sincronizarComRedeLocal(
      auth: auth,
      pdv: pdv,
      modoLoja: modoLoja,
      lojaId: lojaId,
      usuarioCpf: usuarioCpf,
      isDisposed: () => _disposed,
      onSincronizado: () =>
          recarregarConversas(auth: auth, pdv: pdv, manterSelecionada: true),
    );
  }

  Future<void> recarregarConversas({
    required AuthProvider auth,
    required PdvProvider pdv,
    bool manterSelecionada = true,
  }) async {
    if (_disposed) return;
    final minhaVersao = ++_versaoRecargaConversas;
    await MensageriaFluxoConversaHelper.executarRecargaConversas(
      ctx: _ctxFluxo,
      auth: auth,
      pdv: pdv,
      manterSelecionada: manterSelecionada,
      versaoInvalida: () => minhaVersao != _versaoRecargaConversas,
      setUsuarioCpf: (cpf) => usuarioCpf = cpf,
      onAplicarResultado: (resultado, selecionada) {
        _conversas = resultado.conversas;
        _todosContatosDisponiveis = resultado.todosDisponiveis;
        _usuariosNousPorCpf
          ..clear()
          ..addAll(resultado.usuariosNousPorCpf);
        _titulosCustomizados = resultado.titulosCustomizados;
        _conversaSelecionada = selecionada;
      },
    );
  }

  void _aplicarConversaAtualizada(ConversaChat c) {
    _conversaSelecionada = c;
    notifyListeners();
  }

  MensageriaContextoFluxo get _ctxFluxo => MensageriaContextoFluxo(
        modoLoja: modoLoja,
        lojaId: lojaId,
        nomeLoja: nomeLoja,
        logoLoja: logoLoja,
        operadorNome: operadorNome,
        operadorCpf: operadorCpf,
        usuarioNome: usuarioNome,
        usuarioCpf: usuarioCpf,
        usuarioFoto: usuarioFoto,
        idVisualizador: idVisualizador,
        conversas: _conversas,
        getSelecionada: () => _conversaSelecionada,
        setSelecionada: (c) => _conversaSelecionada = c,
        limparRespondendo: () => _mensagemRespondendo = null,
        resumoMensagem: resumoMensagem,
        isDisposed: () => _disposed,
        onNotify: notifyListeners,
      );

  Future<void> selecionarOuIniciarConversa({
    required String convId,
    required String titulo,
    required String subtitulo,
    required String identificador,
    required String foto,
    required bool ehLoja,
  }) =>
      MensageriaFluxoConversaHelper.selecionarOuIniciarConversa(
        ctx: _ctxFluxo,
        convId: convId,
        titulo: titulo,
        subtitulo: subtitulo,
        identificador: identificador,
        foto: foto,
        ehLoja: ehLoja,
        onSelecionarExistente: selecionarConversa,
        onMarcarComoLida: marcarComoLida,
      );

  void selecionarConversa(ConversaChat? c) =>
      MensageriaFluxoConversaHelper.selecionarConversa(ctx: _ctxFluxo, c: c);

  Future<void> recarregarMensagensConversaAtiva() =>
      MensageriaFluxoConversaHelper.recarregarMensagensConversaAtiva(
          ctx: _ctxFluxo);

  Future<void> marcarComoLida(ConversaChat conversa) =>
      MensageriaFluxoConversaHelper.marcarComoLida(
          ctx: _ctxFluxo, conversa: conversa);

  Future<void> enviarMensagem({
    required String texto,
    String tipo = 'texto',
    String caminhoAnexo = '',
    String nomeAnexo = '',
    int tamanhoAnexo = 0,
    String pedidoId = '',
    String dadosPedidoJson = '',
    required AuthProvider auth,
  }) async {
    if (texto.trim().isEmpty && tipo == 'texto') return;
    if (_conversaSelecionada == null) return;
    final resp = _mensagemRespondendo;
    _mensagemRespondendo = null;
    MensageriaFluxoConversaHelper.enviarMensagem(
      ctx: _ctxFluxo,
      mensagemRespondendo: resp,
      texto: texto,
      tipo: tipo,
      caminhoAnexo: caminhoAnexo,
      nomeAnexo: nomeAnexo,
      tamanhoAnexo: tamanhoAnexo,
      pedidoId: pedidoId,
      dadosPedidoJson: dadosPedidoJson,
      auth: auth,
    );
  }

  Future<void> encaminharMensagem({
    required MensagemChat msgOriginal,
    required ConversaChat destino,
    required AuthProvider auth,
  }) =>
      MensageriaAcoesDelegate.encaminharMensagem(
        msgOriginal: msgOriginal,
        destino: destino,
        auth: auth,
        modoLoja: modoLoja,
        lojaId: lojaId,
        nomeLoja: nomeLoja,
        logoLoja: logoLoja,
        usuarioCpf: usuarioCpf,
        usuarioNome: usuarioNome,
      );

  Future<void> editarMensagem(MensagemChat msg, String novoTexto) =>
      MensageriaAcoesMensagemHelper.editar(
        msg: msg,
        novoTexto: novoTexto,
        conversaSelecionada: _conversaSelecionada,
        onAtualizarConversa: _aplicarConversaAtualizada,
      );

  Future<void> excluirMensagemLocal(MensagemChat msg) =>
      MensageriaAcoesMensagemHelper.excluir(
        msg: msg,
        conversaSelecionada: _conversaSelecionada,
        onAtualizarConversa: _aplicarConversaAtualizada,
      );

  Future<void> alternarFavoritarMensagem(MensagemChat msg) =>
      MensageriaAcoesMensagemHelper.alternarFavoritar(
        msg: msg,
        conversaSelecionada: _conversaSelecionada,
        onAtualizarConversa: _aplicarConversaAtualizada,
      );

  Future<void> alternarFixarMensagem(MensagemChat msg) =>
      MensageriaAcoesMensagemHelper.alternarFixar(
        msg: msg,
        conversaSelecionada: _conversaSelecionada,
        onAtualizarConversa: _aplicarConversaAtualizada,
      );

  Future<void> reagirMensagem(MensagemChat msg, String emoji) =>
      MensageriaAcoesMensagemHelper.reagir(
        msg: msg,
        emoji: emoji,
        modoLoja: modoLoja,
        lojaId: lojaId,
        usuarioCpf: usuarioCpf,
        conversaSelecionada: _conversaSelecionada,
        onAtualizarConversa: _aplicarConversaAtualizada,
      );

  Future<void> _executarERecarregar(
    Future<void> Function() acao,
    AuthProvider auth,
    PdvProvider pdv,
  ) async {
    await acao();
    await recarregarConversas(auth: auth, pdv: pdv, manterSelecionada: true);
  }

  Future<void> alternarSilenciar(ConversaChat c, {required AuthProvider auth, required PdvProvider pdv}) =>
      _executarERecarregar(() => ChatService.alternarSilenciarConversa(c.id), auth, pdv);

  Future<void> alternarFixar(ConversaChat c, {required AuthProvider auth, required PdvProvider pdv}) =>
      _executarERecarregar(() => ChatService.alternarFixarConversa(c.id), auth, pdv);

  Future<void> alternarArquivar(ConversaChat c, {required AuthProvider auth, required PdvProvider pdv}) =>
      _executarERecarregar(() => ChatService.alternarArquivarConversa(c.id), auth, pdv);

  Future<void> renomearConversa(ConversaChat c, String novoTitulo, {required AuthProvider auth, required PdvProvider pdv}) async {
    final tLimpo = novoTitulo.trim();
    await ChatService.renomearConversa(c.id, tLimpo);
    if (_conversaSelecionada?.id == c.id) {
      _conversaSelecionada = c.copyWith(tituloConversa: tLimpo);
    }
    await recarregarConversas(auth: auth, pdv: pdv, manterSelecionada: true);
  }

  void limpar() {
    ChatService.idConversaAtiva = null;
    _conversas.clear();
    _todosContatosDisponiveis.clear();
    _conversaSelecionada = null;
    _usuariosNousPorCpf.clear();
    _titulosCustomizados.clear();
    ResolvedorFotoChat.instancia.limpar();
  }
}
