import 'dart:io';

import 'package:nous/src/core/services/assinatura_http_helper.dart';
import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/core/utils/json_isolate_utils.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/pdv/models/cargo_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/loja/acoes_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/movimentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pagamentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/turnos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/autorizador_loja_balcao.dart';
import 'package:nous/src/features/pdv/services/rede_local/seguranca_servidor_relay.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Roteador responsável por consultas sob demanda de histórico completo no SQLite do balcão
/// para terminais/celulares autenticados como membros ou donos da loja.
class RoteadorHistoricoRemoto {
  RoteadorHistoricoRemoto._();

  static bool _operadorAutorizado(
    HttpRequest request,
    Loja loja,
    ServidorRedeLocal servidor,
    String cpfOperador,
  ) {
    if (AssinaturaHttpHelper.ehLoopbackDireto(request)) {
      return true;
    }
    final cpfLimpo = ChatService.normalizarCpf(cpfOperador);
    if (cpfLimpo.length != 11) return false;

    if (ChatService.normalizarCpf(loja.cpfDonoOriginal) == cpfLimpo) {
      return true;
    }
    if (loja.membros.any((m) => ChatService.normalizarCpf(m.cpf) == cpfLimpo)) {
      return true;
    }

    final cpfBalcao = servidor.authProvider?.contaAtual?.cpf ??
        servidor.pdvProvider?.cpfAtual ??
        '';
    return cpfBalcao.isNotEmpty &&
        ChatService.normalizarCpf(cpfBalcao) == cpfLimpo;
  }

  static DateTime? _parseData(dynamic raw) {
    if (raw is! String || raw.trim().isEmpty) return null;
    return DateTime.tryParse(raw.trim());
  }

