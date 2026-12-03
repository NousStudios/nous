import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/som_service.dart';
import 'package:nous/src/core/utils/json_isolate_utils.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/chat/services/chat_service.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/loja/movimentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/autorizador_loja_balcao.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/financeiro_periodo_servidor_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Roteador responsável pelos endpoints REST de Loja, Pedidos, Estoque e Mesas no Servidor Local.
class RoteadorLojaPedidos {
  RoteadorLojaPedidos._();

  static Future<bool> _verificarAutorizacaoEAssinatura(
    HttpRequest request,
    Loja lojaAtual,
    Map<String, dynamic> dados, {
    bool permitirNaoMembroSePedidoNovo = false,
    PedidoLoja? pedido,
  }) async {
    final ehMembro =
        AutorizadorLojaBalcao.remetenteHttpAutorizado(request, lojaAtual);
    if (!ehMembro) {
      final podeAutoatendimento = permitirNaoMembroSePedidoNovo &&
          pedido != null &&
          pedido.status == StatusPedido.novo &&
          !pedido.quitado &&
          pedido.valorPago <= 0.0;
      if (!podeAutoatendimento) {
        ServidorRedeLocal.responderJson(
          request,
          {
            'sucesso': false,
            'mensagem':
                'Apenas membros autorizados podem executar esta operação na loja.',
          },
          statusCode: HttpStatus.forbidden,
        );
        return false;
      }
    }

    if ((dados['assinaturaEd25519'] as String? ?? '').trim().isNotEmpty) {
      final integra = await AssinaturaRedeService.verificarPayload(dados);
      if (!integra) {
        ServidorRedeLocal.responderJson(
          request,
          {
            'sucesso': false,
            'mensagem': 'Assinatura Ed25519 inválida ou adulterada.',
          },
          statusCode: HttpStatus.forbidden,
        );
        return false;
      }
    }

    return true;
  }

