import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/chat/controllers/helpers/mensageria_busca_helper.dart';
import 'package:nous/src/features/chat/controllers/helpers/mensageria_filtros_helper.dart';
import 'package:nous/src/features/chat/controllers/helpers/mensageria_solicitacoes_helper.dart';
import 'package:nous/src/features/chat/models/conversa_chat.dart';
import 'package:nous/src/features/chat/models/filtro_chat_personalizado.dart';
import 'package:nous/src/features/chat/services/chat_recursos_extras_service.dart';

/// Gerenciador coeso de filtros padrão/personalizados, abas de navegação,
/// termo de busca, favoritas e solicitações de conversa da Mensageria.
class MensageriaFiltrosEBuscaHelper {
  bool exibindoSolicitacoes = false;
  AbaNavegacaoMensageria abaAtiva = AbaNavegacaoMensageria.conversas;
  TipoFiltroChat filtroAtivo = TipoFiltroChat.tudo;
  String? filtroPersonalizadoId;
  List<FiltroChatPersonalizado> filtrosPersonalizados = [];
  String termoBusca = '';

  bool ehSolicitacao(
    ConversaChat c, {
    required bool modoLoja,
    required String meuCpf,
    UsuarioNous? contaLogada,
  }) {
    return MensageriaSolicitacoesHelper.ehSolicitacao(
      conversa: c,
      modoLoja: modoLoja,
      meuCpf: meuCpf,
      contaLogada: contaLogada,
    );
  }

  int totalSolicitacoes(
    List<ConversaChat> conversas, {
    required bool modoLoja,
    required String meuCpf,
    UsuarioNous? contaLogada,
  }) {
    return conversas
        .where((c) => ehSolicitacao(
              c,
              modoLoja: modoLoja,
              meuCpf: meuCpf,
              contaLogada: contaLogada,
            ))
        .length;
  }

  void alternarExibindoSolicitacoes(bool valor) {
    exibindoSolicitacoes = valor;
  }

  Future<void> aceitarSolicitacao(
    ConversaChat c, {
    required String meuCpf,
  }) async {
    await MensageriaSolicitacoesHelper.aceitarSolicitacao(
      conversaId: c.id,
      meuCpf: meuCpf,
    );
  }

  Future<void> recusarSolicitacao(ConversaChat c) async {
    await MensageriaSolicitacoesHelper.recusarSolicitacao(c.id);
  }

  void atualizarTermoBusca(String termo) {
    termoBusca = termo.trim().toLowerCase();
  }

  bool combinaBusca(
    ConversaChat c,
    String termo, {
    required bool modoLoja,
    required String? operadorCpf,
    required String? usuarioCpf,
    required Map<String, UsuarioNous> usuariosNousPorCpf,
  }) {
    return MensageriaBuscaHelper.combinaBusca(
      c: c,
      termo: termo,
      modoLoja: modoLoja,
      operadorCpf: operadorCpf,
      usuarioCpf: usuarioCpf,
      usuariosNousPorCpf: usuariosNousPorCpf,
    );
  }

  bool selecionarAba(AbaNavegacaoMensageria aba) {
    if (abaAtiva == aba) return false;
    abaAtiva = aba;
    return true;
  }

  void selecionarFiltro(TipoFiltroChat tipo, {String? personalizadoId}) {
    filtroAtivo = tipo;
    filtroPersonalizadoId =
        tipo == TipoFiltroChat.personalizado ? personalizadoId : null;
  }

  Future<void> carregarFiltrosPersonalizados() async {
    filtrosPersonalizados = await ChatRecursosExtrasService.listarFiltros();
  }

  Future<FiltroChatPersonalizado> criarFiltroPersonalizado(String nome) async {
    final novo = FiltroChatPersonalizado(
      id: 'filtro_${DateTime.now().millisecondsSinceEpoch}',
      nome: nome.trim(),
      ordem: filtrosPersonalizados.length,
      criadoEm: DateTime.now(),
    );
    await ChatRecursosExtrasService.salvarFiltro(novo);
    filtrosPersonalizados = [...filtrosPersonalizados, novo];
    return novo;
  }

  Future<void> renomearFiltroPersonalizado(
    FiltroChatPersonalizado filtro,
    String novoNome,
  ) async {
    final atualizado = filtro.copyWith(nome: novoNome.trim());
    await ChatRecursosExtrasService.salvarFiltro(atualizado);
    filtrosPersonalizados = filtrosPersonalizados
        .map((f) => f.id == filtro.id ? atualizado : f)
        .toList();
  }

  Future<void> excluirFiltroPersonalizado(String filtroId) async {
    await ChatRecursosExtrasService.excluirFiltro(filtroId);
    filtrosPersonalizados =
        filtrosPersonalizados.where((f) => f.id != filtroId).toList();
    if (filtroAtivo == TipoFiltroChat.personalizado &&
        filtroPersonalizadoId == filtroId) {
      filtroAtivo = TipoFiltroChat.tudo;
      filtroPersonalizadoId = null;
    }
  }

  Future<bool> alternarConversaNoFiltro({
    required String filtroId,
    required String conversaId,
  }) async {
    final atualizado = await ChatRecursosExtrasService.alternarConversaNoFiltro(
      filtroId: filtroId,
      conversaId: conversaId,
    );
    if (atualizado == null) return false;
    filtrosPersonalizados = filtrosPersonalizados
        .map((f) => f.id == filtroId ? atualizado : f)
        .toList();
    return true;
  }

  Future<({List<ConversaChat> conversas, ConversaChat? selecionada})>
      alternarFavoritaConversa({
    required ConversaChat conversa,
    required List<ConversaChat> conversas,
    required ConversaChat? conversaSelecionada,
  }) async {
    final novo =
        await ChatRecursosExtrasService.alternarFavoritaConversa(conversa.id);
    final atualizadas = conversas
        .map((item) =>
            item.id == conversa.id ? item.copyWith(favorita: novo) : item)
        .toList();
    final selecionada = conversaSelecionada?.id == conversa.id
        ? conversaSelecionada!.copyWith(favorita: novo)
        : conversaSelecionada;
    return (conversas: atualizadas, selecionada: selecionada);
  }

  List<ConversaChat> obterConversasFiltradas({
    required List<ConversaChat> conversas,
    required List<ConversaChat> todosContatosDisponiveis,
    required bool modoLoja,
    required String? operadorCpf,
    required String? usuarioCpf,
    required Map<String, UsuarioNous> usuariosNousPorCpf,
    UsuarioNous? contaLogada,
  }) {
    final todas = MensageriaBuscaHelper.filtrarConversas(
      conversas: conversas,
      todosContatosDisponiveis: todosContatosDisponiveis,
      termoBusca: termoBusca,
      modoLoja: modoLoja,
      operadorCpf: operadorCpf,
      usuarioCpf: usuarioCpf,
      usuariosNousPorCpf: usuariosNousPorCpf,
    );

    final base = modoLoja
        ? todas
        : todas
            .where((c) =>
                ehSolicitacao(
                  c,
                  modoLoja: modoLoja,
                  meuCpf: usuarioCpf ?? '',
                  contaLogada: contaLogada,
                ) ==
                exibindoSolicitacoes)
            .toList();

    if (exibindoSolicitacoes) return base;
    return MensageriaFiltrosHelper.aplicarFiltro(
      conversas: base,
      tipoFiltro: filtroAtivo,
      filtroPersonalizadoId: filtroPersonalizadoId,
      filtrosPersonalizados: filtrosPersonalizados,
    );
  }
}
