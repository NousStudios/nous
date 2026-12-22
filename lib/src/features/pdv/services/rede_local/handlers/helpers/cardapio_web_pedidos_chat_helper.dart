import 'dart:io';

import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/core/utils/json_isolate_utils.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/rede_local/seguranca_servidor_relay.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Helper modular para acompanhamento de pedidos, histórico autorizado por token
/// e chat provisório por pedido no Catálogo Web (isolado por `lojaId`).
class CardapioWebPedidosChatHelper {
  CardapioWebPedidosChatHelper._();

  static String conversaIdParaPedido(String pedidoId) => 'web_$pedidoId';
  static String remetenteIdParaPedido(String pedidoId) => 'cliweb_$pedidoId';

  static PedidoLoja? _localizarPedidoAutorizado(
    Loja loja,
    String pedidoId,
    String token,
  ) {
    final pid = pedidoId.trim();
    final tok = token.trim();
    if (pid.isEmpty || tok.isEmpty) return null;
    for (final p in loja.pedidosLoja) {
      if (p.id == pid && p.tokenWeb.isNotEmpty && p.tokenWeb == tok) {
        return p;
      }
    }
    return null;
  }

  static Map<String, dynamic> serializarResumoPedido(PedidoLoja p) {
    return {
      'pedidoId': p.id,
      'numero': p.numero,
      'status': p.status.name,
      'dataHora': p.dataHora.toIso8601String(),
      'valor': p.valor,
      'frete': p.frete,
      'troco': p.troco,
      'formaPagamento': p.formaPagamento,
      'comentario': p.comentario,
      'produtoNome': p.produtoNome,
      'comanda': p.comanda,
      'motivoCancelamento': p.motivoCancelamento,
      'itens': p.itens
          .map(
            (it) => {
              'itemId': it.itemId,
              'categoriaId': it.categoriaId ?? '',
              'nome': it.nomeItem,
              'quantidade': it.quantidade,
              'precoBase': it.precoItem + it.precoCategoria,
              'comentario': it.observacao,
              'opcoes': it.acompanhamentos
                  .map(
                    (ac) => {
                      'opcaoId': ac.itemId,
                      'nome': ac.nomeItem,
                      'precoAdicional': ac.precoItem,
                    },
                  )
                  .toList(),
            },
          )
          .toList(),
    };
  }

  /// `GET /api/web/pedido/status?pedidoId=...&token=...`
  static Future<bool> atenderStatusPedido(
    HttpRequest request, {
    required Loja? loja,
  }) async {
    if (loja == null) {
      ServidorRedeLocal.responderJson(
        request,
        {'sucesso': false, 'mensagem': 'Loja indisponível.'},
        statusCode: HttpStatus.notFound,
      );
      return true;
    }

    final pedidoId = request.uri.queryParameters['pedidoId'] ?? '';
    final token = request.uri.queryParameters['token'] ?? '';
    final pedido = _localizarPedidoAutorizado(loja, pedidoId, token);
    if (pedido == null) {
      ServidorRedeLocal.responderJson(
        request,
        {'sucesso': false, 'mensagem': 'Pedido não encontrado ou token inválido.'},
        statusCode: HttpStatus.notFound,
      );
      return true;
    }

    ServidorRedeLocal.responderJson(request, {
      'sucesso': true,
      'pedido': serializarResumoPedido(pedido),
    });
    return true;
  }