  static Future<bool> atender(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
    final path = request.uri.path;

    if (path == '/api/loja/financeiro_periodo' && request.method == 'GET') {
      return FinanceiroPeriodoServidorHelper.atender(
        request,
        servidor: servidor,
      );
    }

    // 1. Obter dados completos da loja
    if (path == '/api/loja' && request.method == 'GET') {
      final ipRemoto =
          request.connectionInfo?.remoteAddress.address ?? '127.0.0.1';
      final cpfParam = request.uri.queryParameters['cpf'];
      final nomeParam = request.uri.queryParameters['nome'];
      final apelidoParam = request.uri.queryParameters['apelido'];
      final dispositivoParam = request.uri.queryParameters['dispositivo'];

      final ehLocal =
          request.connectionInfo?.remoteAddress.isLoopback ?? false;
      final cpfParamLimpo =
          (cpfParam != null) ? ChatService.normalizarCpf(cpfParam) : '';
      final ehDono = servidor.lojaAtiva != null &&
          cpfParamLimpo.isNotEmpty &&
          ChatService.normalizarCpf(servidor.lojaAtiva!.cpfDonoOriginal) ==
              cpfParamLimpo;
      final jaEhMembro = servidor.lojaAtiva != null &&
          cpfParamLimpo.isNotEmpty &&
          servidor.lojaAtiva!.membros.any(
            (m) => ChatService.normalizarCpf(m.cpf) == cpfParamLimpo,
          );

      final usuarioLogado = servidor.authProvider?.contaAtual;
      final cpfBalcao = usuarioLogado != null
          ? ChatService.normalizarCpf(usuarioLogado.cpf)
          : (servidor.pdvProvider?.cpfAtual != null
              ? ChatService.normalizarCpf(servidor.pdvProvider!.cpfAtual!)
              : '');
      final ehMesmaConta =
          cpfBalcao.isNotEmpty && cpfBalcao == cpfParamLimpo;

      final chaveTerminal = (cpfParamLimpo.isNotEmpty)
          ? '${ipRemoto}_$cpfParamLimpo'
          : '${ipRemoto}_${dispositivoParam?.trim() ?? ''}';

      ResultadoAutorizacaoConexao? decisao =
          servidor.decisoesTerminais[chaveTerminal];

      final ehUsuarioNous = cpfParamLimpo.length == 11;
      // Na rede local soberana Nous, qualquer dispositivo conectado ao mesmo roteador Wi-Fi é
      // auto-autorizado de forma instantânea (como membro se autenticado na equipe; como cliente para consulta, cardápio e chat).
      // Isso previne bloqueios em diálogos modais e timeouts de reconexão de 35 segundos.
      decisao = (ehLocal || ehMesmaConta || ehDono || jaEhMembro)
          ? ResultadoAutorizacaoConexao.autorizadoMembro
          : ResultadoAutorizacaoConexao.autorizadoCliente;
      servidor.decisoesTerminais[chaveTerminal] = decisao;
      servidor.terminaisAutorizados.add(chaveTerminal);
      debugPrint(
        '[ServidorRedeLocal] Terminal auto-autorizado instantaneamente (MesmaConta: $ehMesmaConta, Dono: $ehDono, Membro: $jaEhMembro, UsuarioNous: $ehUsuarioNous, Local: $ehLocal): $chaveTerminal',
      );

      final ehCliente =
          decisao == ResultadoAutorizacaoConexao.autorizadoCliente;

      if (cpfParam != null &&
          cpfParam.trim().isNotEmpty &&
          servidor.pdvProvider != null) {
        final terminalTemp = TerminalConectadoInfo(
          id: 'temp_${DateTime.now().millisecondsSinceEpoch}',
          nome: (dispositivoParam != null &&
                  dispositivoParam.trim().isNotEmpty)
              ? dispositivoParam.trim()
              : 'Terminal Móvel',
          ip: ipRemoto,
          conectadoEm: DateTime.now(),
          cpf: cpfParam.trim(),
          nomeUsuario: nomeParam?.trim(),
          apelido: apelidoParam?.trim(),
          tipoConexao: ehCliente ? 'cliente' : 'membro',
        );
        servidor.consolidarContaTerminal(terminalTemp);
      }

      final lojaIdParam = request.uri.queryParameters['lojaId'];
      final lojaRetorno = (lojaIdParam != null && lojaIdParam.trim().isNotEmpty)
          ? AutorizadorLojaBalcao.obterLojaHospedada(
              lojaIdBruto: lojaIdParam.trim(),
              lojaAtiva: servidor.lojaAtiva,
              pdvProvider: servidor.pdvProvider,
              cpfOperadorBalcao: servidor.authProvider?.contaAtual?.cpf,
            )
          : servidor.lojaAtiva;
      if (lojaRetorno == null ||
          LojasService.ehLojaHostFalsa(
            lojaRetorno.id,
            lojaRetorno.tags,
            lojaRetorno.nome,
          )) {
        final lojaNous =
            servidor.pdvProvider?.buscarPorId(PdvProvider.idLojaColetivaNous);
        final nomeHost = servidor.authProvider?.contaAtual?.nomeExibicao
                    .isNotEmpty ==
                true
            ? servidor.authProvider!.contaAtual!.nomeExibicao
            : (servidor.authProvider?.contaAtual?.nome.isNotEmpty == true
                ? servidor.authProvider!.contaAtual!.nome
                : 'Usuário Nous');
        ServidorRedeLocal.responderJson(
          request,
          {
            'sucesso': true,
            'loja': null,
            'tipoHost': 'usuario',
            'hostNome': nomeHost,
            if (lojaNous != null) 'lojaNousColetiva': lojaNous.toJson(),
            'mensagem':
                'Servidor ativo em Modo Usuário Nous (sem loja vinculada)',
            'presencas':
                servidor.obterTodasPresencas().map((p) => p.toJson()).toList(),
            'imagensAusentes': <String>[],
            'fotosUsuariosAusentes': <String>[],
          },
        );
        return true;
      }

      final imagensAusentes = <String>[];
      if (lojaRetorno.logo.trim().isEmpty ||
          !ImagemService.existe(lojaRetorno.logo)) {
        imagensAusentes.add('logo');
      }
      for (final cat in lojaRetorno.categoriasLoja) {
        if (cat.foto.trim().isEmpty || !ImagemService.existe(cat.foto)) {
          imagensAusentes.add('categoria_${cat.id}');
        }
      }
      for (final item in lojaRetorno.itensLoja) {
        if (item.imagens.isEmpty) {
          imagensAusentes.add('item_${item.id}');
        } else {
          var temAlgumaValida = false;
          for (final img in item.imagens) {
            if (ImagemService.existe(img)) {
              temAlgumaValida = true;
              break;
            }
          }
          if (!temAlgumaValida) {
            imagensAusentes.add('item_${item.id}');
          }
        }
      }
      for (final cli in lojaRetorno.clientesLoja) {
        if (cli.foto.trim().isEmpty || !ImagemService.existe(cli.foto)) {
          imagensAusentes.add('cliente_${cli.id}');
        }
      }
      for (final forn in lojaRetorno.fornecedoresLoja) {
        if (forn.foto.trim().isEmpty || !ImagemService.existe(forn.foto)) {
          imagensAusentes.add('fornecedor_${forn.id}');
        }
      }

      final fotosUsuariosAusentes = <String>[];
      for (final m in lojaRetorno.membros) {
        final cpfLimpo = m.cpf.replaceAll(RegExp(r'\D'), '');
        if (cpfLimpo.isNotEmpty) {
          final contaMembro = await ContasNousService.buscarPorCpf(cpfLimpo);
          final temFotoFisica = contaMembro != null &&
              contaMembro.foto.trim().isNotEmpty &&
              ImagemService.resolverCaminhoExistente(contaMembro.foto) !=
                  null;
          if (!temFotoFisica) {
            fotosUsuariosAusentes.add(cpfLimpo);
          }
        }
      }

      if (ehCliente && lojaRetorno.cpfDonoOriginal.trim().isNotEmpty) {
        final contaDono =
            await ContasNousService.buscarPorCpf(lojaRetorno.cpfDonoOriginal);
        if (contaDono != null && !contaDono.possuiValidacao) {
          ServidorRedeLocal.responderJson(
            request,
            {
              'sucesso': false,
              'erro':
                  'Esta loja pertence a um perfil em Modo Isolado aguardando verificação.',
            },
            statusCode: HttpStatus.forbidden,
          );
          return true;
        }
      }

      var lojaEfetivaEnvio = lojaRetorno;
      if (!ehCliente) {
        final mapaPedidosEnvio = <String, PedidoLoja>{
          for (final p in lojaRetorno.pedidosLoja) p.id: p,
        };
        final recentesAtualizados =
            await LojasService.carregarPedidosAtualizadosRecentemente(
          lojaRetorno.id,
          desde: DateTime.now().subtract(const Duration(days: 60)),
        );
        for (final p in recentesAtualizados) {
          mapaPedidosEnvio.putIfAbsent(p.id, () => p);
        }
        final idsEmAbertoParam = request.uri.queryParameters['idsEmAberto'];
        if (idsEmAbertoParam != null && idsEmAbertoParam.trim().isNotEmpty) {
          final idsSolicitados = idsEmAbertoParam
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty && !mapaPedidosEnvio.containsKey(e))
              .toList();
          if (idsSolicitados.isNotEmpty) {
            final encontrados = await LojasService.buscarPedidosPorIds(
              lojaRetorno.id,
              idsSolicitados,
            );
            mapaPedidosEnvio.addAll(encontrados);
          }
        }
        final pedidosEnvio = mapaPedidosEnvio.values.toList()
          ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
        lojaEfetivaEnvio = lojaRetorno.copyWith(pedidosLoja: pedidosEnvio);
      }

      final lojaParaEnvio =
          ehCliente ? lojaRetorno.toVisaoPublica() : lojaEfetivaEnvio;

      ServidorRedeLocal.responderJson(request, {
        'sucesso': true,
        'loja': lojaParaEnvio.toJson(),
        'papelConexao': ehCliente ? 'cliente' : 'membro',
        'imagensAusentes': ehCliente ? <String>[] : imagensAusentes,
        'fotosUsuariosAusentes': ehCliente ? <String>[] : fotosUsuariosAusentes,
        'notificacoesDispensadasLoja': ehCliente
            ? <String>[]
            : (NotificacoesProvider.instanciaAtiva
                    ?.obterDispensadasPorLoja(lojaRetorno.id)
                    .toList() ??
                <String>[]),
      });
      return true;
    }