  static Future<bool> atender(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
    final path = request.uri.path;
    if (request.method != 'POST') return false;
    if (path != '/api/historico/pedidos' &&
        path != '/api/historico/entidades') {
      return false;
    }

    try {
      final body = await SegurancaServidorRelay.lerBodyTextoComLimite(request);
      if (body == null) return true;
      final dados = await decodificarJsonMapaSeguro(body);
      final lojaIdAlvo = (dados['lojaId'] as String? ?? '').trim();
      final cpfBody = ChatService.normalizarCpf(dados['cpfOperador'] as String? ?? '');
      final viaTunel = AssinaturaHttpHelper.veioViaTunel(request);
      final ehLoopback = AssinaturaHttpHelper.ehLoopbackDireto(request);

      final authHttp = await AssinaturaHttpHelper.verificarRequisicao(
        request,
        corpo: body,
        exigirAssinatura: viaTunel || !ehLoopback,
        exigirChavePublica: viaTunel,
        cpfEsperado: cpfBody.length == 11 ? cpfBody : null,
      );
      final temAssinaturaPayload =
          (dados['assinaturaEd25519'] as String? ?? '').trim().isNotEmpty ||
              AssinaturaRedeService.temAssinaturaParcial(dados);

      // Aceita autenticação HTTP Ed25519 OU assinatura Ed25519 válida no payload (legado).
      if (!authHttp.autorizado && !temAssinaturaPayload) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'erro': authHttp.motivo},
          statusCode: authHttp.statusErro,
        );
        return true;
      }

      if (temAssinaturaPayload) {
        final okPayload = AssinaturaRedeService.assinanteConfereComRemetente(
              dados,
              request.headers.value('x-cpf-remetente') ?? cpfBody,
            ) &&
            await AssinaturaRedeService.verificarPayload(
              dados,
              exigirAssinatura: viaTunel || !ehLoopback,
            );
        if (!okPayload) {
          ServidorRedeLocal.responderJson(
            request,
            {
              'sucesso': false,
              'erro': 'Assinatura Ed25519 inválida para consulta de histórico.',
            },
            statusCode: HttpStatus.forbidden,
          );
          return true;
        }
      }

      final cpfOperador = authHttp.cpfRemetente.length == 11
          ? authHttp.cpfRemetente
          : cpfBody;

      final lojaAtual = AutorizadorLojaBalcao.obterLojaHospedada(
        lojaIdBruto: lojaIdAlvo,
        lojaAtiva: servidor.lojaAtiva,
        pdvProvider: servidor.pdvProvider,
        cpfOperadorBalcao: servidor.authProvider?.contaAtual?.cpf,
      );
      if (lojaAtual == null) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'erro': 'Loja não encontrada neste balcão.'},
          statusCode: HttpStatus.notFound,
        );
        return true;
      }

      if (!_operadorAutorizado(request, lojaAtual, servidor, cpfOperador)) {
        ServidorRedeLocal.responderJson(
          request,
          {
            'sucesso': false,
            'erro': 'Acesso restrito a membros autorizados da loja.',
          },
          statusCode: HttpStatus.forbidden,
        );
        return true;
      }

      final dataInicio = _parseData(dados['dataInicio']);
      final dataFim = _parseData(dados['dataFim']);
      final limiteBruto = dados['limite'];
      final int? limite =
          limiteBruto is num ? limiteBruto.toInt() : null;
      final offset = (dados['offset'] as num?)?.toInt() ?? 0;

      if (path == '/api/historico/pedidos') {
        if (!ehLoopback &&
            !AutorizadorLojaBalcao.cpfTemPermissao(
              cpfOperador,
              lojaAtual,
              PermissaoLojaConst.usarFinanceiro,
            )) {
          ServidorRedeLocal.responderJson(
            request,
            {
              'sucesso': false,
              'erro':
                  'Seu papel na loja não tem permissão para consultar histórico completo de pedidos.',
            },
            statusCode: HttpStatus.forbidden,
          );
          return true;
        }
        final modo = (dados['modo'] as String? ?? 'paginado').trim();
        final List<PedidoLoja> pedidos;

        if (modo == 'cliente') {
          pedidos = await PedidosRepositorioLoja.carregarPorCliente(
            lojaId: lojaAtual.id,
            clienteId: (dados['clienteId'] as String? ?? '').trim(),
            clienteNome: (dados['clienteNome'] as String? ?? '').trim(),
          );
        } else if (modo == 'busca') {
          pedidos = await PedidosRepositorioLoja.buscarPorTermo(
            lojaId: lojaAtual.id,
            termo: (dados['termo'] as String? ?? '').trim(),
            limite: limite ?? 120,
            dataInicio: dataInicio,
          );
        } else {
          final statusNome = (dados['status'] as String? ?? '').trim();
          final status = statusNome.isNotEmpty
              ? StatusPedido.values
                  .where((s) => s.name == statusNome)
                  .firstOrNull
              : null;
          pedidos = await PedidosRepositorioLoja.carregarPaginado(
            lojaId: lojaAtual.id,
            limite: limite,
            offset: offset,
            dataInicio: dataInicio,
            dataFim: dataFim,
            status: status,
          );
        }

        ServidorRedeLocal.responderJson(request, {
          'sucesso': true,
          'pedidos': pedidos.map((p) => p.toJson()).toList(),
        });
        return true;
      }

      final entidade = (dados['entidade'] as String? ?? '').trim();
      if (!ehLoopback &&
          (entidade == 'pagamentos' || entidade == 'turnos') &&
          !AutorizadorLojaBalcao.cpfTemPermissao(
            cpfOperador,
            lojaAtual,
            PermissaoLojaConst.usarFinanceiro,
          )) {
        ServidorRedeLocal.responderJson(
          request,
          {
            'sucesso': false,
            'erro': 'Seu papel na loja não tem permissão para consultar histórico financeiro.',
          },
          statusCode: HttpStatus.forbidden,
        );
        return true;
      }
      List<Map<String, dynamic>> itens = const [];
      switch (entidade) {
        case 'movimentos':
          final lista = await MovimentosRepositorioLoja.carregarPaginado(
            lojaId: lojaAtual.id,
            limite: limite,
            offset: offset,
            dataInicio: dataInicio,
            dataFim: dataFim,
            itemId: (dados['itemId'] as String?)?.trim(),
          );
          itens = lista.map((e) => e.toJson()).toList();
          break;
        case 'pagamentos':
          final lista = await PagamentosRepositorioLoja.carregarPaginado(
            lojaId: lojaAtual.id,
            limite: limite,
            offset: offset,
            dataInicio: dataInicio,
            dataFim: dataFim,
            cpfFuncionario: (dados['cpfFuncionario'] as String?)?.trim(),
          );
          itens = lista.map((e) => e.toJson()).toList();
          break;
        case 'turnos':
          final lista = await TurnosRepositorioLoja.carregarPaginado(
            lojaId: lojaAtual.id,
            limite: limite,
            offset: offset,
            dataInicio: dataInicio,
            dataFim: dataFim,
          );
          itens = lista.map((e) => e.toJson()).toList();
          break;
        case 'acoes':
          final lista = await AcoesRepositorioLoja.carregarPaginado(
            lojaId: lojaAtual.id,
            limite: limite,
            offset: offset,
            dataInicio: dataInicio,
            dataFim: dataFim,
          );
          itens = lista.map((e) => e.toJson()).toList();
          break;
        default:
          ServidorRedeLocal.responderJson(
            request,
            {'sucesso': false, 'erro': 'Entidade desconhecida: $entidade'},
            statusCode: HttpStatus.badRequest,
          );
          return true;
      }

      ServidorRedeLocal.responderJson(request, {
        'sucesso': true,
        'itens': itens,
      });
      return true;
    } catch (e) {
      ServidorRedeLocal.responderJson(
        request,
        {'sucesso': false, 'erro': e.toString()},
        statusCode: HttpStatus.badRequest,
      );
      return true;
    }
  }
}
