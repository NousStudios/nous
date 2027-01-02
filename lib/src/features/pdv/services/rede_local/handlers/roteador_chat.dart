import 'dart:io';

import 'package:nous/src/core/services/assinatura_http_helper.dart';
import 'package:nous/src/core/utils/json_isolate_utils.dart';
import 'package:nous/src/features/chat/models/mensagem_chat.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/autorizador_loja_balcao.dart';
import 'package:nous/src/features/pdv/services/rede_local/seguranca_servidor_relay.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Roteador responsável pelos endpoints REST de Mensageria e Chat no Servidor Local.
class RoteadorChat {
  RoteadorChat._();

  static bool _ehMembroOuDono(
    ServidorRedeLocal servidor,
    String lojaId,
    String cpf,
  ) {
    final cpfLimpo = ChatService.normalizarCpf(cpf);
    if (cpfLimpo.length != 11 || lojaId.isEmpty) return false;
    final loja = AutorizadorLojaBalcao.obterLojaHospedada(
      lojaIdBruto: lojaId,
      lojaAtiva: servidor.lojaAtiva,
      pdvProvider: servidor.pdvProvider,
      cpfOperadorBalcao: servidor.authProvider?.contaAtual?.cpf,
    );
    if (loja == null) return false;
    return ChatService.normalizarCpf(loja.cpfDonoOriginal) == cpfLimpo ||
        loja.membros.any((m) => ChatService.normalizarCpf(m.cpf) == cpfLimpo);
  }