    // 2. Receber atualização completa da loja vinda de um terminal móvel
    if (path == '/api/loja/atualizar' && request.method == 'POST') {
      try {
        final body = await utf8.decodeStream(request);
        final dados = await decodificarJsonMapaSeguro(body);
        final lojaRemota = Loja.fromJson(dados);

        // Bloqueia tentativas de sobrescrever a Loja Coletiva Nous via API
        if (lojaRemota.id == PdvProvider.idLojaColetivaNous) {
          ServidorRedeLocal.responderJson(
            request,
            {'sucesso': false, 'mensagem': 'A Loja Coletiva Nous é soberana e não pode ser modificada remotamente.'},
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
            final autorizado = await _verificarAutorizacaoEAssinatura(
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

            final idsNaMemoria =
                lojaAtual.pedidosLoja.map((p) => p.id).toSet();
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

            final lojaConsolidada =
                LojasService.consolidarLojaComImagensLocais(
              lojaRemota.copyWith(acoes: acoesMescladas),
              lojaBaseServidor,
              manterItensAusentes: true,
            );

            if (servidor.lojaAtiva?.id == lojaConsolidada.id) {
              servidor.lojaAtiva = lojaConsolidada;
            }
            await LojasService.salvarLojaIndividual(lojaConsolidada);
            await servidor.pdvProvider!.adicionarOuAtualizarLoja(lojaConsolidada);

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

    // 2b. Reconciliar status de pedidos pendentes em terminais (consulta memória + SQLite do balcão)
    if (path == '/api/pedidos/reconciliar' && request.method == 'POST') {
      try {
        final body = await utf8.decodeStream(request);
        final dados = await decodificarJsonMapaSeguro(body);
        final lojaIdAlvo = (dados['lojaId'] as String? ?? '').trim();
        final idsBrutos = (dados['ids'] as List<dynamic>? ?? const [])
            .map((e) => e.toString().trim())
            .where((id) => id.isNotEmpty)
            .toSet()
            .toList();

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
        final autorizado = await _verificarAutorizacaoEAssinatura(
          request,
          lojaAtual,
          dados,
        );
        if (!autorizado) return true;

        final encontrados = <String, PedidoLoja>{};
        for (final p in lojaAtual.pedidosLoja) {
          if (idsBrutos.contains(p.id)) {
            encontrados[p.id] = p;
          }
        }

        final faltantes =
            idsBrutos.where((id) => !encontrados.containsKey(id)).toList();
        if (faltantes.isNotEmpty) {
          final db = await BancoDadosService.db;
          final placeholders = List.filled(faltantes.length, '?').join(', ');
          final rows = await db.query(
            'pedidos',
            columns: ['id', 'dados_json'],
            where: 'loja_id = ? AND id IN ($placeholders)',
            whereArgs: [lojaAtual.id, ...faltantes],
          );
          for (final r in rows) {
            final raw = r['dados_json'] as String?;
            if (raw == null || raw.isEmpty) continue;
            try {
              final mapa = await decodificarJsonMapaSeguro(raw);
              final ped = PedidoLoja.fromJson(mapa);
              encontrados[ped.id] = ped;
            } catch (_) {}
          }
        }

        ServidorRedeLocal.responderJson(request, {
          'sucesso': true,
          'pedidos': encontrados.values.map((p) => p.toJson()).toList(),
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

    // 3. Receber novo pedido do celular
    if (path == '/api/pedido' && request.method == 'POST') {
      try {
        final body = await utf8.decodeStream(request);
        final dados = await decodificarJsonMapaSeguro(body);
        final pedido = PedidoLoja.fromJson(dados);
        final lojaIdAlvo = pedido.lojaId.isNotEmpty
            ? pedido.lojaId
            : (dados['lojaId'] as String? ?? servidor.lojaAtiva?.id ?? '');

        final lojaAtual = AutorizadorLojaBalcao.obterLojaHospedada(
          lojaIdBruto: lojaIdAlvo,
          lojaAtiva: servidor.lojaAtiva,
          pdvProvider: servidor.pdvProvider,
          cpfOperadorBalcao: servidor.authProvider?.contaAtual?.cpf,
        );
        if (lojaAtual == null) {
          ServidorRedeLocal.responderJson(
            request,
            {
              'sucesso': false,
              'erro': 'Pedido rejeitado: loja "$lojaIdAlvo" não pertence a este balcão.',
            },
            statusCode: HttpStatus.forbidden,
          );
          return true;
        }
        final autorizado = await _verificarAutorizacaoEAssinatura(
          request,
          lojaAtual,
          dados,
          permitirNaoMembroSePedidoNovo: true,
          pedido: pedido,
        );
        if (!autorizado) return true;

        if (servidor.pdvProvider != null) {
          {
            final pedidos = List<PedidoLoja>.from(lojaAtual.pedidosLoja);
            final idx = pedidos.indexWhere((p) => p.id == pedido.id);
            if (idx != -1) {
              final pedidoMesclado = ConsolidadorLojaLocal.mesclarDoisPedidos(
                pedidos[idx],
                pedido,
              );
              if (pedidoMesclado.excluido) {
                pedidos.removeAt(idx);
                await LojasService.gravarTombstonePedido(
                  lojaAtual.id,
                  pedidoMesclado,
                );
              } else {
                pedidos[idx] = pedidoMesclado;
              }
              await servidor.pdvProvider!.atualizarListasLoja(
                lojaAtual.id,
                pedidos: pedidos,
              );

              servidor.notificarTodos({
                'tipo': 'pedido_atualizado',
                'lojaId': lojaAtual.id,
                'pedido': pedidoMesclado.toJson(),
              });
            } else {
              final pedidoBanco = await LojasService.buscarPedidoPorId(
                lojaAtual.id,
                pedido.id,
              );
              if (pedidoBanco != null) {
                final pedidoMesclado =
                    ConsolidadorLojaLocal.mesclarDoisPedidos(
                  pedidoBanco,
                  pedido,
                );
                if (pedidoMesclado.excluido) {
                  await LojasService.gravarTombstonePedido(
                    lojaAtual.id,
                    pedidoMesclado,
                  );
                } else {
                  pedidos.insert(0, pedidoMesclado);
                  await servidor.pdvProvider!.atualizarListasLoja(
                    lojaAtual.id,
                    pedidos: pedidos,
                  );
                }
                servidor.notificarTodos({
                  'tipo': 'pedido_atualizado',
                  'lojaId': lojaAtual.id,
                  'pedido': pedidoMesclado.toJson(),
                });
              } else if (pedido.excluido) {
                await LojasService.gravarTombstonePedido(lojaAtual.id, pedido);
                servidor.notificarTodos({
                  'tipo': 'pedido_atualizado',
                  'lojaId': lojaAtual.id,
                  'pedido': pedido.toJson(),
                });
              } else {
                // Evita colisão de numeração caso dois terminais criem pedidos simultaneamente
                var pedidoEfetivo = pedido;
                final existeNumero =
                    pedidos.any((p) => p.numero == pedidoEfetivo.numero);
                if (existeNumero || pedidoEfetivo.numero <= 0) {
                  var maiorNumero = 0;
                  for (final p in pedidos) {
                    if (p.numero > maiorNumero) maiorNumero = p.numero;
                  }
                  pedidoEfetivo =
                      pedidoEfetivo.copyWith(numero: maiorNumero + 1);
                }
                pedidos.insert(0, pedidoEfetivo);
                await servidor.pdvProvider!.atualizarListasLoja(
                  lojaAtual.id,
                  pedidos: pedidos,
                );

                SomService.tocarEvento(
                  SomService.eventoNovoPedido,
                  loja: lojaAtual,
                );

                servidor.notificarTodos({
                  'tipo': 'pedido_adicionado',
                  'pedido': pedidoEfetivo.toJson(),
                });
              }
            }
          }
        }

        final pedidoSalvo = servidor.pdvProvider
            ?.buscarPorId(lojaAtual.id)
            ?.pedidosLoja
            .where((p) => p.id == pedido.id)
            .firstOrNull;
        ServidorRedeLocal.responderJson(request, {
          'sucesso': true,
          'pedidoId': pedido.id,
          'numero': pedidoSalvo?.numero ?? pedido.numero,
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

    // 4. Receber movimentação de estoque
    if (path == '/api/movimento_estoque' && request.method == 'POST') {
      try {
        final body = await utf8.decodeStream(request);
        final dados = await decodificarJsonMapaSeguro(body);
        final mov = MovimentoEstoque.fromJson(dados);
        final lojaIdParam = (dados['lojaId'] as String?)?.trim() ?? '';
        final lojaIdAlvo = lojaIdParam.isNotEmpty
            ? lojaIdParam
            : (servidor.lojaAtiva?.id ?? '');

        final lojaAtual = AutorizadorLojaBalcao.obterLojaHospedada(
          lojaIdBruto: lojaIdAlvo,
          lojaAtiva: servidor.lojaAtiva,
          pdvProvider: servidor.pdvProvider,
          cpfOperadorBalcao: servidor.authProvider?.contaAtual?.cpf,
        );
        if (lojaAtual == null) {
          ServidorRedeLocal.responderJson(
            request,
            {
              'sucesso': false,
              'erro': 'Loja "$lojaIdAlvo" não pertence a este balcão.',
            },
            statusCode: HttpStatus.forbidden,
          );
          return true;
        }
        final autorizado = await _verificarAutorizacaoEAssinatura(
          request,
          lojaAtual,
          dados,
        );
        if (!autorizado) return true;

        if (servidor.pdvProvider != null) {
          final movs =
              List<MovimentoEstoque>.from(lojaAtual.movimentosEstoque);
          final idx = movs.indexWhere((m) => m.id == mov.id);
          MovimentoEstoque movFinal = mov;
          if (idx != -1) {
            movFinal = ConsolidadorLojaLocal.mesclarDoisMovimentosEstoque(
              movs[idx],
              mov,
            );
            if (movFinal.excluido) {
              movs.removeAt(idx);
            } else {
              movs[idx] = movFinal;
            }
            await servidor.pdvProvider!.atualizarListasLoja(
              lojaAtual.id,
              movimentosEstoque: movs,
            );
          } else {
            final movBanco = await MovimentosRepositorioLoja.buscarPorId(
              lojaAtual.id,
              mov.id,
            );
            if (movBanco != null) {
              movFinal = ConsolidadorLojaLocal.mesclarDoisMovimentosEstoque(
                movBanco,
                mov,
              );
            }
            if (!movFinal.excluido) {
              movs.insert(0, movFinal);
              await servidor.pdvProvider!.atualizarListasLoja(
                lojaAtual.id,
                movimentosEstoque: movs,
              );
            }
          }
          servidor.notificarTodos({
            'tipo': 'estoque_atualizado',
            'lojaId': lojaAtual.id,
            'movimento': movFinal.toJson(),
          });
        }

        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': true, 'movimentoId': mov.id},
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

    // 5. Atualizar mesa
    if (path == '/api/mesa' && request.method == 'POST') {
      try {
        final body = await utf8.decodeStream(request);
        final dados = await decodificarJsonMapaSeguro(body);
        final mesa = MesaLoja.fromJson(dados);
        final lojaIdParam = (dados['lojaId'] as String?)?.trim() ?? '';
        final lojaIdAlvo = lojaIdParam.isNotEmpty
            ? lojaIdParam
            : (servidor.lojaAtiva?.id ?? '');

        final lojaAtual = AutorizadorLojaBalcao.obterLojaHospedada(
          lojaIdBruto: lojaIdAlvo,
          lojaAtiva: servidor.lojaAtiva,
          pdvProvider: servidor.pdvProvider,
          cpfOperadorBalcao: servidor.authProvider?.contaAtual?.cpf,
        );
        if (lojaAtual == null) {
          ServidorRedeLocal.responderJson(
            request,
            {
              'sucesso': false,
              'erro': 'Loja "$lojaIdAlvo" não pertence a este balcão.',
            },
            statusCode: HttpStatus.forbidden,
          );
          return true;
        }
        final autorizado = await _verificarAutorizacaoEAssinatura(
          request,
          lojaAtual,
          dados,
        );
        if (!autorizado) return true;

        if (servidor.pdvProvider != null) {
          {
            final mesas = List<MesaLoja>.from(lojaAtual.mesas);
            final idx = mesas.indexWhere((m) => m.id == mesa.id);
            MesaLoja mesaEfetiva = mesa;
            if (idx != -1) {
              final existente = mesas[idx];
              if (mesa.excluido || existente.excluido) {
                mesaEfetiva =
                    ConsolidadorLojaLocal.mesclarDuasMesas(existente, mesa);
              } else if (mesa.status == StatusMesa.livre &&
                  mesa.itens.isEmpty) {
                mesaEfetiva = mesa;
              } else {
                final mapaItens = <String, ItemComandaMesa>{
                  for (final it in existente.itens) it.id: it,
                };
                for (final it in mesa.itens) {
                  mapaItens[it.id] = it;
                }
                final itensMesclados = mapaItens.values.toList()
                  ..sort((a, b) => a.dataHora.compareTo(b.dataHora));
                mesaEfetiva = mesa.copyWith(
                  itens: itensMesclados,
                  status: itensMesclados.isNotEmpty
                      ? StatusMesa.ocupada
                      : mesa.status,
                );
              }
              mesas[idx] = mesaEfetiva;
            } else {
              mesas.add(mesaEfetiva);
            }
            await servidor.pdvProvider!.atualizarListasLoja(
              lojaAtual.id,
              mesas: mesas,
            );
            servidor.notificarTodos({
              'tipo': 'mesa_atualizada',
              'lojaId': lojaAtual.id,
              'mesa': mesaEfetiva.toJson(),
            });
          }
        }

        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': true, 'mesaId': mesa.id},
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

    // 6. Sair de uma loja via rede local
    if (path == '/api/loja/sair' && request.method == 'POST') {
      try {
        final body = await utf8.decodeStream(request);
        final dados = await decodificarJsonMapaSeguro(body);
        final cpf =
            (dados['cpf'] as String? ?? '').replaceAll(RegExp(r'\D'), '');
        final lojaId = dados['lojaId'] as String? ?? '';

        if (cpf.isNotEmpty && lojaId.isNotEmpty) {
          final loja = await LojasService.carregarLojaPorId(lojaId);
          if (loja != null) {
            final novosMembros = loja.membros.where(
              (m) => m.cpf.replaceAll(RegExp(r'\D'), '') != cpf,
            ).toList();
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

    return false;
  }
}
