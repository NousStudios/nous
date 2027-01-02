import 'dart:io';

import 'package:nous/src/core/services/assinatura_http_helper.dart';
import 'package:nous/src/core/utils/json_isolate_utils.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/delivery/services/corridas_repositorio.dart';
import 'package:nous/src/features/delivery/services/delivery_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/autorizador_loja_balcao.dart';
import 'package:nous/src/features/pdv/services/rede_local/seguranca_servidor_relay.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Roteador REST para sincronização confiável de corridas e entregas (`corridas_frete`)
/// na rede local, complementando o WebSocket com suporte a Outbox e reconexão.
class RoteadorDeliveryRede {
  RoteadorDeliveryRede._();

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
    if (request.method != 'POST') return false;
    if (path != '/api/delivery/corrida' &&
        path != '/api/delivery/sincronizar') {
      return false;
    }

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
      final dados = body.trim().isNotEmpty
          ? await decodificarJsonMapaSeguro(body)
          : <String, dynamic>{};

      if (path == '/api/delivery/corrida') {
        if (!ehLocal && authHttp.cpfRemetente.length == 11) {
          final cpfRem = authHttp.cpfRemetente;
          final solCpf = ChatService.normalizarCpf(dados['solicitanteCpf']?.toString() ?? '');
          final motCpf = ChatService.normalizarCpf(dados['motoristaCpf']?.toString() ?? '');
          final lojaId = (dados['lojaId']?.toString() ??
                  dados['lojaSolicitanteId']?.toString() ??
                  '')
              .trim();
          final vinculo = cpfRem == solCpf ||
              cpfRem == motCpf ||
              (lojaId.isNotEmpty && _ehMembroOuDono(servidor, lojaId, cpfRem));
          if (!vinculo) {
            ServidorRedeLocal.responderJson(
              request,
              {'sucesso': false, 'erro': 'CPF autenticado sem vínculo com esta corrida.'},
              statusCode: HttpStatus.forbidden,
            );
            return true;
          }
        }
        await DeliveryService.processarRecepcaoRede(dados);
        servidor.notificarTodos({
          'tipo': 'corrida_frete_atualizada',
          'dados': dados,
        });
        ServidorRedeLocal.responderJson(request, {'sucesso': true});
        return true;
      }

      // /api/delivery/sincronizar
      final desdeStr = dados['desde'] as String?;
      final desde =
          desdeStr != null && desdeStr.isNotEmpty ? DateTime.tryParse(desdeStr) : null;
      final cpfSolicitante = authHttp.autenticadoComChave
          ? authHttp.cpfRemetente
          : (ehLocal
              ? (authHttp.cpfRemetente.isNotEmpty
                  ? authHttp.cpfRemetente
                  : (dados['cpf']?.toString() ?? '').replaceAll(RegExp(r'\D'), ''))
              : '');
      final lojaIdSolicitada = (dados['lojaId']?.toString() ?? '').trim();
      final lojaId = (lojaIdSolicitada.isNotEmpty &&
              (ehLocal ||
                  (authHttp.autenticadoComChave &&
                      _ehMembroOuDono(servidor, lojaIdSolicitada, cpfSolicitante))))
          ? lojaIdSolicitada
          : '';
      final corridas = await CorridasRepositorio.listarParaSync(
        desde: desde,
        cpfDestinatario: cpfSolicitante,
        lojaId: lojaId,
        filtrarParaDestinatario: true,
      );
      final podeVerMotoristas =
          !viaTunel || authHttp.autenticadoComChave || ehLocal;
      final motoristasOnline = podeVerMotoristas
          ? DeliveryService.motoristasOnlineGpsNotifier.value.entries
              .where((e) => e.value.coord != null)
              .map((e) => {
                    'cpf': e.key,
                    'latitude': e.value.coord!.latitude,
                    'longitude': e.value.coord!.longitude,
                    'tipoVeiculo': e.value.tipoVeiculo.name,
                    'nome': e.value.nome,
                    'lojaId': e.value.lojaId,
                    'veiculoResumo': e.value.veiculoResumo,
                    'valorPorKm': e.value.valorPorKm,
                    'valorMinimoCorrida': e.value.valorMinimoCorrida,
                    'temBag': e.value.temBag,
                    'temCapaceteExtra': e.value.temCapaceteExtra,
                  })
              .toList()
          : const <Map<String, dynamic>>[];

      ServidorRedeLocal.responderJson(request, {
        'sucesso': true,
        'corridas': corridas.map((c) => c.toJson()).toList(),
        'motoristasOnline': motoristasOnline,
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
