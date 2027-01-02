import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/assinatura_http_helper.dart';
import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/features/chat/services/helpers/chat_identidade_helper.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/outbox_pdv_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/resolvedor_url_rede.dart';

/// Helper HTTP do cliente para consultas sob demanda de histórico completo no SQLite do balcão.
class HistoricoRemotoClienteHelper {
  HistoricoRemotoClienteHelper._();

  static Future<List<PedidoLoja>> consultarPedidosRemotos({
    required String? ipServidor,
    required int? portaServidor,
    required String lojaId,
    required String cpfOperador,
    required String modo,
    int? limite,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
    StatusPedido? status,
    String clienteId = '',
    String clienteNome = '',
    String termo = '',
  }) async {
    if (ipServidor == null || portaServidor == null) return const [];
    HttpClient? client;
    try {
      client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 4);
      final uri = ResolvedorUrlRede.montarUriHttp(
        hostOuIp: ipServidor,
        porta: portaServidor,
        path: '/api/historico/pedidos',
      );
      final req = await client.postUrl(uri);
      req.headers.contentType = ContentType.json;
      final cpfLimpo = cpfOperador.replaceAll(RegExp(r'\D'), '');
      final bodyMap = await AssinaturaRedeService.assinarPayload({
        'lojaId': lojaId,
        'cpfOperador': cpfOperador,
        'modo': modo,
        'limite': limite,
        'offset': offset,
        'dataInicio': dataInicio?.toIso8601String(),
        'dataFim': dataFim?.toIso8601String(),
        'status': status?.name ?? '',
        'clienteId': clienteId,
        'clienteNome': clienteNome,
        'termo': termo,
      }, cpfLimpo);
      final bodyJson = jsonEncode(bodyMap);
      await AssinaturaHttpHelper.assinarRequisicao(
        req,
        cpf: cpfLimpo,
        corpo: bodyJson,
      );
      req.write(bodyJson);
      final resp = await req.close().timeout(const Duration(seconds: 8));
      if (resp.statusCode == HttpStatus.ok) {
        final body = await utf8.decodeStream(resp);
        final json = jsonDecode(body) as Map<String, dynamic>;
        final lista = json['pedidos'] as List<dynamic>? ?? const [];
        return lista
            .whereType<Map<String, dynamic>>()
            .map(PedidoLoja.fromJson)
            .toList();
      }
    } catch (e) {
      debugPrint(
          '[HistoricoRemotoCliente] Erro ao consultar pedidos remotos: $e');
    } finally {
      client?.close(force: true);
    }
    return const [];
  }

  static Future<List<Map<String, dynamic>>> consultarEntidadesRemotas({
    required String? ipServidor,
    required int? portaServidor,
    required String lojaId,
    required String cpfOperador,
    required String entidade,
    int? limite,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
    String? itemId,
    String? cpfFuncionario,
  }) async {
    if (ipServidor == null || portaServidor == null) return const [];
    HttpClient? client;
    try {
      client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 4);
      final uri = ResolvedorUrlRede.montarUriHttp(
        hostOuIp: ipServidor,
        porta: portaServidor,
        path: '/api/historico/entidades',
      );
      final req = await client.postUrl(uri);
      req.headers.contentType = ContentType.json;
      final cpfLimpo = cpfOperador.replaceAll(RegExp(r'\D'), '');
      final bodyMap = await AssinaturaRedeService.assinarPayload({
        'lojaId': lojaId,
        'cpfOperador': cpfOperador,
        'entidade': entidade,
        'limite': limite,
        'offset': offset,
        'dataInicio': dataInicio?.toIso8601String(),
        'dataFim': dataFim?.toIso8601String(),
        'itemId': itemId,
        'cpfFuncionario': cpfFuncionario,
      }, cpfLimpo);
      final bodyJson = jsonEncode(bodyMap);
      await AssinaturaHttpHelper.assinarRequisicao(
        req,
        cpf: cpfLimpo,
        corpo: bodyJson,
      );
      req.write(bodyJson);
      final resp = await req.close().timeout(const Duration(seconds: 8));
      if (resp.statusCode == HttpStatus.ok) {
        final body = await utf8.decodeStream(resp);
        final json = jsonDecode(body) as Map<String, dynamic>;
        final lista = json['itens'] as List<dynamic>? ?? const [];
        return lista.whereType<Map<String, dynamic>>().toList();
      }
    } catch (e) {
      debugPrint(
          '[HistoricoRemotoCliente] Erro ao consultar $entidade remotos: $e');
    } finally {
      client?.close(force: true);
    }
    return const [];
  }

  static Future<bool> enviarCorridaDelivery({
    required String? ipServidor,
    required int? portaServidor,
    required Map<String, dynamic> payload,
    bool enfileirarSeFalhar = true,
  }) async {
    final corridaId = (payload['id'] as String? ?? '').trim();
    final lojaId = (payload['lojaSolicitanteId'] as String? ?? '').trim();
    final cpfAtivo = await ChatIdentidadeHelper.obterCpfLogadoLocal();

    Future<void> enfileirar() async {
      if (!enfileirarSeFalhar) return;
      await OutboxPdvService.enfileirarEvento(
        id: corridaId.isNotEmpty
            ? 'corrida_$corridaId'
            : 'evt_${gerarIdUnico()}',
        entidadeTipo: 'corrida_frete',
        entidadeId: corridaId,
        lojaId: lojaId,
        tipoEvento: 'corrida_frete_atualizada',
        payload: payload,
        cpfOrigem: cpfAtivo,
      );
    }

    if (ipServidor == null || portaServidor == null) {
      await enfileirar();
      return false;
    }

    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
      final uri = ResolvedorUrlRede.montarUriHttp(
        hostOuIp: ipServidor,
        porta: portaServidor,
        path: '/api/delivery/corrida',
      );
      final req = await client.postUrl(uri).timeout(const Duration(seconds: 4));
      req.headers.contentType = ContentType.json;
      final bodyJson = jsonEncode(payload);
      await AssinaturaHttpHelper.assinarRequisicao(
        req,
        cpf: cpfAtivo,
        corpo: bodyJson,
      );
      req.write(bodyJson);
      final resp = await req.close().timeout(const Duration(seconds: 5));
      await resp.drain<void>().timeout(const Duration(seconds: 4));
      final ok = resp.statusCode == HttpStatus.ok;
      if (!ok) await enfileirar();
      return ok;
    } catch (e) {
      debugPrint('[HistoricoRemotoCliente] Erro ao enviar corrida REST: $e');
      await enfileirar();
      return false;
    } finally {
      client?.close(force: true);
    }
  }

  static Future<Map<String, dynamic>?> sincronizarCorridasDelivery({
    required String? ipServidor,
    required int? portaServidor,
    DateTime? desde,
    String? cpfRemetente,
  }) async {
    if (ipServidor == null || portaServidor == null) return null;
    final cpfLimpo = (cpfRemetente ?? '').replaceAll(RegExp(r'\D'), '');
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
      final uri = ResolvedorUrlRede.montarUriHttp(
        hostOuIp: ipServidor,
        porta: portaServidor,
        path: '/api/delivery/sincronizar',
      );
      final bodyStr = jsonEncode({
        'desde': desde?.toUtc().toIso8601String(),
        if (cpfLimpo.length == 11) 'cpf': cpfLimpo,
      });
      final req = await client.postUrl(uri).timeout(const Duration(seconds: 4));
      req.headers.contentType = ContentType.json;
      if (cpfLimpo.length == 11) {
        await AssinaturaHttpHelper.assinarRequisicao(
          req,
          cpf: cpfLimpo,
          corpo: bodyStr,
        );
      }
      req.write(bodyStr);
      final resp = await req.close().timeout(const Duration(seconds: 6));
      if (resp.statusCode == HttpStatus.ok) {
        final body = await utf8
            .decodeStream(resp)
            .timeout(const Duration(seconds: 6));
        return jsonDecode(body) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint(
          '[HistoricoRemotoCliente] Erro ao sincronizar corridas REST: $e');
    } finally {
      client?.close(force: true);
    }
    return null;
  }
}
