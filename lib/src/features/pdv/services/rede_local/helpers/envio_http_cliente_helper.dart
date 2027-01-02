import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/chat/services/helpers/chat_identidade_helper.dart';
import 'package:nous/src/features/pdv/models/dispositivo_loja_info.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/outbox_pdv_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/delta_loja_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/resolvedor_url_rede.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/sincronizador_usuarios_rede.dart';
import 'package:nous/src/features/timeline/services/timeline_service.dart';

/// Encapsula despachos HTTP pontuais, debounce de atualização de loja,
/// reconciliação de pedidos e consultas auxiliares do cliente na rede local.
class EnvioHttpClienteHelper {
  Timer? _timerDebounceEnvioLoja;
  Completer<bool>? _completerDebounceEnvioLoja;

  void cancelarDebounceEnvioLoja() {
    _timerDebounceEnvioLoja?.cancel();
    _timerDebounceEnvioLoja = null;
    if (_completerDebounceEnvioLoja != null &&
        !_completerDebounceEnvioLoja!.isCompleted) {
      _completerDebounceEnvioLoja!.complete(false);
    }
    _completerDebounceEnvioLoja = null;
  }

  /// Envia a atualização completa da loja realizada neste terminal para o servidor balcão.
  Future<bool> enviarLojaAtualizada({
    required Loja loja,
    required String? ipServidor,
    required int? portaServidor,
    required bool conectado,
    required bool aplicandoAtualizacaoRemota,
    required PdvProvider? pdvProvider,
    required Future<Loja> Function(Loja) prepararLojaComUploads,
    bool imediato = false,
  }) async {
    if (aplicandoAtualizacaoRemota) {
      return false;
    }
    if (ipServidor == null || portaServidor == null || !conectado) {
      await _enfileirarLojaOutbox(loja);
      return false;
    }

    cancelarDebounceEnvioLoja();

    Future<bool> executarEnvio() async {
      HttpClient? client;
      try {
        final lojaParaEnvio = await prepararLojaComUploads(
          DeltaLojaHelper.compactarParaRede(loja),
        );

        client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
        final request = await client
            .postUrl(
              ResolvedorUrlRede.montarUriHttp(
                hostOuIp: ipServidor,
                porta: portaServidor,
                caminho: '/api/loja/atualizar',
              ),
            )
            .timeout(const Duration(seconds: 15));
        request.headers.contentType = ContentType.json;
        final cpfRem = (pdvProvider?.cpfAtual ?? '').replaceAll(RegExp(r'\D'), '');
        if (cpfRem.isNotEmpty) {
          request.headers.set('x-cpf-remetente', cpfRem);
        }
        final corpo = cpfRem.length == 11
            ? await AssinaturaRedeService.assinarPayload(
                lojaParaEnvio.toJson(),
                cpfRem,
              )
            : lojaParaEnvio.toJson();
        request.write(jsonEncode(corpo));
        final response = await request.close().timeout(const Duration(seconds: 15));
        await response.drain<void>().timeout(const Duration(seconds: 5));
        final ok = response.statusCode == HttpStatus.ok;
        debugPrint(
          '[ClienteRedeLocal] Sincronização da loja "${loja.nome}" enviada ao balcão: '
          '${ok ? "Sucesso" : "Falha (${response.statusCode})"}',
        );
        if (!ok) {
          await _enfileirarLojaOutbox(loja);
        }
        return ok;
      } catch (e) {
        debugPrint('[ClienteRedeLocal] Erro ao enviar atualização da loja ao servidor: $e');
        await _enfileirarLojaOutbox(loja);
        return false;
      } finally {
        client?.close(force: true);
      }
    }

    if (imediato) {
      return await executarEnvio();
    }

    final completer = Completer<bool>();
    _completerDebounceEnvioLoja = completer;
    _timerDebounceEnvioLoja = Timer(const Duration(milliseconds: 150), () async {
      final res = await executarEnvio();
      if (!completer.isCompleted) completer.complete(res);
      if (identical(_completerDebounceEnvioLoja, completer)) {
        _completerDebounceEnvioLoja = null;
      }
    });
    return completer.future;
  }

  Future<void> _enfileirarLojaOutbox(Loja loja) async {
    if (loja.id.isEmpty) return;
    await OutboxPdvService.enfileirarEvento(
      id: 'loja_${loja.id}',
      entidadeTipo: 'loja',
      entidadeId: loja.id,
      lojaId: loja.id,
      tipoEvento: 'loja_atualizada',
      payload: DeltaLojaHelper.compactarParaRede(loja).toJson(),
      cpfOrigem: await ChatIdentidadeHelper.obterCpfLogadoLocal(),
    );
  }

