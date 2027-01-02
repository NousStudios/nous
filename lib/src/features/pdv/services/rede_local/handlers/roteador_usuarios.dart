import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/assinatura_http_helper.dart';
import 'package:nous/src/core/utils/json_isolate_utils.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/services/contas_excluidas_service.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/referencia_loja.dart';
import 'package:nous/src/features/pdv/services/dados_locais_service.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/loja/lojas_excluidas_service.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/sincronizador_usuarios_mesclagem_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/seguranca_servidor_relay.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:nous/src/features/timeline/services/timeline_service.dart';

/// Roteador responsável pelos endpoints REST de Identidade, Usuários e Perfis no Servidor Local.
class RoteadorUsuarios {
  RoteadorUsuarios._();

  static Future<bool> atender(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
    final path = request.uri.path;

    // 1. Obter dados cadastrais da Identidade do Usuário por CPF
    if (path == '/api/usuario' && request.method == 'GET') {
      final cpfParam = request.uri.queryParameters['cpf'];
      if (cpfParam == null || cpfParam.trim().isEmpty) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'mensagem': 'CPF não informado'},
          statusCode: HttpStatus.badRequest,
        );
        return true;
      }

      final viaTunel = AssinaturaHttpHelper.veioViaTunel(request);
      final ehLocal = AssinaturaHttpHelper.ehLoopbackDireto(request);
      final authHttp = await AssinaturaHttpHelper.verificarRequisicao(
        request,
        exigirAssinatura: viaTunel,
        exigirChavePublica: viaTunel,
      );
      if (!authHttp.autorizado) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'mensagem': authHttp.motivo},
          statusCode: authHttp.statusErro,
        );
        return true;
      }

      var conta = await ContasNousService.buscarPorCpf(cpfParam.trim());
      if (conta == null &&
          !await ContasExcluidasService.estaExcluido(cpfParam.trim())) {
        final dadosAuto =
            await DadosLocaisService.buscarPorDocumento(cpfParam.trim());
        if (dadosAuto != null && dadosAuto.nome.trim().isNotEmpty) {
          conta = UsuarioNous(
            cpf: cpfParam.trim(),
            nome: dadosAuto.nome.trim(),
            dataNascimento: dadosAuto.dataNascimento,
            foto: dadosAuto.foto,
          );
          await ContasNousService.salvar(conta);
          debugPrint(
            '[ServidorRedeLocal] Conta unificada e salva no balcão a partir de dados locais para CPF $cpfParam (${conta.nome})',
          );
        } else if (servidor.lojaAtiva != null) {
          final digitos = cpfParam.replaceAll(RegExp(r'\D'), '');
          final membro = servidor.lojaAtiva!.membros
              .where(
                (m) => m.cpf.replaceAll(RegExp(r'\D'), '') == digitos,
              )
              .firstOrNull;
          if (membro != null && membro.nome.trim().isNotEmpty) {
            conta = UsuarioNous(
              cpf: cpfParam.trim(),
              nome: membro.nome.trim(),
              dataNascimento: '',
            );
            await ContasNousService.salvar(conta);
          }
        }
      }

      if (conta == null) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'mensagem': 'Usuário não encontrado'},
          statusCode: HttpStatus.notFound,
        );
        return true;
      }

      if (conta.foto.isNotEmpty) {
        final resolvida = ImagemService.resolverCaminhoExistente(conta.foto);
        if (resolvida != null && resolvida != conta.foto) {
          conta = conta.copyWith(foto: resolvida);
          await ContasNousService.salvar(conta);
        }
      }

      final cpfAlvoLimpo = conta.cpf.replaceAll(RegExp(r'\D'), '');
      final podeVerPrivado = ehLocal ||
          (authHttp.autenticadoComChave && authHttp.cpfRemetente == cpfAlvoLimpo);

      ServidorRedeLocal.responderJson(request, {
        'sucesso': true,
        'usuario': podeVerPrivado ? conta.toJson() : conta.toJsonPublico(),
      });
      return true;
    }

    // 2. Salvar ou atualizar Identidade do Usuário
    if ((path == '/api/usuario' || path == '/api/usuario/atualizar') &&
        request.method == 'POST') {
      try {
        final body = await SegurancaServidorRelay.lerBodyTextoComLimite(request);
        if (body == null) return true;
        final dados = await decodificarJsonMapaSeguro(body);
        var usuario = UsuarioNous.fromJson(dados);
        final contaExistente =
            await ContasNousService.buscarPorCpf(usuario.cpf);
        final viaTunel = AssinaturaHttpHelper.veioViaTunel(request);
        final ehLocal = AssinaturaHttpHelper.ehLoopbackDireto(request);
        final exigeSig = viaTunel ||
            (!ehLocal &&
                contaExistente != null &&
                contaExistente.chavePublica.trim().isNotEmpty);
        final permitirTofu = contaExistente == null &&
            viaTunel &&
            usuario.chavePublica.trim().isNotEmpty;
        final authHttp = await AssinaturaHttpHelper.verificarRequisicao(
          request,
          corpo: body,
          exigirAssinatura: exigeSig,
          exigirChavePublica: viaTunel && !permitirTofu,
          cpfEsperado: usuario.cpf,
        );
        if (!authHttp.autorizado) {
          ServidorRedeLocal.responderJson(
            request,
            {'sucesso': false, 'erro': authHttp.motivo},
            statusCode: authHttp.statusErro,
          );
          return true;
        }

        if (usuario.foto.isNotEmpty) {
          final fotoResolvida =
              ImagemService.resolverCaminhoExistente(usuario.foto);
          if (fotoResolvida != null) {
            usuario = usuario.copyWith(foto: fotoResolvida);
          }
        }
        if (usuario.fotoPublica.isNotEmpty) {
          final fotoPubResolvida =
              ImagemService.resolverCaminhoExistente(usuario.fotoPublica);
          if (fotoPubResolvida != null) {
            usuario = usuario.copyWith(fotoPublica: fotoPubResolvida);
          }
        }

        if (contaExistente != null) {
          final fotoLocalValida = contaExistente.foto.isNotEmpty &&
              ImagemService.existe(contaExistente.foto);
          final fotoRemotaValida =
              usuario.foto.isNotEmpty && ImagemService.existe(usuario.foto);
          final fotoPubLocalValida = contaExistente.fotoPublica.isNotEmpty &&
              ImagemService.existe(contaExistente.fotoPublica);
          final fotoPubRemotaValida = usuario.fotoPublica.isNotEmpty &&
              ImagemService.existe(usuario.fotoPublica);
          usuario = contaExistente.mesclarCom(
            usuario,
            priorizarOutro: true,
          );
          if (!fotoRemotaValida && fotoLocalValida) {
            usuario = usuario.copyWith(foto: contaExistente.foto);
          }
          if (!fotoPubRemotaValida && fotoPubLocalValida) {
            usuario = usuario.copyWith(fotoPublica: contaExistente.fotoPublica);
          }
        }

        await ContasNousService.salvar(usuario);

        servidor.pdvProvider?.sincronizarDadosUsuarioEmLojas(usuario);

        servidor.authProvider?.atualizarContaNoCache(usuario);
        servidor.pdvProvider?.notificarMudanca();

        if (servidor.authProvider != null &&
            (servidor.authProvider!.contaAtual?.cpf == usuario.cpf ||
                servidor.authProvider!.cpf == usuario.cpf)) {
          await servidor.authProvider!.recarregarConta();
        }

        servidor.notificarTodos({
          'tipo': 'usuario_atualizado',
          'usuario': usuario.toJson(),
        });

        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': true, 'usuario': usuario.toJson()},
        );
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

    // 3. Sincronização em massa de contas de usuários (GET)
    if (path == '/api/usuarios' && request.method == 'GET') {
      final viaTunel = AssinaturaHttpHelper.veioViaTunel(request);
      final ehLocal = AssinaturaHttpHelper.ehLoopbackDireto(request);
      final authHttp = await AssinaturaHttpHelper.verificarRequisicao(
        request,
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
      await ContasNousService.varrerECorrigirBanco();
      final excluidos = await ContasExcluidasService.carregarTodas();
      final contas = await ContasNousService.carregarTodas();
      final contasValidas = contas.where((c) {
        final cpfLimpo = c.cpf.replaceAll(RegExp(r'\D'), '');
        return cpfLimpo.length == 11 && c.nome.toLowerCase() != 'blackview';
      }).toList();

      // Nunca expõe dados civis privados de outras contas em /api/usuarios.
      ServidorRedeLocal.responderJson(request, {
        'sucesso': true,
        'usuarios': contasValidas.map((c) {
          final cpfLimpo = c.cpf.replaceAll(RegExp(r'\D'), '');
          final ehPropria = ehLocal ||
              (authHttp.autenticadoComChave &&
                  authHttp.cpfRemetente == cpfLimpo);
          return ehPropria ? c.toJson() : c.toJsonPublico();
        }).toList(),
        'excluidos': ehLocal || authHttp.autenticadoComChave
            ? excluidos.map((e) => e.toJson()).toList()
            : const [],
      });
      return true;
    }

    // 4. Sincronização em massa de contas de usuários (POST)
    if (path == '/api/usuarios' && request.method == 'POST') {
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
        final excluidosRecebidos = (dados['excluidos'] as List<dynamic>?) ?? [];
        var houveExclusao = false;
        for (final ex in excluidosRecebidos) {
          if (ex is Map<String, dynamic>) {
            final cpfEx = ChatService.normalizarCpf(ex['cpf']?.toString() ?? '');
            if (cpfEx.length != 11) continue;
            // Impede exclusão de contas de terceiros pela rede.
            if (!ehLocal && (!authHttp.autenticadoComChave || cpfEx != cpfAuth)) {
              continue;
            }
            await ContasExcluidasService.salvarRegistro(
              ContaExcluidaNous.fromMap(ex),
            );
            servidor.notificarTodos({
              'tipo': 'usuario_nous_excluido',
              'cpf': cpfEx,
              'registro': ex,
            });
            houveExclusao = true;
          }
        }
        if (houveExclusao) {
          await ContasNousService.varrerECorrigirBanco();
          await servidor.authProvider?.carregarCacheContas();
        }
        final lista = (dados['usuarios'] as List<dynamic>?) ?? [];
        for (final item in lista) {
          if (item is Map<String, dynamic>) {
            final u = UsuarioNous.fromJson(item);
            final cpfLimpo = ChatService.normalizarCpf(u.cpf);
            if (cpfLimpo.length == 11 && u.nome.toLowerCase() != 'blackview') {
              final existente = await ContasNousService.buscarPorCpf(u.cpf);
              // Fora de loopback, só permite alterar conta existente do próprio CPF autenticado.
              if (existente != null &&
                  !ehLocal &&
                  (!authHttp.autenticadoComChave || cpfLimpo != cpfAuth)) {
                continue;
              }
              if (existente == null) {
                await ContasNousService.salvar(u);
                servidor.pdvProvider?.sincronizarDadosUsuarioEmLojas(u);
              } else {
                final mesclada =
                    SincronizadorUsuariosMesclagemHelper.mesclarUsuarios(
                  existente,
                  u,
                );
                await ContasNousService.salvar(mesclada);
                servidor.pdvProvider?.sincronizarDadosUsuarioEmLojas(mesclada);
              }
            }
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

    // 5. Sincronização Pan-Dispositivo de Perfis e Lojas por CPF
    if (path == '/api/sincronizar_perfis_usuario' && request.method == 'POST') {
      try {
        final body = await SegurancaServidorRelay.lerBodyTextoComLimite(request);
        if (body == null) return true;
        final dados = await decodificarJsonMapaSeguro(body);
        final cpf =
            (dados['cpf'] as String? ?? '').replaceAll(RegExp(r'\D'), '');
        final viaTunel = AssinaturaHttpHelper.veioViaTunel(request);
        final ehLocal = AssinaturaHttpHelper.ehLoopbackDireto(request);
        final contaAlvo =
            cpf.length == 11 ? await ContasNousService.buscarPorCpf(cpf) : null;
        final exigeSig = viaTunel ||
            (!ehLocal &&
                cpf.length == 11 &&
                contaAlvo != null &&
                contaAlvo.chavePublica.trim().isNotEmpty);
        final authHttp = await AssinaturaHttpHelper.verificarRequisicao(
          request,
          corpo: body,
          exigirAssinatura: exigeSig,
          exigirChavePublica: viaTunel,
          cpfEsperado: cpf,
        );
        if (!authHttp.autorizado) {
          ServidorRedeLocal.responderJson(
            request,
            {'sucesso': false, 'erro': authHttp.motivo},
            statusCode: authHttp.statusErro,
          );
          return true;
        }
        if (cpf.isNotEmpty) {
          final lojasExcluidasRecebidas =
              dados['lojasExcluidas'] as List<dynamic>? ?? [];
          for (final exJson in lojasExcluidasRecebidas) {
            if (exJson is! Map<String, dynamic>) continue;
            final reg = LojaExcluidaNous.fromMap(exJson);
            if (reg.lojaId.isEmpty) continue;
            final lojaAlvo = await LojasService.carregarLojaPorId(reg.lojaId);
            final donoLoja = ChatService.normalizarCpf(
              lojaAlvo?.cpfDonoOriginal ?? reg.cpfDono,
            );
            // Só permite excluir fisicamente uma loja se for loopback ou dono autenticado.
            if (!ehLocal &&
                (!authHttp.autenticadoComChave ||
                    donoLoja.isEmpty ||
                    donoLoja != authHttp.cpfRemetente)) {
              continue;
            }
            await LojasExcluidasService.salvarRegistro(reg);
            await LojasService.excluirLojaFisicamenteDoBanco(reg.lojaId);
            await servidor.pdvProvider?.excluirLoja(
              reg.lojaId,
              originadaDaRede: true,
            );
            servidor.limparLojaAtivaSeFor(reg.lojaId);
          }

          final referenciasRecebidas =
              dados['referencias'] as List<dynamic>? ?? [];
          final lojasRecebidas = dados['lojas'] as List<dynamic>? ?? [];

          for (final lJson in lojasRecebidas) {
            try {
              final loja = Loja.fromJson(lJson as Map<String, dynamic>);
              if (loja.excluido ||
                  LojasService.ehLojaHostFalsa(loja.id, loja.tags, loja.nome) ||
                  await LojasExcluidasService.estaExcluida(loja.id)) {
                continue;
              }
              final lojaExistente =
                  await LojasService.carregarLojaPorId(loja.id);
              if (lojaExistente != null && !ehLocal) {
                final cpfAuth = authHttp.cpfRemetente;
                final ehDono = ChatService.normalizarCpf(
                        lojaExistente.cpfDonoOriginal) ==
                    cpfAuth;
                final ehMembro = lojaExistente.membros.any(
                  (m) => ChatService.normalizarCpf(m.cpf) == cpfAuth,
                );
                if (!authHttp.autenticadoComChave || (!ehDono && !ehMembro)) {
                  continue;
                }
              }
              final lojaMesclada =
                  LojasService.consolidarLojaComImagensLocais(
                loja,
                lojaExistente,
                manterItensAusentes: true,
              );
              final existentesBanco = await PedidosRepositorioLoja.buscarPorIds(
                loja.id,
                lojaMesclada.pedidosLoja.map((p) => p.id),
              );
              final lojaConsolidada = existentesBanco.isEmpty
                  ? lojaMesclada
                  : lojaMesclada.copyWith(
                      pedidosLoja:
                          ConsolidadorLojaLocal.protegerPedidosNaoMesclados(
                        novos: lojaMesclada.pedidosLoja,
                        locais: existentesBanco.values.toList(),
                      ),
                    );
              await LojasService.salvarLojaIndividual(lojaConsolidada);
              if (servidor.pdvProvider != null) {
                await servidor.pdvProvider!.adicionarOuAtualizarLoja(lojaConsolidada);
                if (lojaConsolidada.pedidosProgramados.isNotEmpty) {
                  servidor.pdvProvider!
                      .verificarEGerarPedidosProgramados(lojaConsolidada.id)
                      .ignore();
                }
              }
              if (servidor.lojaAtiva?.id == lojaConsolidada.id) {
                servidor.lojaAtiva = lojaConsolidada;
                servidor.notificarLojaAtualizada(lojaConsolidada);
              }
              await _extrairContasNousDeLoja(lojaConsolidada);
            } catch (e) {
              debugPrint('[ServidorRedeLocal] Erro ao salvar loja recebida: $e');
            }
          }

          for (final rJson in referenciasRecebidas) {
            try {
              final ref =
                  ReferenciaLoja.fromJson(rJson as Map<String, dynamic>);
              if (LojasService.ehLojaHostFalsa(ref.lojaId)) {
                continue;
              }
              await LojasService.adicionarReferencia(cpf, ref);
            } catch (e) {
              debugPrint(
                '[ServidorRedeLocal] Erro ao salvar referência recebida: $e',
              );
            }
          }

          final cpfServidor =
              servidor.authProvider?.cpf.replaceAll(RegExp(r'\D'), '') ?? '';

          final referenciasLocais =
              await LojasService.carregarReferencias(cpf);
          final referenciasValidas = <ReferenciaLoja>[];
          final lojasDoServidor = <Map<String, dynamic>>[];
          final idsLojasColetadas = <String>{};

          Future<Map<String, dynamic>> prepararLojaResposta(Loja loja) async {
            var lojaEnvio = loja;
            try {
              final recentes =
                  await PedidosRepositorioLoja.carregarAtualizadosRecentemente(
                loja.id,
                desde: DateTime.now().subtract(const Duration(days: 30)),
              );
              if (recentes.isNotEmpty) {
                final mapa = {for (final p in loja.pedidosLoja) p.id: p};
                for (final p in recentes) {
                  final atual = mapa[p.id];
                  mapa[p.id] = atual == null
                      ? p
                      : ConsolidadorLojaLocal.mesclarDoisPedidos(atual, p);
                }
                lojaEnvio = loja.copyWith(pedidosLoja: mapa.values.toList());
              }
            } catch (_) {}
            return LojasService.sanitizarCaminhosImagens(lojaEnvio).toJson();
          }

          for (final r in referenciasLocais) {
            final l = await LojasService.carregarLojaPorId(r.lojaId);
            if (l != null) {
              final cpfDonoDigitos =
                  l.cpfDonoOriginal.replaceAll(RegExp(r'\D'), '');
              final ehMembro = l.membros.any(
                (m) => m.cpf.replaceAll(RegExp(r'\D'), '') == cpf,
              );
              if (ehMembro || cpfDonoDigitos == cpf) {
                referenciasValidas.add(r);
                idsLojasColetadas.add(l.id);
                lojasDoServidor.add(await prepararLojaResposta(l));
              } else {
                await LojasService.removerReferencia(cpf, r.lojaId);
              }
            } else {
              await LojasService.removerReferencia(cpf, r.lojaId);
            }
          }

          final lojasProprias = await LojasService.carregar(cpf);
          for (final lp in lojasProprias) {
            if (idsLojasColetadas.add(lp.id)) {
              lojasDoServidor.add(await prepararLojaResposta(lp));
            }
          }

          // Inclui lojas hospedadas no servidor onde o solicitante participa como membro
          final todasLojasServidor = <Loja>[
            ...?servidor.pdvProvider?.lojas,
            if (cpfServidor.isNotEmpty) ...await LojasService.carregar(cpfServidor),
          ];
          if (cpfServidor.isNotEmpty) {
            final refsServidor = await LojasService.carregarReferencias(cpfServidor);
            for (final ref in refsServidor) {
              final l = await LojasService.carregarLojaPorId(ref.lojaId);
              if (l != null && !todasLojasServidor.any((item) => item.id == l.id)) {
                todasLojasServidor.add(l);
              }
            }
          }
          for (final ls in todasLojasServidor) {
            if (LojasService.ehLojaHostFalsa(ls.id, ls.tags, ls.nome)) continue;
            await _extrairContasNousDeLoja(ls);
            final ehMembro = ls.membros.any(
              (m) => m.cpf.replaceAll(RegExp(r'\D'), '') == cpf,
            );
            final ehDono = ls.cpfDonoOriginal.replaceAll(RegExp(r'\D'), '') == cpf;
            if (ehMembro || ehDono) {
              if (idsLojasColetadas.add(ls.id)) {
                lojasDoServidor.add(await prepararLojaResposta(ls));
                final novaRef = ReferenciaLoja(
                  lojaId: ls.id,
                  cpfDonoOriginal: ls.cpfDonoOriginal,
                );
                referenciasValidas.add(novaRef);
                await LojasService.adicionarReferencia(cpf, novaRef);
              }
            }
          }

          final lojasExcluidasServidor =
              await LojasExcluidasService.carregarTodas();
          ServidorRedeLocal.responderJson(request, {
            'sucesso': true,
            'referencias':
                referenciasValidas.map((r) => r.toJson()).toList(),
            'lojas': lojasDoServidor,
            'lojasExcluidas':
                lojasExcluidasServidor.map((e) => e.toJson()).toList(),
          });
          return true;
        }

        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'erro': 'CPF vazio'},
          statusCode: HttpStatus.badRequest,
        );
        return true;
      } catch (e) {
        debugPrint(
          '[ServidorRedeLocal] Erro em /api/sincronizar_perfis_usuario: $e',
        );
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'erro': e.toString()},
          statusCode: HttpStatus.internalServerError,
        );
        return true;
      }
    }

    if (path == '/api/timeline/sincronizar' && request.method == 'POST') {
      try {
        final viaTunel = AssinaturaHttpHelper.veioViaTunel(request);
        final ehLocal = AssinaturaHttpHelper.ehLoopbackDireto(request);
        final corpo = await SegurancaServidorRelay.lerBodyTextoComLimite(request);
        if (corpo == null) return true;
        final authHttp = await AssinaturaHttpHelper.verificarRequisicao(
          request,
          corpo: corpo,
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
        DateTime? desde;
        int offset = 0;
        String cpfSolicitante = authHttp.autenticadoComChave
            ? authHttp.cpfRemetente
            : (ehLocal ? authHttp.cpfRemetente : '');
        if (corpo.trim().isNotEmpty) {
          final snapshotCliente = await decodificarJsonMapaSeguro(corpo);
          if (cpfSolicitante.isEmpty && ehLocal) {
            cpfSolicitante =
                (snapshotCliente['remetenteCpf']?.toString() ?? '')
                    .replaceAll(RegExp(r'\D'), '');
          }
          final rawDesde = snapshotCliente['desde'] as String?;
          if (rawDesde != null && rawDesde.isNotEmpty) {
            desde = DateTime.tryParse(rawDesde);
          }
          offset = (snapshotCliente['offset'] as num?)?.toInt() ?? 0;
          await TimelineService.mesclarSnapshotSocial(snapshotCliente);
          final pubsPublicas = (snapshotCliente['publicacoes'] as List? ?? const [])
              .whereType<Map>()
              .where((p) => p['somenteSeguidores'] != true)
              .toList();
          final snapBroadcast = <String, dynamic>{
            if (pubsPublicas.isNotEmpty) 'publicacoes': pubsPublicas,
            if ((snapshotCliente['stories'] as List?)?.isNotEmpty == true)
              'stories': snapshotCliente['stories'],
            if ((snapshotCliente['reacoes'] as List?)?.isNotEmpty == true)
              'reacoes': snapshotCliente['reacoes'],
            if ((snapshotCliente['comentarios'] as List?)?.isNotEmpty == true)
              'comentarios': snapshotCliente['comentarios'],
            if ((snapshotCliente['idsPublicacoesExcluidas'] as List?)
                    ?.isNotEmpty ==
                true)
              'idsPublicacoesExcluidas':
                  snapshotCliente['idsPublicacoesExcluidas'],
            if ((snapshotCliente['idsStoriesExcluidos'] as List?)?.isNotEmpty ==
                true)
              'idsStoriesExcluidos': snapshotCliente['idsStoriesExcluidos'],
            if ((snapshotCliente['idsComentariosExcluidos'] as List?)
                    ?.isNotEmpty ==
                true)
              'idsComentariosExcluidos':
                  snapshotCliente['idsComentariosExcluidos'],
          };
          if (snapBroadcast.isNotEmpty) {
            servidor.notificarTodos({
              'tipo': 'timeline_snapshot_atualizado',
              'snapshot': snapBroadcast,
            });
          }
        }
        final contaSolicitante = cpfSolicitante.length == 11
            ? await ContasNousService.buscarPorCpf(cpfSolicitante)
            : null;
        final snapshotServidor = await TimelineService.exportarSnapshotSocial(
          desde: desde,
          offset: offset,
          cpfDestinatario: cpfSolicitante,
          seguindoCpfs: contaSolicitante?.seguindo ?? const [],
          filtrarPrivacidadeParaDestinatario: true,
        );
        ServidorRedeLocal.responderJson(request, {
          'sucesso': true,
          'snapshot': snapshotServidor,
        });
        return true;
      } catch (e) {
        debugPrint('[ServidorRedeLocal] Erro em /api/timeline/sincronizar: $e');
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

  static Future<void> _extrairContasNousDeLoja(Loja loja) async {
    if (loja.id == 'loja_nous_coletiva') return;
    try {
      for (final m in loja.membros) {
        final mCpf = m.cpf.replaceAll(RegExp(r'\D'), '');
        final nomeLower = m.nome.trim().toLowerCase();
        if (mCpf.length == 11) {
          final existente = await ContasNousService.buscarPorCpf(mCpf);
          if (existente == null &&
              m.nome.trim().isNotEmpty &&
              nomeLower != 'blackview' &&
              nomeLower != 'celular' &&
              nomeLower != 'usuário nous' &&
              nomeLower != 'usuario nous') {
            await ContasNousService.salvar(
              UsuarioNous(
                cpf: mCpf,
                nome: m.nome.trim(),
                apelido: m.nome.trim(),
                dataNascimento: '',
              ),
            );
          }
        }
      }
      for (final c in loja.clientesLoja) {
        final cCpf = c.cnpj.replaceAll(RegExp(r'\D'), '');
        if (cCpf.length == 11) {
          final existente = await ContasNousService.buscarPorCpf(cCpf);
          if (existente == null &&
              c.nome.trim().isNotEmpty &&
              c.nome.toLowerCase() != 'blackview' &&
              c.nome.toLowerCase() != 'celular') {
            await ContasNousService.salvar(
              UsuarioNous(
                cpf: cCpf,
                nome: c.nome.trim(),
                apelido: c.nome.trim(),
                foto: c.foto,
                dataNascimento: '',
              ),
            );
          } else if (existente != null && existente.foto.isEmpty && c.foto.isNotEmpty) {
            await ContasNousService.salvar(existente.copyWith(foto: c.foto));
          }
        }
      }
    } catch (_) {}
  }
}
