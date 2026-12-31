import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nous/src/features/auth/services/contas_excluidas_service.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/terminal_conectado_info.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/seguranca_servidor_relay.dart';

/// Gerencia o upgrade HTTP -> WebSocket e a recepção inicial do terminal na rede local
class ServidorWsUpgradeHandler {
  ServidorWsUpgradeHandler._();

  static Future<void> processarUpgrade({
    required HttpRequest request,
    required String? ipServidor,
    required List<WebSocket> clientesWs,
    required Map<WebSocket, TerminalConectadoInfo> terminaisWs,
    required Loja? Function() obterLojaAtiva,
    required PdvProvider? pdvProvider,
    required List<TerminalConectadoInfo> Function() obterTodasPresencas,
    required VoidCallback atualizarListasTerminais,
    required VoidCallback notificarPresencas,
    required void Function(WebSocket ws, dynamic msg) onMensagem,
  }) async {
    try {
      final ipBruto = request.connectionInfo?.remoteAddress.address ?? '127.0.0.1';
      final ehLoopback = request.connectionInfo?.remoteAddress.isLoopback ?? false;
      final cfIp = request.headers.value('cf-connecting-ip')?.trim() ?? '';
      final xff =
          request.headers.value('x-forwarded-for')?.split(',').first.trim() ?? '';
      final veioViaTunel = ehLoopback &&
          (cfIp.isNotEmpty ||
              xff.isNotEmpty ||
              request.headers.value('cf-ray') != null);
      final ehIpLocal = ipBruto == '127.0.0.1' ||
          ipBruto == '::1' ||
          (ipServidor != null && ipBruto == ipServidor);

      if (!veioViaTunel && (ehLoopback || ehIpLocal)) {
        debugPrint(
          '[ServidorWsUpgradeHandler] Rejeitando conexão WebSocket loopback da própria máquina ($ipBruto).',
        );
        request.response.statusCode = HttpStatus.badRequest;
        await request.response.close();
        return;
      }

      final ipRemoto = SegurancaServidorRelay.extrairIpOrigem(request);
      final omitirLojaInicial =
          request.uri.queryParameters['omitirLojaInicial'] == '1';

      final ws = await WebSocketTransformer.upgrade(request);

      // Na LAN direta (sem túnel), encerra eventual socket zumbi do mesmo IP.
      // Via túnel/NAT, múltiplos clientes podem compartilhar IP; a deduplicação ocorre na identificação.
      if (!veioViaTunel) {
        final conexoesAntigas = terminaisWs.entries
            .where((entry) => entry.value.ip == ipRemoto)
            .map((entry) => entry.key)
            .toList();
        for (final wsAntigo in conexoesAntigas) {
          debugPrint(
            '[ServidorWsUpgradeHandler] Encerrando socket zumbi anterior do IP: $ipRemoto',
          );
          clientesWs.remove(wsAntigo);
          terminaisWs.remove(wsAntigo);
          try {
            wsAntigo.close();
          } catch (_) {}
        }
      }

      final terminal = TerminalConectadoInfo(
        id: 'term_${DateTime.now().millisecondsSinceEpoch}',
        nome: 'Terminal ($ipRemoto)',
        ip: ipRemoto,
        conectadoEm: DateTime.now(),
        tipoConexao: 'desconhecido',
      );

      clientesWs.add(ws);
      terminaisWs[ws] = terminal;
      atualizarListasTerminais();

      debugPrint(
        '[ServidorWsUpgradeHandler] Novo terminal conectado: $ipRemoto. Total: ${clientesWs.length}',
      );

      // Envia dados iniciais da loja e lista de presenças ativas
      final lojaParaEnvio = obterLojaAtiva();
      if (lojaParaEnvio != null) {
        final fotosUsuariosAusentes = <String>[];
        for (final m in lojaParaEnvio.membros) {
          final cpfLimpo = m.cpf.replaceAll(RegExp(r'\D'), '');
          if (cpfLimpo.isNotEmpty) {
            final contaMembro =
                await ContasNousService.buscarPorCpf(cpfLimpo);
            final temFotoFisica = contaMembro != null &&
                contaMembro.foto.trim().isNotEmpty &&
                ImagemService.resolverCaminhoExistente(contaMembro.foto) !=
                    null;
            if (!temFotoFisica) {
              fotosUsuariosAusentes.add(cpfLimpo);
            }
          }
        }

        final lojaNous =
            pdvProvider?.buscarPorId(PdvProvider.idLojaColetivaNous);
        final dispensadasLoja = NotificacoesProvider.instanciaAtiva
                ?.obterDispensadasPorLoja(lojaParaEnvio.id)
                .toList() ??
            <String>[];

        final contasExcluidas = await ContasExcluidasService.carregarTodas();
        final excluidasPayload =
            contasExcluidas.map((e) => e.toJson()).toList();
        final cpfsExcluidos = contasExcluidas
            .map((e) => e.cpf.replaceAll(RegExp(r'\D'), ''))
            .where((c) => c.isNotEmpty)
            .toSet();
        final lojaNousFiltrada = lojaNous?.copyWith(
          membros: lojaNous.membros
              .where(
                (m) => !cpfsExcluidos
                    .contains(m.cpf.replaceAll(RegExp(r'\D'), '')),
              )
              .toList(),
        );

        ws.add(
          jsonEncode({
            'tipo': 'dados_iniciais',
            'protocoloVersao': 2,
            if (!omitirLojaInicial)
              'loja': lojaParaEnvio.toVisaoPublica().toJson(),
            if (lojaNousFiltrada != null && !omitirLojaInicial)
              'lojaNousColetiva': lojaNousFiltrada.toJson(),
            'presencas':
                obterTodasPresencas().map((p) => p.toJson()).toList(),
            'fotosUsuariosAusentes': fotosUsuariosAusentes,
            'notificacoesDispensadasLoja': dispensadasLoja,
            'contasExcluidas': excluidasPayload,
          }),
        );
      } else {
        final lojaNous =
            pdvProvider?.buscarPorId(PdvProvider.idLojaColetivaNous);
        final contasExcluidas = await ContasExcluidasService.carregarTodas();
        final excluidasPayload =
            contasExcluidas.map((e) => e.toJson()).toList();
        final cpfsExcluidos = contasExcluidas
            .map((e) => e.cpf.replaceAll(RegExp(r'\D'), ''))
            .where((c) => c.isNotEmpty)
            .toSet();
        final lojaNousFiltrada = lojaNous?.copyWith(
          membros: lojaNous.membros
              .where(
                (m) => !cpfsExcluidos
                    .contains(m.cpf.replaceAll(RegExp(r'\D'), '')),
              )
              .toList(),
        );
        ws.add(
          jsonEncode({
            'tipo': 'dados_iniciais',
            'protocoloVersao': 2,
            'loja': null,
            if (lojaNousFiltrada != null)
              'lojaNousColetiva': lojaNousFiltrada.toJson(),
            'presencas':
                obterTodasPresencas().map((p) => p.toJson()).toList(),
            'fotosUsuariosAusentes': <String>[],
            'contasExcluidas': excluidasPayload,
          }),
        );
      }

      ws.listen(
        (msg) => onMensagem(ws, msg),
        onDone: () {
          debugPrint(
            '[ServidorWsUpgradeHandler] Conexão WebSocket onDone para terminal: ${terminal.ip} (${terminal.nome})',
          );
          clientesWs.remove(ws);
          terminaisWs.remove(ws);
          atualizarListasTerminais();
          notificarPresencas();
        },
        onError: (err) {
          debugPrint(
            '[ServidorWsUpgradeHandler] Conexão WebSocket onError para terminal: ${terminal.ip} ($err)',
          );
          clientesWs.remove(ws);
          terminaisWs.remove(ws);
          atualizarListasTerminais();
          notificarPresencas();
        },
      );
    } catch (e) {
      debugPrint('[ServidorWsUpgradeHandler] Erro no upgrade WebSocket: $e');
    }
  }
}