  static Future<bool> atender(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
    final path = request.uri.path;

    // 1. Envio de mensagem de chat via REST (fallback e redundância)
    if (path == '/api/chat/mensagem' && request.method == 'POST') {
      try {
        final body = await SegurancaServidorRelay.lerBodyTextoComLimite(request);
        if (body == null) return true;
        final viaTunel = AssinaturaHttpHelper.veioViaTunel(request);
        final ehLocal = AssinaturaHttpHelper.ehLoopbackDireto(request);
        final authHttp = await AssinaturaHttpHelper.verificarRequisicao(
          request,
          corpo: body,
          exigirAssinatura: viaTunel,
          exigirChavePublica: viaTunel,
        );
        if (!authHttp.autorizado) {
          ServidorRedeLocal.responderJson(
            request,
            {'sucesso': false, 'erro': authHttp.motivo},
            statusCode: authHttp.statusErro,
          );
          return true;
        }
        final dados = await decodificarJsonMapaSeguro(body);
        final msgJson = dados['mensagem'] as Map<String, dynamic>? ?? dados;
        final remBruto = (msgJson['remetente_id'] ?? msgJson['remetenteId'] ?? '').toString();
        if (!ehLocal && authHttp.cpfRemetente.length == 11) {
          final remCpf = ChatService.normalizarCpf(remBruto);
          final lojaIdMsg = (msgJson['loja_id'] ?? msgJson['lojaId'] ?? '').toString().trim();
          final ehProprio = remCpf == authHttp.cpfRemetente ||
              remBruto == 'user_${authHttp.cpfRemetente}';
          final ehDaLoja = lojaIdMsg.isNotEmpty &&
              _ehMembroOuDono(servidor, lojaIdMsg, authHttp.cpfRemetente);
          if (!ehProprio && !ehDaLoja) {
            ServidorRedeLocal.responderJson(
              request,
              {'sucesso': false, 'erro': 'Remetente não corresponde ao CPF autenticado.'},
              statusCode: HttpStatus.forbidden,
            );
            return true;
          }
        }
        await ChatService.processarMensagemRecebidaDaRede(
          msgJson,
          emitirAlertaSonoro: false,
        );
        servidor.notificarTodos({'tipo': 'mensagem_chat', 'mensagem': msgJson});
        ServidorRedeLocal.responderJson(request, {'sucesso': true, 'entregue': true});
        return true;
      } catch (e) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'erro': e.toString()},
          statusCode: HttpStatus.internalServerError,
        );
        return true;
      }
    }

    // 2. Sincronização de mensagens de chat pela rede Wi-Fi
    if (path == '/api/chat/mensagens' && request.method == 'GET') {
      try {
        final cpf = (request.uri.queryParameters['cpf'] ?? '').trim();
        final lojaId = (request.uri.queryParameters['lojaId'] ?? '').trim();
        final desde = request.uri.queryParameters['desde'];
        final viaTunel = AssinaturaHttpHelper.veioViaTunel(request);
        final ehLocal = AssinaturaHttpHelper.ehLoopbackDireto(request);
        final authHttp = await AssinaturaHttpHelper.verificarRequisicao(
          request,
          exigirAssinatura: viaTunel,
          exigirChavePublica: viaTunel,
          cpfEsperado: cpf.isEmpty ? null : cpf,
        );
        if (!authHttp.autorizado) {
          ServidorRedeLocal.responderJson(
            request,
            {'sucesso': false, 'erro': authHttp.motivo},
            statusCode: authHttp.statusErro,
          );
          return true;
        }
        if (cpf.isEmpty && lojaId.isEmpty) {
          ServidorRedeLocal.responderJson(
            request,
            {'sucesso': true, 'mensagens': const []},
          );
          return true;
        }
        if (lojaId.isNotEmpty && !ehLocal) {
          final cpfCheck = authHttp.cpfRemetente.isNotEmpty
              ? authHttp.cpfRemetente
              : cpf;
          if (!_ehMembroOuDono(servidor, lojaId, cpfCheck)) {
            ServidorRedeLocal.responderJson(
              request,
              {'sucesso': false, 'erro': 'Acesso às mensagens da loja restrito a membros.'},
              statusCode: HttpStatus.forbidden,
            );
            return true;
          }
        }
        final mensagens = await ChatService.obterMensagensParaSincronizacao(
          cpf: cpf.isEmpty ? null : cpf,
          lojaId: lojaId.isEmpty ? null : lojaId,
        );
        final filtradas = _filtrarPorDesde(
          mensagens,
          desde,
          const ['atualizada_em', 'atualizadaEm', 'data_hora', 'dataHora'],
        );
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': true, 'mensagens': filtradas},
        );
        return true;
      } catch (e) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'erro': e.toString()},
          statusCode: HttpStatus.internalServerError,
        );
        return true;
      }
    }

    // 3. Sincronização de conversas e grupos pela rede Wi-Fi (GET)
    if (path == '/api/chat/conversas' && request.method == 'GET') {
      try {
        final cpf = (request.uri.queryParameters['cpf'] ?? '').trim();
        final lojaId = (request.uri.queryParameters['lojaId'] ?? '').trim();
        final desde = request.uri.queryParameters['desde'];
        final viaTunel = AssinaturaHttpHelper.veioViaTunel(request);
        final ehLocal = AssinaturaHttpHelper.ehLoopbackDireto(request);
        final authHttp = await AssinaturaHttpHelper.verificarRequisicao(
          request,
          exigirAssinatura: viaTunel,
          exigirChavePublica: viaTunel,
          cpfEsperado: cpf.isEmpty ? null : cpf,
        );
        if (!authHttp.autorizado) {
          ServidorRedeLocal.responderJson(
            request,
            {'sucesso': false, 'erro': authHttp.motivo},
            statusCode: authHttp.statusErro,
          );
          return true;
        }
        if (cpf.isEmpty && lojaId.isEmpty) {
          ServidorRedeLocal.responderJson(request, {
            'sucesso': true,
            'conversas': const [],
            'excluidas': const [],
          });
          return true;
        }
        if (lojaId.isNotEmpty && !ehLocal) {
          final cpfCheck = authHttp.cpfRemetente.isNotEmpty
              ? authHttp.cpfRemetente
              : cpf;
          if (!_ehMembroOuDono(servidor, lojaId, cpfCheck)) {
            ServidorRedeLocal.responderJson(
              request,
              {'sucesso': false, 'erro': 'Acesso às conversas da loja restrito a membros.'},
              statusCode: HttpStatus.forbidden,
            );
            return true;
          }
        }
        final conversas = await ChatService.obterConversasParaSincronizacao(
          cpf: cpf.isEmpty ? null : cpf,
          lojaId: lojaId.isEmpty ? null : lojaId,
        );
        final filtradas = _filtrarPorDesde(
          conversas,
          desde,
          const [
            'atualizado_em',
            'atualizadaEm',
            'atualizada_em',
            'data_hora_ultima_mensagem',
            'criado_em',
          ],
        );
        final idsConversasEscopo = filtradas
            .map((c) => c['id']?.toString() ?? '')
            .where((id) => id.isNotEmpty)
            .toSet();
        final todasExcluidas = await ChatService.obterIdsConversasExcluidas();
        final cpfLimpo = cpf.replaceAll(RegExp(r'\D'), '');
        final excluidas = todasExcluidas.where((id) {
          if (idsConversasEscopo.contains(id)) return true;
          if (cpfLimpo.length == 11 && id.contains(cpfLimpo)) return true;
          if (lojaId.isNotEmpty && id.contains(lojaId)) return true;
          return false;
        }).toList();
        ServidorRedeLocal.responderJson(request, {
          'sucesso': true,
          'conversas': filtradas,
          'excluidas': excluidas,
        });
        return true;
      } catch (e) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'erro': e.toString()},
          statusCode: HttpStatus.internalServerError,
        );
        return true;
      }
    }

    // 4. Sincronização bidirecional enviada pelo cliente terminal móvel (POST)
    if (path == '/api/chat/conversas/sync' && request.method == 'POST') {
      try {
        final body = await SegurancaServidorRelay.lerBodyTextoComLimite(request);
        if (body == null) return true;
        final viaTunel = AssinaturaHttpHelper.veioViaTunel(request);
        final ehLocal = AssinaturaHttpHelper.ehLoopbackDireto(request);
        final authHttp = await AssinaturaHttpHelper.verificarRequisicao(
          request,
          corpo: body,
          exigirAssinatura: viaTunel,
          exigirChavePublica: viaTunel,
        );
        if (!authHttp.autorizado) {
          ServidorRedeLocal.responderJson(
            request,
            {'sucesso': false, 'erro': authHttp.motivo},
            statusCode: authHttp.statusErro,
          );
          return true;
        }
        final dados = await decodificarJsonMapaSeguro(body);
        final cpfAuth = authHttp.cpfRemetente;

        // Processa exclusões vindas do terminal móvel somente se pertencer ao
        // mesmo CPF logado localmente no servidor (exclusão é individual por usuário).
        if (dados['excluidas'] is List) {
          final cpfServidor = await ChatService.obterCpfLogadoLocal();
          final mesmoUsuario =
              ehLocal ||
              (cpfAuth.length == 11 &&
                  cpfServidor.length == 11 &&
                  cpfAuth == cpfServidor);
          if (mesmoUsuario) {
            for (final id in dados['excluidas'] as List<dynamic>) {
              if (id is String && id.isNotEmpty) {
                if (!ehLocal && cpfAuth.length == 11 && !id.contains(cpfAuth)) {
                  continue;
                }
                final msgsNoServidor = await ChatService.carregarMensagens(
                  id,
                  limite: 1,
                );
                if (msgsNoServidor.isEmpty) {
                  await ChatService.excluirConversaLocal(
                    id,
                    originadoDaRede: true,
                  );
                }
              }
            }
          }
        }

        int alteracoes = 0;
        final conversasAlteradas = <Map<String, dynamic>>[];
        final mensagensAlteradas = <Map<String, dynamic>>[];
        if (dados['conversas'] is List) {
          final excluidasLocais = await ChatService.obterIdsConversasExcluidas();
          for (final c in dados['conversas'] as List<dynamic>) {
            if (c is Map<String, dynamic>) {
              final id = c['id'] as String? ?? '';
              if (!ehLocal && cpfAuth.length == 11) {
                final lojaC = (c['loja_id'] ?? c['lojaId'] ?? '').toString().trim();
                final part = c['participantes_json']?.toString() ?? '';
                final permitido = id.contains(cpfAuth) ||
                    part.contains(cpfAuth) ||
                    (lojaC.isNotEmpty && _ehMembroOuDono(servidor, lojaC, cpfAuth));
                if (!permitido) continue;
              }
              if (!excluidasLocais.contains(id)) {
                final alterou = await ChatService.salvarConversaLocal(c, notificar: false);
                if (alterou) {
                  alteracoes++;
                  conversasAlteradas.add(c);
                }
              }
            }
          }
        }
        if (dados['mensagens'] is List) {
          for (final m in dados['mensagens'] as List<dynamic>) {
            if (m is Map<String, dynamic>) {
              if (!ehLocal && cpfAuth.length == 11) {
                final remM = ChatService.normalizarCpf((m['remetente_id'] ?? m['remetenteId'] ?? '').toString());
                final lojaM = (m['loja_id'] ?? m['lojaId'] ?? '').toString().trim();
                final permitido = remM == cpfAuth ||
                    (lojaM.isNotEmpty && _ehMembroOuDono(servidor, lojaM, cpfAuth));
                if (!permitido) continue;
              }
              final msg = MensagemChat.fromJson(m);
              final alterou = await ChatService.salvarMensagem(
                msg,
                originadaDaRede: true,
                notificar: false,
              );
              if (alterou) {
                alteracoes++;
                mensagensAlteradas.add(m);
              }
            }
          }
        }
        if (alteracoes > 0) {
          ChatService.notificarAlteracao();
          for (final c in conversasAlteradas) {
            servidor.notificarTodos({
              'tipo': 'conversa_atualizada',
              'conversa': c,
            });
          }
          for (final m in mensagensAlteradas) {
            servidor.notificarTodos({
              'tipo': 'mensagem_chat',
              'mensagem': m,
            });
          }
        }
        ServidorRedeLocal.responderJson(request, {'sucesso': true});
        return true;
      } catch (e) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'erro': e.toString()},
          statusCode: HttpStatus.internalServerError,
        );
        return true;
      }
    }

    return false;
  }

  static List<Map<String, dynamic>> _filtrarPorDesde(
    List<Map<String, dynamic>> registros,
    String? desdeStr,
    List<String> chavesData,
  ) {
    if (desdeStr == null || desdeStr.trim().isEmpty) return registros;
    final desde = DateTime.tryParse(desdeStr.trim());
    if (desde == null) return registros;
    final desdeUtc = desde.toUtc();
    return registros.where((r) {
      String? raw;
      for (final k in chavesData) {
        final v = r[k]?.toString().trim();
        if (v != null && v.isNotEmpty) {
          raw = v;
          break;
        }
      }
      if (raw == null) return false;
      final dt = DateTime.tryParse(raw);
      return dt != null && !dt.toUtc().isBefore(desdeUtc);
    }).toList();
  }
}
