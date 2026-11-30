import 'package:flutter/foundation.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/chat/controllers/helpers/mensageria_conversa_ativa_helper.dart';
import 'package:nous/src/features/chat/controllers/helpers/mensageria_inicializacao_helper.dart';
import 'package:nous/src/features/chat/models/conversa_chat.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/chat/services/montador_conversas_chat.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';

/// Retorno tipado da montagem de conversas da Mensageria.
typedef ResultadoMontagemConversas = ({
  List<ConversaChat> conversas,
  List<ConversaChat> todosDisponiveis,
  Map<String, UsuarioNous> usuariosNousPorCpf,
  Map<String, String> titulosCustomizados,
});

/// Contexto compartilhado pelas operações de fluxo da conversa ativa.
class MensageriaContextoFluxo {
  final bool modoLoja;
  final String? lojaId;
  final String? nomeLoja;
  final String? logoLoja;
  final String? operadorNome;
  final String? operadorCpf;
  final String? usuarioNome;
  final String? usuarioCpf;
  final String? usuarioFoto;
  final String idVisualizador;
  final List<ConversaChat> conversas;
  final ConversaChat? Function() getSelecionada;
  final void Function(ConversaChat?) setSelecionada;
  final VoidCallback limparRespondendo;
  final String Function(MensagemChat) resumoMensagem;
  final bool Function() isDisposed;
  final VoidCallback onNotify;

  const MensageriaContextoFluxo({
    required this.modoLoja,
    required this.lojaId,
    required this.nomeLoja,
    required this.logoLoja,
    required this.operadorNome,
    required this.operadorCpf,
    required this.usuarioNome,
    required this.usuarioCpf,
    required this.usuarioFoto,
    required this.idVisualizador,
    required this.conversas,
    required this.getSelecionada,
    required this.setSelecionada,
    required this.limparRespondendo,
    required this.resumoMensagem,
    required this.isDisposed,
    required this.onNotify,
  });
}

/// Helper para orquestrar o fluxo da conversa ativa no controller:
/// abertura/seleção, recarga de mensagens, marcação de leitura e envio.
class MensageriaFluxoConversaHelper {
  const MensageriaFluxoConversaHelper._();

  static Future<void> selecionarOuIniciarConversa({
    required MensageriaContextoFluxo ctx,
    required String convId,
    required String titulo,
    required String subtitulo,
    required String identificador,
    required String foto,
    required bool ehLoja,
    required void Function(ConversaChat) onSelecionarExistente,
    required Future<void> Function(ConversaChat) onMarcarComoLida,
  }) async {
    if (ctx.isDisposed()) return;
    if (MensageriaConversaAtivaHelper.deveIgnorarConversaColetiva(
      ehLoja: ehLoja,
      identificador: identificador,
      convId: convId,
      titulo: titulo,
      idLojaColetiva: PdvProvider.idLojaColetivaNous,
    )) {
      return;
    }

    final index = ctx.conversas.indexWhere((c) => c.id == convId);
    if (index != -1) {
      onSelecionarExistente(ctx.conversas[index]);
      return;
    }

    final ehConvLojaUsuario =
        convId.startsWith('loja_') && convId.contains('_usuario_');
    final lojaIdResolvido = MensageriaConversaAtivaHelper.resolverLojaIdConversa(
      convId: convId,
      modoLoja: ctx.modoLoja,
      lojaId: ctx.lojaId,
      ehLoja: ehLoja,
      identificador: identificador,
    );

    final novaConversaOtimista =
        MensageriaConversaAtivaHelper.montarConversaOtimista(
      convId: convId,
      titulo: titulo,
      subtitulo: subtitulo,
      identificador: identificador,
      foto: foto,
      ehLoja: ehLoja,
      ehConvLojaUsuario: ehConvLojaUsuario,
      lojaIdResolvido: lojaIdResolvido,
    );

    ctx.setSelecionada(novaConversaOtimista);
    ChatService.idConversaAtiva = convId;
    ctx.conversas.insert(0, novaConversaOtimista);
    ctx.onNotify();

    MensageriaConversaAtivaHelper.iniciarPersistenciaConversaNova(
      convId: convId,
      titulo: titulo,
      subtitulo: subtitulo,
      identificador: identificador,
      foto: foto,
      ehLoja: ehLoja,
      ehConvLojaUsuario: ehConvLojaUsuario,
      modoLoja: ctx.modoLoja,
      lojaId: ctx.lojaId,
      lojaIdResolvido: lojaIdResolvido,
      usuarioCpf: ctx.usuarioCpf,
      idVisualizador: ctx.idVisualizador,
      resumoMensagem: ctx.resumoMensagem,
      isDisposed: ctx.isDisposed,
      onConversaHidratada: (conversa) {
        final i = ctx.conversas.indexWhere((c) => c.id == convId);
        if (i != -1) ctx.conversas[i] = conversa;
        if (ctx.getSelecionada()?.id == convId) {
          ctx.setSelecionada(conversa);
        }
        ctx.onNotify();
      },
      onMarcarComoLida: onMarcarComoLida,
    );
  }

