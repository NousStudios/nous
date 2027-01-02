import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/assinatura_http_helper.dart';
import 'package:nous/src/core/utils/json_isolate_utils.dart';
import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/features/pdv/models/cargo_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/autorizador_loja_balcao.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/roteador_loja_pedidos.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/delta_loja_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/seguranca_servidor_relay.dart';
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
      final body = await SegurancaServidorRelay.lerBodyTextoComLimite(request);
      if (body == null) return true;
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

          final membrosRemovidos = lojaAtual.membros
              .where((m) => !lojaRemota.membros.any((rm) => rm.cpf == m.cpf))
              .toList();
          if (membrosRemovidos.isNotEmpty &&
              !AutorizadorLojaBalcao.remetenteTemPermissao(
                request,
                lojaAtual,
                PermissaoLojaConst.gerenciarMembros,
                exigirIdentificacao:
                    SegurancaServidorRelay.veioViaTunel(request),
              )) {
            ServidorRedeLocal.responderJson(
              request,
              {
                'sucesso': false,
                'mensagem':
                    'Seu papel na loja não tem permissão para remover membros.',
              },
              statusCode: HttpStatus.forbidden,
            );
            return true;
          }

          final erroRbac = _validarPermissoesGranularesAtualizar(
            request,
            lojaAtual,
            lojaRemota,
          );
          if (erroRbac != null) {
            ServidorRedeLocal.responderJson(
              request,
              {'sucesso': false, 'mensagem': erroRbac},
              statusCode: HttpStatus.forbidden,
            );
            return true;
          }

          for (final m in membrosRemovidos) {
            await LojasService.removerReferencia(m.cpf, lojaAtual.id);
            debugPrint(
              '[ServidorRedeLocal] Membro ${m.nome} (${m.cpf}) removido via sincronização do terminal móvel',
            );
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

          final lojaConsolidadaBruta =
              LojasService.consolidarLojaComImagensLocais(
            lojaRemota.copyWith(acoes: acoesMescladas),
            lojaBaseServidor,
            manterItensAusentes: true,
          );
          final cpfsRemovidos =
              membrosRemovidos.map((m) => m.cpf).toSet();
          final lojaConsolidada = cpfsRemovidos.isEmpty
              ? lojaConsolidadaBruta
              : lojaConsolidadaBruta.copyWith(
                  membros: lojaConsolidadaBruta.membros
                      .where((m) => !cpfsRemovidos.contains(m.cpf))
                      .toList(),
                );

          await servidor.pdvProvider!.adicionarOuAtualizarLoja(lojaConsolidada);
          final lojaPersistida =
              servidor.pdvProvider!.buscarPorId(lojaConsolidada.id) ??
                  lojaConsolidada;
          if (servidor.lojaAtiva?.id == lojaPersistida.id) {
            servidor.lojaAtiva = lojaPersistida;
          }
          if (lojaPersistida.pedidosProgramados.isNotEmpty) {
            servidor.pdvProvider!
                .verificarEGerarPedidosProgramados(lojaPersistida.id)
                .ignore();
          }

          servidor.notificarTodos({
            'tipo': 'loja_atualizada',
            'loja': DeltaLojaHelper.compactarParaRede(lojaPersistida).toJson(),
            'ehLojaAtivaServidor': servidor.lojaAtiva?.id == lojaPersistida.id,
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

  static bool _listaContemAlteracao<T>(
    List<T> remota,
    List<T> atual,
    String Function(T) idOf,
    Map<String, dynamic> Function(T) toJson,
  ) {
    final mapaAtual = <String, T>{
      for (final item in atual) idOf(item): item,
    };
    for (final item in remota) {
      final id = idOf(item);
      final existente = mapaAtual[id];
      if (existente == null) return true;
      if (identical(existente, item)) continue;
      if (jsonEncode(toJson(existente)) != jsonEncode(toJson(item))) {
        return true;
      }
    }
    return false;
  }

  static String? _validarPermissoesGranularesAtualizar(
    HttpRequest request,
    Loja atual,
    Loja remota,
  ) {
    final cpfRemetente = AutorizadorLojaBalcao.extrairCpfRemetente(request);
    if (cpfRemetente == null) {
      return null;
    }

    if (remota.cpfDonoOriginal.replaceAll(RegExp(r'\D'), '') !=
            atual.cpfDonoOriginal.replaceAll(RegExp(r'\D'), '') &&
        !AutorizadorLojaBalcao.remetenteEhDono(cpfRemetente, atual)) {
      return 'Apenas o dono original pode alterar a titularidade da loja.';
    }

    bool temPerm(String perm) =>
        AutorizadorLojaBalcao.remetenteTemPermissao(request, atual, perm);

    final alterouMembroOuCargo = remota.membros.any((rm) {
          final antigo = atual.membros
              .where((m) => m.cpf == rm.cpf)
              .firstOrNull;
          return antigo == null || antigo.papel != rm.papel;
        }) ||
        jsonEncode(remota.cargosPersonalizados.map((c) => c.toJson()).toList()) !=
            jsonEncode(
              atual.cargosPersonalizados.map((c) => c.toJson()).toList(),
            ) ||
        jsonEncode(remota.permissoesCargosNativos) !=
            jsonEncode(atual.permissoesCargosNativos) ||
        jsonEncode(remota.contratosTrabalho.map((c) => c.toJson()).toList()) !=
            jsonEncode(
              atual.contratosTrabalho.map((c) => c.toJson()).toList(),
            ) ||
        jsonEncode(remota.escalasTrabalho.map((e) => e.toJson()).toList()) !=
            jsonEncode(
              atual.escalasTrabalho.map((e) => e.toJson()).toList(),
            ) ||
        jsonEncode(remota.registrosPonto.map((r) => r.toJson()).toList()) !=
            jsonEncode(
              atual.registrosPonto.map((r) => r.toJson()).toList(),
            );
    if (alterouMembroOuCargo && !temPerm(PermissaoLojaConst.gerenciarMembros)) {
      return 'Seu papel na loja não tem permissão para gerenciar membros, cargos ou contratos.';
    }

    final alterouCatalogoOuEstoque =
        _listaContemAlteracao(
              remota.itensLoja,
              atual.itensLoja,
              (i) => i.id,
              (i) => i.toJson(),
            ) ||
            _listaContemAlteracao(
              remota.categoriasLoja,
              atual.categoriasLoja,
              (c) => c.id,
              (c) => c.toJson(),
            ) ||
            _listaContemAlteracao(
              remota.movimentosEstoque,
              atual.movimentosEstoque,
              (m) => m.id,
              (m) => m.toJson(),
            ) ||
            _listaContemAlteracao(
              remota.fornecedoresLoja,
              atual.fornecedoresLoja,
              (f) => f.id,
              (f) => f.toJson(),
            ) ||
            _listaContemAlteracao(
              remota.gruposComponentesLoja,
              atual.gruposComponentesLoja,
              (g) => g.id,
              (g) => g.toJson(),
            );
    if (alterouCatalogoOuEstoque && !temPerm(PermissaoLojaConst.editarAbaLoja)) {
      return 'Seu papel na loja não tem permissão para alterar itens, categorias, fornecedores ou estoque.';
    }

    final alterouFinanceiro =
        _listaContemAlteracao(
              remota.turnosCaixa,
              atual.turnosCaixa,
              (t) => t.id,
              (t) => t.toJson(),
            ) ||
            _listaContemAlteracao(
              remota.gastosDiarios,
              atual.gastosDiarios,
              (g) => g.id,
              (g) => g.toJson(),
            ) ||
            _listaContemAlteracao(
              remota.gastosFixos,
              atual.gastosFixos,
              (g) => g.id,
              (g) => g.toJson(),
            ) ||
            _listaContemAlteracao(
              remota.pagamentosFuncionarios,
              atual.pagamentosFuncionarios,
              (p) => p.id,
              (p) => p.toJson(),
            );
    if (alterouFinanceiro && !temPerm(PermissaoLojaConst.usarFinanceiro)) {
      return 'Seu papel na loja não tem permissão para alterar turnos ou registros financeiros.';
    }

    final alterouDados = remota.nome != atual.nome ||
        remota.telefone != atual.telefone ||
        remota.endereco != atual.endereco ||
        remota.cnpj != atual.cnpj ||
        remota.email != atual.email ||
        remota.cidade != atual.cidade ||
        remota.aberta != atual.aberta ||
        remota.excluido != atual.excluido;
    if (alterouDados && !temPerm(PermissaoLojaConst.editarDadosLoja)) {
      return 'Seu papel na loja não tem permissão para editar dados ou status da loja.';
    }

    if (jsonEncode(remota.configuracoesImpressora.toJson()) !=
            jsonEncode(atual.configuracoesImpressora.toJson()) &&
        !temPerm(PermissaoLojaConst.usarImpressora)) {
      return 'Seu papel na loja não tem permissão para alterar configurações da impressora.';
    }

    return null;
  }

  static Future<bool> atenderSair(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
    try {
      final body = await SegurancaServidorRelay.lerBodyTextoComLimite(request);
      if (body == null) return true;
      final dados = await decodificarJsonMapaSeguro(body);
      final cpf =
          (dados['cpf'] as String? ?? '').replaceAll(RegExp(r'\D'), '');
      final lojaId = dados['lojaId'] as String? ?? '';

      final ehLocal = AssinaturaHttpHelper.ehLoopbackDireto(request);
      final viaTunel = AssinaturaHttpHelper.veioViaTunel(request);
      final temSigPayload =
          (dados['assinaturaEd25519'] as String? ?? '').trim().isNotEmpty ||
              AssinaturaRedeService.temAssinaturaParcial(dados);
      final authHttp = await AssinaturaHttpHelper.verificarRequisicao(
        request,
        corpo: body,
        exigirAssinatura: (viaTunel || !ehLocal) && !temSigPayload,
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

      if (temSigPayload) {
        if (!AssinaturaRedeService.assinanteConfereComRemetente(
              dados,
              request.headers.value('x-cpf-remetente'),
            ) ||
            !(await AssinaturaRedeService.verificarPayload(
              dados,
              exigirAssinatura: viaTunel || !ehLocal,
            ))) {
          ServidorRedeLocal.responderJson(
            request,
            {'sucesso': false, 'erro': 'Assinatura Ed25519 inválida.'},
            statusCode: HttpStatus.forbidden,
          );
          return true;
        }
      }

      if (cpf.isNotEmpty && lojaId.isNotEmpty) {
        final loja = await LojasService.carregarLojaPorId(lojaId);
        if (loja != null) {
          final cpfRemetente = authHttp.cpfRemetente.isNotEmpty
              ? authHttp.cpfRemetente
              : (AutorizadorLojaBalcao.extrairCpfRemetente(request) ??
                  (dados['assinanteCpf'] as String? ?? '')
                      .replaceAll(RegExp(r'\D'), ''));
          if (!ehLocal && cpfRemetente.isEmpty) {
            ServidorRedeLocal.responderJson(
              request,
              {
                'sucesso': false,
                'erro': 'Identificação do remetente obrigatória para sair ou remover membro.',
              },
              statusCode: HttpStatus.unauthorized,
            );
            return true;
          }
          if (cpfRemetente.isNotEmpty && cpfRemetente != cpf) {
            if (!AutorizadorLojaBalcao.cpfTemPermissao(
              cpfRemetente,
              loja,
              PermissaoLojaConst.gerenciarMembros,
            )) {
              ServidorRedeLocal.responderJson(
                request,
                {
                  'sucesso': false,
                  'erro': 'Sem permissão para remover outro membro.',
                },
                statusCode: HttpStatus.forbidden,
              );
              return true;
            }
          }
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