  /// `POST /api/web/pedidos/historico`
  /// Recebe `{ itens: [{ pedidoId, token }] }` e retorna apenas os pedidos válidos.
  static Future<bool> atenderHistoricoPedidos(
    HttpRequest request, {
    required Loja? loja,
  }) async {
    try {
      if (loja == null) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'mensagem': 'Loja indisponível.'},
          statusCode: HttpStatus.notFound,
        );
        return true;
      }

      final body = await SegurancaServidorRelay.lerBodyTextoComLimite(request);
      if (body == null) return true;
      final dados = await decodificarJsonMapaSeguro(body);
      final itensRaw = dados['itens'] as List<dynamic>? ?? const [];

      final encontrados = <Map<String, dynamic>>[];
      for (final raw in itensRaw) {
        if (raw is! Map) continue;
        final pid = raw['pedidoId']?.toString() ?? '';
        final tok = raw['token']?.toString() ?? '';
        final pedido = _localizarPedidoAutorizado(loja, pid, tok);
        if (pedido != null) {
          encontrados.add(serializarResumoPedido(pedido));
        }
      }

      encontrados.sort((a, b) {
        final da = DateTime.tryParse(a['dataHora']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final db = DateTime.tryParse(b['dataHora']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return db.compareTo(da);
      });

      ServidorRedeLocal.responderJson(request, {
        'sucesso': true,
        'pedidos': encontrados,
      });
      return true;
    } catch (e) {
      ServidorRedeLocal.responderJson(
        request,
        {'sucesso': false, 'mensagem': 'Erro ao carregar histórico: $e'},
        statusCode: HttpStatus.badRequest,
      );
      return true;
    }
  }

  /// `GET /api/web/pedido/mensagens?pedidoId=...&token=...`
  static Future<bool> atenderListarMensagens(
    HttpRequest request, {
    required Loja? loja,
  }) async {
    if (loja == null) {
      ServidorRedeLocal.responderJson(
        request,
        {'sucesso': false, 'mensagem': 'Loja indisponível.'},
        statusCode: HttpStatus.notFound,
      );
      return true;
    }

    final pedidoId = request.uri.queryParameters['pedidoId'] ?? '';
    final token = request.uri.queryParameters['token'] ?? '';
    final pedido = _localizarPedidoAutorizado(loja, pedidoId, token);
    if (pedido == null) {
      ServidorRedeLocal.responderJson(
        request,
        {'sucesso': false, 'mensagem': 'Pedido não encontrado ou token inválido.'},
        statusCode: HttpStatus.notFound,
      );
      return true;
    }

    final conversaId = conversaIdParaPedido(pedido.id);
    final remetenteWebId = remetenteIdParaPedido(pedido.id);
    final msgs = await ChatService.carregarMensagens(
      conversaId,
      idVisualizador: remetenteWebId,
      limite: 120,
    );

    final saida = msgs
        .where((m) => !m.excluido)
        .map(
          (m) => {
            'id': m.id,
            'texto': m.texto,
            'dataHora': m.dataHora.toIso8601String(),
            'enviadaPeloCliente': m.remetenteId == remetenteWebId,
            'autorNome': m.remetenteNome.isNotEmpty
                ? m.remetenteNome
                : (m.remetenteId == remetenteWebId
                    ? pedido.clienteNome
                    : loja.nome),
          },
        )
        .toList();

    ServidorRedeLocal.responderJson(request, {
      'sucesso': true,
      'statusPedido': pedido.status.name,
      'motivoCancelamento': pedido.motivoCancelamento,
      'mensagens': saida,
    });
    return true;
  }

  /// `POST /api/web/pedido/mensagem`
  /// Recebe `{ pedidoId, token, texto }` e entrega no chat da loja (`lojaId`).
  static Future<bool> atenderEnviarMensagem(
    HttpRequest request, {
    required Loja? loja,
    required ServidorRedeLocal servidor,
  }) async {
    try {
      if (loja == null) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'mensagem': 'Loja indisponível.'},
          statusCode: HttpStatus.notFound,
        );
        return true;
      }

      final body = await SegurancaServidorRelay.lerBodyTextoComLimite(request);
      if (body == null) return true;
      final dados = await decodificarJsonMapaSeguro(body);

      final pedidoId = (dados['pedidoId']?.toString() ?? '').trim();
      final token = (dados['token']?.toString() ?? '').trim();
      final texto = (dados['texto']?.toString() ?? '').trim();

      if (texto.isEmpty) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'mensagem': 'Digite uma mensagem.'},
          statusCode: HttpStatus.badRequest,
        );
        return true;
      }
      if (texto.length > 1000) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'mensagem': 'Mensagem muito longa (máx. 1000 caracteres).'},
          statusCode: HttpStatus.badRequest,
        );
        return true;
      }

      final pedido = _localizarPedidoAutorizado(loja, pedidoId, token);
      if (pedido == null) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'mensagem': 'Pedido não encontrado ou token inválido.'},
          statusCode: HttpStatus.notFound,
        );
        return true;
      }

      final conversaId = conversaIdParaPedido(pedido.id);
      final remetenteWebId = remetenteIdParaPedido(pedido.id);
      final numeroFmt = pedido.numero.toString().padLeft(4, '0');
      final tituloConversa = pedido.clienteNome.trim().isNotEmpty
          ? '${pedido.clienteNome} • #$numeroFmt'
          : 'Cliente Web • #$numeroFmt';

      await ChatService.obterOuCriarConversa(
        id: conversaId,
        titulo: tituloConversa,
        subtitulo: 'Catálogo Web • Pedido #$numeroFmt',
        identificador: remetenteWebId,
        ehLoja: false,
        lojaId: loja.id,
        participantesIds: [remetenteWebId, loja.id],
      );

      final agora = RelogioRedeService.agora();
      final msg = MensagemChat(
        id: 'webmsg_${agora.millisecondsSinceEpoch}_${gerarIdUnico()}',
        conversaId: conversaId,
        remetenteId: remetenteWebId,
        remetenteNome: pedido.clienteNome.trim().isNotEmpty
            ? pedido.clienteNome
            : 'Cliente Web',
        destinatarioId: loja.id,
        texto: texto,
        dataHora: agora,
        enviadaPorMim: false,
        tipo: 'texto',
        pedidoId: pedido.id,
        statusEnvio: 'entregue',
        entregue: true,
        atualizadaEm: agora.toUtc(),
      );

      await ChatService.salvarMensagem(msg, originadaDaRede: true);
      servidor.notificarTodos({
        'tipo': 'mensagem_chat',
        'lojaId': loja.id,
        'conversaId': conversaId,
        'mensagem': msg.toJson(),
      });

      ServidorRedeLocal.responderJson(request, {
        'sucesso': true,
        'mensagem': {
          'id': msg.id,
          'texto': msg.texto,
          'dataHora': msg.dataHora.toIso8601String(),
          'enviadaPeloCliente': true,
          'autorNome': msg.remetenteNome,
        },
      });
      return true;
    } catch (e) {
      ServidorRedeLocal.responderJson(
        request,
        {'sucesso': false, 'mensagem': 'Erro ao enviar mensagem: $e'},
        statusCode: HttpStatus.badRequest,
      );
      return true;
    }
  }
}
