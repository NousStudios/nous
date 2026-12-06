import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/utils/json_isolate_utils.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/autorizador_loja_balcao.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/roteador_loja_pedidos.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Atende rotas HTTP de mutação direta da entidade Loja (`POST /api/loja/atualizar`
/// e `POST /api/loja/sair`).
class RoteadorLojaMutacaoHttpHelper {
  RoteadorLojaMutacaoHttpHelper._();

  static Future<bool> atenderAtualizar(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
    try {
      final body = await utf8.decodeStream(request);
      final dados = await decodificarJsonMapaSeguro(body);
      final lojaRemota = Loja.fromJson(dados);

      if (lojaRemota.id == PdvProvider.idLojaColetivaNous) {
        ServidorRedeLocal.responderJson(
          request,
          {
            'sucesso': false,
            'mensagem':
                'A Loja Coletiva Nous é soberana e não pode ser modificada remotamente.',
          },
          statusCode: HttpStatus.forbidden,
        );
        return true;
      }

      if (servidor.pdvProvider != null) {
        final lojaAtual = AutorizadorLojaBalcao.obterLojaHospedada(
          lojaIdBruto: lojaRemota.id,
          lojaAtiva: servidor.lojaAtiva,
          pdvProvider: servidor.pdvProvider,
          cpfOperadorBalcao: servidor.authProvider?.contaAtual?.cpf,
        );

        if (lojaAtual != null) {
          final autorizado =
              await RoteadorLojaPedidos.verificarAutorizacaoEAssinatura(
            request,
            lojaAtual,
            dados,
          );
          if (!autorizado) return true;

          for (final m in lojaAtual.membros) {
            final aindaExiste =
                lojaRemota.membros.any((rm) => rm.cpf == m.cpf);
            if (!aindaExiste) {
              await LojasService.removerReferencia(m.cpf, lojaAtual.id);
              debugPrint(
                '[ServidorRedeLocal] Membro ${m.nome} (${m.cpf}) removido via sincronização do terminal móvel',
              );
            }
          }

          final acoesMescladas = List<RegistroAcao>.from(lojaAtual.acoes);
          for (final acao in lojaRemota.acoes) {
            if (!acoesMescladas.any((a) => a.id == acao.id)) {
              acoesMescladas.add(acao);
            }
          }

          final idsNaMemoria = lojaAtual.pedidosLoja.map((p) => p.id).toSet();
          final idsAusentesDaMemoria = lojaRemota.pedidosLoja
              .map((p) => p.id)
              .where((id) => !idsNaMemoria.contains(id))
              .toList();
          var lojaBaseServidor = lojaAtual;
          if (idsAusentesDaMemoria.isNotEmpty) {
            final pedidosBanco = await LojasService.buscarPedidosPorIds(
              lojaAtual.id,
              idsAusentesDaMemoria,
            );
            if (pedidosBanco.isNotEmpty) {
              lojaBaseServidor = lojaAtual.copyWith(
                pedidosLoja: [
                  ...lojaAtual.pedidosLoja,
                  ...pedidosBanco.values,
                ],
              );
            }
          }

          final lojaConsolidada = LojasService.consolidarLojaComImagensLocais(
            lojaRemota.copyWith(acoes: acoesMescladas),
            lojaBaseServidor,
            manterItensAusentes: true,
          );

          if (servidor.lojaAtiva?.id == lojaConsolidada.id) {
            servidor.lojaAtiva = lojaConsolidada;
          }
          await LojasService.salvarLojaIndividual(lojaConsolidada);
          await servidor.pdvProvider!.adicionarOuAtualizarLoja(lojaConsolidada);
          if (lojaConsolidada.pedidosProgramados.isNotEmpty) {
            servidor.pdvProvider!
                .verificarEGerarPedidosProgramados(lojaConsolidada.id)
                .ignore();
          }

          servidor.notificarTodos({
            'tipo': 'loja_atualizada',
            'loja': lojaConsolidada.toJson(),
            'ehLojaAtivaServidor': servidor.lojaAtiva?.id == lojaConsolidada.id,
          });
        } else {
          ServidorRedeLocal.responderJson(
            request,
            {
              'sucesso': false,
              'erro': 'Loja não hospedada neste balcão.',
            },
            statusCode: HttpStatus.forbidden,
          );
          return true;
        }
      }

      ServidorRedeLocal.responderJson(request, {'sucesso': true});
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

  static Future<bool> atenderSair(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
    try {
      final body = await utf8.decodeStream(request);
      final dados = await decodificarJsonMapaSeguro(body);
      final cpf =
          (dados['cpf'] as String? ?? '').replaceAll(RegExp(r'\D'), '');
      final lojaId = dados['lojaId'] as String? ?? '';

      if (cpf.isNotEmpty && lojaId.isNotEmpty) {
        final loja = await LojasService.carregarLojaPorId(lojaId);
        if (loja != null) {
          final novosMembros = loja.membros
              .where((m) => m.cpf.replaceAll(RegExp(r'\D'), '') != cpf)
              .toList();
          final lojaAtualizada = loja.copyWith(membros: novosMembros);
          await LojasService.salvarLojaIndividual(lojaAtualizada);
          await LojasService.removerReferencia(cpf, lojaId);

          if (servidor.lojaAtiva?.id == lojaId) {
            servidor.lojaAtiva = lojaAtualizada;
          }
          if (servidor.pdvProvider != null) {
            await servidor.pdvProvider!.adicionarOuAtualizarLoja(
              lojaAtualizada,
            );
          }

          servidor.notificarLojaAtualizada(lojaAtualizada);
        }
        ServidorRedeLocal.responderJson(request, {'sucesso': true});
        return true;
      }

      ServidorRedeLocal.responderJson(
        request,
        {'sucesso': false, 'erro': 'Dados incompletos'},
        statusCode: HttpStatus.badRequest,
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
}
