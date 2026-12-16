import 'dart:io';

import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/autorizador_loja_balcao.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/financeiro_periodo_servidor_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/roteador_loja_mutacao_http_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/roteador_loja_snapshot_http_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/roteador_operacoes_pdv_http_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/seguranca_servidor_relay.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Roteador responsável pelos endpoints REST de Loja, Pedidos, Estoque e Mesas no Servidor Local.
class RoteadorLojaPedidos {
  RoteadorLojaPedidos._();

  static Future<bool> verificarAutorizacaoEAssinatura(
    HttpRequest request,
    Loja lojaAtual,
    Map<String, dynamic> dados, {
    bool permitirNaoMembroSePedidoNovo = false,
    PedidoLoja? pedido,
    String? permissaoExigida,
  }) async {
    final viaTunel = SegurancaServidorRelay.veioViaTunel(request);
    final ehMembro = AutorizadorLojaBalcao.remetenteHttpAutorizado(
      request,
      lojaAtual,
      exigirIdentificacao: viaTunel,
    );
    if (!ehMembro) {
      final podeAutoatendimento = permitirNaoMembroSePedidoNovo &&
          pedido != null &&
          pedido.status == StatusPedido.novo &&
          !pedido.quitado &&
          pedido.valorPago <= 0.0;
      if (!podeAutoatendimento) {
        ServidorRedeLocal.responderJson(
          request,
          {
            'sucesso': false,
            'mensagem':
                'Apenas membros autorizados podem executar esta operação na loja.',
          },
          statusCode: HttpStatus.forbidden,
        );
        return false;
      }
    }

    if (permissaoExigida != null &&
        permissaoExigida.isNotEmpty &&
        !AutorizadorLojaBalcao.remetenteTemPermissao(
          request,
          lojaAtual,
          permissaoExigida,
          exigirIdentificacao: viaTunel,
        )) {
      ServidorRedeLocal.responderJson(
        request,
        {
          'sucesso': false,
          'mensagem': 'Seu papel na loja não tem permissão para esta operação.',
        },
        statusCode: HttpStatus.forbidden,
      );
      return false;
    }

    final temAssinatura =
        (dados['assinaturaEd25519'] as String? ?? '').trim().isNotEmpty ||
            AssinaturaRedeService.temAssinaturaParcial(dados);
    if (temAssinatura || viaTunel) {
      if (!AssinaturaRedeService.assinanteConfereComRemetente(
        dados,
        request.headers.value('x-cpf-remetente'),
      )) {
        ServidorRedeLocal.responderJson(
          request,
          {
            'sucesso': false,
            'mensagem': 'CPF assinante diverge do remetente declarado.',
          },
          statusCode: HttpStatus.forbidden,
        );
        return false;
      }
      final integra = await AssinaturaRedeService.verificarPayload(
        dados,
        exigirAssinatura: viaTunel,
        exigirChavePublica: viaTunel,
      );
      if (!integra) {
        ServidorRedeLocal.responderJson(
          request,
          {
            'sucesso': false,
            'mensagem': 'Assinatura Ed25519 inválida ou adulterada.',
          },
          statusCode: HttpStatus.forbidden,
        );
        return false;
      }
    }

    return true;
  }

  static Future<bool> atender(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
    final path = request.uri.path;
    final method = request.method;

    if (path == '/api/loja/financeiro_periodo' && method == 'GET') {
      return FinanceiroPeriodoServidorHelper.atender(
        request,
        servidor: servidor,
      );
    }
    if (path == '/api/loja' && method == 'GET') {
      return RoteadorLojaSnapshotHttpHelper.atenderGetLoja(
        request,
        servidor: servidor,
      );
    }
    if (path == '/api/loja/atualizar' && method == 'POST') {
      return RoteadorLojaMutacaoHttpHelper.atenderAtualizar(
        request,
        servidor: servidor,
      );
    }
    if (path == '/api/loja/sair' && method == 'POST') {
      return RoteadorLojaMutacaoHttpHelper.atenderSair(
        request,
        servidor: servidor,
      );
    }
    if (path == '/api/pedidos/reconciliar' && method == 'POST') {
      return RoteadorOperacoesPdvHttpHelper.atenderReconciliarPedidos(
        request,
        servidor: servidor,
      );
    }
    if (path == '/api/pedido' && method == 'POST') {
      return RoteadorOperacoesPdvHttpHelper.atenderPedido(
        request,
        servidor: servidor,
      );
    }
    if (path == '/api/movimento_estoque' && method == 'POST') {
      return RoteadorOperacoesPdvHttpHelper.atenderMovimentoEstoque(
        request,
        servidor: servidor,
      );
    }
    if (path == '/api/mesa' && method == 'POST') {
      return RoteadorOperacoesPdvHttpHelper.atenderMesa(
        request,
        servidor: servidor,
      );
    }

    return false;
  }
}