  static void selecionarConversa({
    required MensageriaContextoFluxo ctx,
    required ConversaChat? c,
  }) {
    final selecionadaAtual = ctx.getSelecionada();
    if (selecionadaAtual?.id != c?.id) {
      ctx.limparRespondendo();
    }
    if (c == null) {
      ctx.setSelecionada(null);
      ChatService.idConversaAtiva = null;
      MensageriaConversaAtivaHelper.salvarUltimaConversaAberta(
        convId: '',
        modoLoja: ctx.modoLoja,
        lojaId: ctx.lojaId,
        usuarioCpf: ctx.usuarioCpf,
      );
      ctx.onNotify();
      return;
    }

    final conversaAtualizada =
        MensageriaConversaAtivaHelper.prepararConversaSelecionada(
      nova: c,
      selecionadaAtual: selecionadaAtual,
    );
    ctx.setSelecionada(conversaAtualizada);
    ChatService.idConversaAtiva = c.id;

    final idx = ctx.conversas.indexWhere((item) => item.id == c.id);
    if (idx != -1) {
      ctx.conversas[idx] = conversaAtualizada;
    } else {
      ctx.conversas.insert(0, conversaAtualizada);
    }
    ctx.onNotify();

    MensageriaConversaAtivaHelper.sincronizarAberturaConversa(
      conversa: conversaAtualizada,
      estavaNaLista: idx != -1,
      modoLoja: ctx.modoLoja,
      lojaId: ctx.lojaId,
      usuarioCpf: ctx.usuarioCpf,
      idVisualizador: ctx.idVisualizador,
      resumoMensagem: ctx.resumoMensagem,
      deveAplicar: () => !ctx.isDisposed() && ctx.getSelecionada()?.id == c.id,
      onMensagensCarregadas: (comMsgs) {
        ctx.setSelecionada(comMsgs);
        final i = ctx.conversas.indexWhere((item) => item.id == c.id);
        if (i != -1) ctx.conversas[i] = comMsgs;
        ctx.onNotify();
      },
    );
  }

  static Future<void> recarregarMensagensConversaAtiva({
    required MensageriaContextoFluxo ctx,
  }) async {
    final atual = ctx.getSelecionada();
    if (ctx.isDisposed() || atual == null) return;
    final convId = atual.id;
    try {
      final msgs = await ChatService.carregarMensagens(
        convId,
        idVisualizador: ctx.idVisualizador,
      );
      final selecionadaAgora = ctx.getSelecionada();
      if (ctx.isDisposed() || selecionadaAgora?.id != convId) return;

      final comMsgs = MensageriaConversaAtivaHelper.mesclarMensagensRecarregadas(
        conversaAtual: selecionadaAgora!,
        msgsBanco: msgs,
        resumoMensagem: ctx.resumoMensagem,
      );
      if (comMsgs == null) return;

      ctx.setSelecionada(comMsgs);
      final i = ctx.conversas.indexWhere((item) => item.id == convId);
      if (i != -1) {
        ctx.conversas[i] = comMsgs;
      }
      ctx.onNotify();
    } catch (_) {}
  }

