import 'dart:convert';
import 'dart:io';

import 'package:nous/src/core/utils/json_isolate_utils.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/loja/acoes_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/movimentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pagamentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/turnos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/autorizador_loja_balcao.dart';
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
    if (request.connectionInfo?.remoteAddress.isLoopback ?? false) {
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
      final body = await utf8.decodeStream(request);
      final dados = await decodificarJsonMapaSeguro(body);
      final lojaIdAlvo = (dados['lojaId'] as String? ?? '').trim();
      final cpfOperador = (dados['cpfOperador'] as String? ?? '').trim();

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