  /// Consulta e reconcilia bidirecionalmente no servidor balcão o status
  /// atualizado de pedidos locais (por IDs ausentes ou por envio direto de pedidos modificados).
  Future<List<PedidoLoja>> reconciliarPedidosNoServidor({
    required String? ipServidor,
    required int? portaServidor,
    required String lojaId,
    required List<String> ids,
    List<PedidoLoja> pedidos = const [],
    String? cpfRemetente,
  }) async {
    if (ipServidor == null ||
        portaServidor == null ||
        (ids.isEmpty && pedidos.isEmpty)) {
      return const [];
    }
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
      final uri = ResolvedorUrlRede.montarUriHttp(
        hostOuIp: ipServidor,
        porta: portaServidor,
        path: '/api/pedidos/reconciliar',
      );
      final req = await client.postUrl(uri).timeout(const Duration(seconds: 6));
      req.headers.contentType = ContentType.json;
      final cpfLimpo = (cpfRemetente ?? '').replaceAll(RegExp(r'\D'), '');
      if (cpfLimpo.isNotEmpty) {
        req.headers.set('x-cpf-remetente', cpfLimpo);
      }
      final mapaBase = <String, dynamic>{
        'lojaId': lojaId,
        'ids': ids,
        if (pedidos.isNotEmpty)
          'pedidos': pedidos.map((p) => p.toJson()).toList(),
        if (cpfLimpo.length == 11) 'cpfRemetente': cpfLimpo,
      };
      final payload = cpfLimpo.length == 11
          ? await AssinaturaRedeService.assinarPayload(mapaBase, cpfLimpo)
          : mapaBase;
      req.write(jsonEncode(payload));
      final resp = await req.close().timeout(const Duration(seconds: 10));
      if (resp.statusCode == HttpStatus.ok) {
        final body = await utf8.decodeStream(resp).timeout(const Duration(seconds: 8));
        final json = jsonDecode(body) as Map<String, dynamic>;
        final lista = json['pedidos'] as List<dynamic>? ?? const [];
        return lista
            .whereType<Map<String, dynamic>>()
            .map(PedidoLoja.fromJson)
            .toList();
      }
    } catch (e) {
      debugPrint(
        '[ClienteRedeLocal] Erro ao reconciliar pedidos no servidor: $e',
      );
    } finally {
      client?.close(force: true);
    }
    return const [];
  }

  /// Consulta o servidor balcão na rede Wi-Fi local para obter a ficha unificada da conta pelo CPF.
  Future<UsuarioNous?> buscarUsuarioRemoto({
    required String cpf,
    required String? ipServidor,
    required int? portaServidor,
    required List<DispositivoLojaInfo> lojasEncontradas,
    required Future<void> Function() iniciarDescoberta,
    required void Function() pararDescoberta,
    required SincronizadorUsuariosRede sincronizador,
    required AuthProvider? authProvider,
    required PdvProvider? pdvProvider,
  }) async {
    String? ip = ipServidor;
    int porta = portaServidor ?? ServidorRedeLocal.portaPadraoHttp;

    if (ip == null && lojasEncontradas.isNotEmpty) {
      ip = lojasEncontradas.first.ip;
      porta = lojasEncontradas.first.porta;
    }

    var iniciouDescobertaAqui = false;
    if (ip == null) {
      iniciouDescobertaAqui = true;
      await iniciarDescoberta();
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      if (lojasEncontradas.isNotEmpty) {
        ip = lojasEncontradas.first.ip;
        porta = lojasEncontradas.first.porta;
      }
    }

    if (iniciouDescobertaAqui) {
      pararDescoberta();
    }

    return sincronizador.buscarUsuarioRemoto(
      ipServidor: ip,
      portaServidor: porta,
      cpf: cpf,
      authProvider: authProvider,
      pdvProvider: pdvProvider,
    );
  }

  /// Atualiza cache local de conta e clientes quando uma foto de usuário é baixada do balcão.
  Future<void> onFotoUsuarioBaixada({
    required String cpfLimpo,
    required String pathFinal,
    required AuthProvider? authProvider,
    required PdvProvider? pdvProvider,
  }) async {
    try {
      final c = await ContasNousService.buscarPorCpf(cpfLimpo);
      if (c != null) {
        final nomeArquivo = pathFinal.replaceAll('\\', '/').split('/').last;
        final ehFotoPublica = c.fotoPublica.isNotEmpty &&
            c.fotoPublica.replaceAll('\\', '/').split('/').last == nomeArquivo;
        final atualizada = ehFotoPublica
            ? c.copyWith(fotoPublica: pathFinal)
            : (c.foto.isEmpty ||
                    c.foto.replaceAll('\\', '/').split('/').last == nomeArquivo
                ? c.copyWith(foto: pathFinal)
                : c);
        await ContasNousService.salvar(atualizada);
        authProvider?.atualizarContaNoCache(atualizada);
        pdvProvider?.sincronizarFotoUsuarioEmClientes(
          cpfLimpo,
          atualizada.fotoExibicao,
        );
      }
    } catch (_) {}
  }

  /// Sincroniza bidirecionalmente a Timeline Social com o servidor balcão.
  Future<bool> sincronizarTimelineComServidor({
    required String? ipServidor,
    required int? portaServidor,
    required List<DispositivoLojaInfo> lojasEncontradas,
  }) async {
    final ip = ipServidor ??
        (lojasEncontradas.isNotEmpty ? lojasEncontradas.first.ip : null);
    final porta = portaServidor ??
        (lojasEncontradas.isNotEmpty ? lojasEncontradas.first.porta : null);
    if (ip != null && porta != null) {
      return TimelineService.sincronizarComServidorHttp(ip: ip, porta: porta);
    }
    return false;
  }

  /// Sincroniza o relógio deste dispositivo com o balcão da rede local sob demanda.
  Future<bool> sincronizarRelogio({
    required String? ipServidor,
    required int? portaServidor,
    required List<DispositivoLojaInfo> lojasEncontradas,
  }) async {
    final ip = ipServidor ??
        (lojasEncontradas.isNotEmpty ? lojasEncontradas.first.ip : null);
    final porta = portaServidor ??
        (lojasEncontradas.isNotEmpty ? lojasEncontradas.first.porta : null);
    if (ip != null && porta != null) {
      return await RelogioRedeService.instancia.sincronizarComServidor(
        ip: ip,
        porta: porta,
      );
    }
    return false;
  }
}