  static Future<void> marcarComoLida({
    required MensageriaContextoFluxo ctx,
    required ConversaChat conversa,
  }) async {
    final res = await MensageriaConversaAtivaHelper.marcarConversaComoLida(
      conversa: conversa,
      conversas: ctx.conversas,
      selecionadaAtual: ctx.getSelecionada(),
      idVisualizador: ctx.idVisualizador,
      isDisposed: ctx.isDisposed,
    );
    if (ctx.isDisposed() || !res.alterou) return;
    ctx.setSelecionada(res.selecionada);
    ctx.onNotify();
  }

  static void enviarMensagem({
    required MensageriaContextoFluxo ctx,
    required MensagemChat? mensagemRespondendo,
    required String texto,
    required String tipo,
    required String caminhoAnexo,
    required String nomeAnexo,
    required int tamanhoAnexo,
    required String pedidoId,
    required String dadosPedidoJson,
    required AuthProvider auth,
  }) {
    final selecionada = ctx.getSelecionada();
    if (selecionada == null) return;
    MensageriaConversaAtivaHelper.enviarMensagemComConfirmacao(
      conversaSelecionada: selecionada,
      conversas: ctx.conversas,
      mensagemRespondendo: mensagemRespondendo,
      texto: texto,
      tipo: tipo,
      caminhoAnexo: caminhoAnexo,
      nomeAnexo: nomeAnexo,
      tamanhoAnexo: tamanhoAnexo,
      pedidoId: pedidoId,
      dadosPedidoJson: dadosPedidoJson,
      modoLoja: ctx.modoLoja,
      lojaId: ctx.lojaId,
      nomeLoja: ctx.nomeLoja,
      logoLoja: ctx.logoLoja,
      operadorNome: ctx.operadorNome,
      operadorCpf: ctx.operadorCpf,
      usuarioNome: ctx.usuarioNome,
      usuarioCpf: ctx.usuarioCpf,
      usuarioFoto: ctx.usuarioFoto,
      auth: auth,
      resumoMensagem: ctx.resumoMensagem,
      isDisposed: ctx.isDisposed,
      getConversaSelecionada: ctx.getSelecionada,
      onConversaAtualizada: (c) {
        ctx.setSelecionada(c);
        ctx.onNotify();
      },
    );
  }

  static Future<void> executarRecargaConversas({
    required MensageriaContextoFluxo ctx,
    required AuthProvider auth,
    required PdvProvider pdv,
    required bool manterSelecionada,
    required bool Function() versaoInvalida,
    required void Function(String?) setUsuarioCpf,
    required void Function(
      ResultadoMontagemConversas resultado,
      ConversaChat? selecionada,
    ) onAplicarResultado,
  }) async {
    if (ctx.isDisposed()) return;
    try {
      final cpfResolvido =
          await MensageriaInicializacaoHelper.resolverCpfUsuario(
        auth: auth,
        pdv: pdv,
        usuarioCpf: ctx.usuarioCpf,
        deveCancelar: () => ctx.isDisposed() || versaoInvalida(),
      );
      setUsuarioCpf(cpfResolvido);
      if (ctx.isDisposed() || versaoInvalida()) return;

      final selecionadaAtual = ctx.getSelecionada();
      final resultado = await MontadorConversasChat.montarConversas(
        auth: auth,
        pdv: pdv,
        modoLoja: ctx.modoLoja,
        lojaId: ctx.lojaId,
        operadorCpf: ctx.operadorCpf,
        usuarioCpf: cpfResolvido,
        conversaSelecionada: selecionadaAtual,
      );
      if (ctx.isDisposed() || versaoInvalida()) return;

      ConversaChat? selecionadaReconciliada = selecionadaAtual;
      if (manterSelecionada && selecionadaAtual != null) {
        selecionadaReconciliada =
            MensageriaConversaAtivaHelper.reconciliarSelecionadaAposRecarga(
          conversas: resultado.conversas,
          selecionadaAtual: selecionadaAtual,
          idVisualizador: ctx.idVisualizador,
        );
      }

      onAplicarResultado(resultado, selecionadaReconciliada);
      ctx.onNotify();
    } catch (e) {
      debugPrint('[MensageriaController] Erro ao recarregar conversas: $e');
    }
  }
}
