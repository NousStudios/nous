import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';
import 'package:nous/src/features/auth/services/contas_excluidas_service.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/membro_loja.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/terminal_conectado_info.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/imagem_service.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_lww_e_midias.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/loja/lojas_excluidas_service.dart';
import 'package:nous/src/features/pdv/services/loja/movimentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/cliente_ws_message_handler.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/sincronizador_usuarios_mesclagem_helper.dart';

/// Processa eventos WebSocket de sincronização de loja e entidades operacionais do PDV.
class ClienteWsLojaSyncHelper {
  /// Tenta processar a mensagem caso pertença à sincronização da loja ou PDV.
  /// Retorna `true` se o tipo de evento foi tratado por este helper.
  static Future<bool> tentarProcessar(
    String? tipo,
    Map<String, dynamic> dados,
    ClienteWsContext ctx,
  ) async {
    if (tipo == 'dados_iniciais' || tipo == 'loja_atualizada') {
      await _processarDadosIniciaisOuLojaAtualizada(dados, ctx);
      return true;
    }

    if (tipo == 'pedido_adicionado' || tipo == 'pedido_atualizado') {
      await _processarPedido(dados, ctx);
      return true;
    }

    if (tipo == 'cliente_atualizado') {
      await _processarCliente(dados, ctx);
      return true;
    }

    if (tipo == 'estoque_atualizado') {
      await _processarEstoque(dados, ctx);
      return true;
    }

    if (tipo == 'mesa_atualizada') {
      await _processarMesa(dados, ctx);
      return true;
    }

    return false;
  }

  static Future<void> _processarDadosIniciaisOuLojaAtualizada(
    Map<String, dynamic> dados,
    ClienteWsContext ctx,
  ) async {
    if (dados['loja'] != null && ctx.pdvProvider != null) {
      ctx.definirAplicandoAtualizacaoRemota(true);
      try {
        final lojaBruta = Loja.fromJson(dados['loja'] as Map<String, dynamic>);
        if (lojaBruta.excluido ||
            await LojasExcluidasService.estaExcluida(lojaBruta.id)) {
          return;
        }
        final lojaRemotaComImagens = await ctx.sincronizarImagensRemotas(lojaBruta);

        final lojaLocalExistente = ctx.pdvProvider!.buscarPorId(lojaBruta.id) ??
            await LojasService.carregarLojaPorId(lojaBruta.id);

        final lojaConsolidada = LojasService.consolidarLojaComImagensLocais(
          lojaRemotaComImagens,
          lojaLocalExistente,
          manterItensAusentes: true,
        );

        final lojaSincAtual = ctx.obterLojaSincronizada();
        final ehLojaAtivaServidor = dados['ehLojaAtivaServidor'] == true;
        if (dados['tipo'] == 'dados_iniciais' ||
            ehLojaAtivaServidor ||
            (lojaSincAtual != null &&
                lojaSincAtual.id == lojaConsolidada.id)) {
          ctx.definirLojaSincronizada(lojaConsolidada);
        }
        await ctx.pdvProvider!.adicionarOuAtualizarLoja(lojaConsolidada);
        await ctx.vincularLojaSeNecessario(lojaConsolidada);

        final notificacoesDispensadas =
            (dados['notificacoesDispensadasLoja'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList();
        if (notificacoesDispensadas != null && notificacoesDispensadas.isNotEmpty) {
          NotificacoesProvider.instanciaAtiva?.dispensarNotificacoesLoja(
            lojaConsolidada.id,
            notificacoesDispensadas,
            originadoDaRede: true,
          );
        }

        if (lojaLocalExistente != null && dados['tipo'] == 'dados_iniciais') {
          final pedidosAtivosAusentesNoSnapshot = lojaLocalExistente.pedidosLoja
              .where(
                (pLoc) =>
                    !pLoc.excluido &&
                    ((pLoc.status != StatusPedido.concluido &&
                            pLoc.status != StatusPedido.cancelado) ||
                        pLoc.aPrazoEmAberto) &&
                    !lojaBruta.pedidosLoja.any((pRem) => pRem.id == pLoc.id),
              )
              .toList();

          // Reconciliação bidirecional de pedidos modificados/quitados nos últimos 30 dias
          // + pedidos em aberto locais, garantindo que abates de fiado feitos em outro
          // aparelho subam para o servidor mesmo após rotação de chave no WebSocket.
          final mapaParaEnviar = <String, PedidoLoja>{
            for (final p in lojaLocalExistente.pedidosLoja)
              if (!p.excluido &&
                  (p.aPrazoEmAberto ||
                      p.status == StatusPedido.novo ||
                      p.status == StatusPedido.aceito ||
                      p.pagamentosFiado.isNotEmpty))
                p.id: p,
          };
          try {
            final recentesDb =
                await PedidosRepositorioLoja.carregarAtualizadosRecentemente(
              lojaConsolidada.id,
              desde: DateTime.now().subtract(const Duration(days: 30)),
            );
            for (final pDb in recentesDb) {
              if (pDb.excluido) continue;
              final atual = mapaParaEnviar[pDb.id];
              mapaParaEnviar[pDb.id] = atual == null
                  ? pDb
                  : ConsolidadorLojaLocal.mesclarDoisPedidos(atual, pDb);
            }
          } catch (_) {}

          final idsAusentes =
              pedidosAtivosAusentesNoSnapshot.map((p) => p.id).toList();
          final pedidosParaEnviar = mapaParaEnviar.values.toList();

          var enviarParaCura = false;
          if (idsAusentes.isNotEmpty || pedidosParaEnviar.isNotEmpty) {
            final reconciliados = <PedidoLoja>[];
            const tamanhoLote = 60;
            if (pedidosParaEnviar.isEmpty) {
              reconciliados.addAll(
                await ctx.reconciliarPedidosNoServidor(
                  lojaConsolidada.id,
                  idsAusentes,
                ),
              );
            } else {
              for (var i = 0; i < pedidosParaEnviar.length; i += tamanhoLote) {
                final fim = (i + tamanhoLote > pedidosParaEnviar.length)
                    ? pedidosParaEnviar.length
                    : i + tamanhoLote;
                final lote = pedidosParaEnviar.sublist(i, fim);
                final idsLote = i == 0 ? idsAusentes : const <String>[];
                reconciliados.addAll(
                  await ctx.reconciliarPedidosNoServidor(
                    lojaConsolidada.id,
                    idsLote,
                    pedidos: lote,
                  ),
                );
              }
            }

            if (reconciliados.isNotEmpty && ctx.pdvProvider != null) {
              final lojaAtualizada =
                  ctx.pdvProvider!.buscarPorId(lojaConsolidada.id) ??
                      lojaConsolidada;
              final mapaReconciliados = {
                for (final p in reconciliados) p.id: p,
              };
              final novaLista = <PedidoLoja>[];
              final idsProcessados = <String>{};
              for (final p in lojaAtualizada.pedidosLoja) {
                idsProcessados.add(p.id);
                final rec = mapaReconciliados[p.id];
                if (rec != null) {
                  final mesclado =
                      ConsolidadorLojaLocal.mesclarDoisPedidos(p, rec);
                  if (mesclado.excluido) {
                    await LojasService.gravarTombstonePedido(
                        lojaAtualizada.id, mesclado);
                    continue;
                  }
                  novaLista.add(mesclado);
                } else {
                  novaLista.add(p);
                }
              }
              for (final rec in reconciliados) {
                if (idsProcessados.add(rec.id) && !rec.excluido) {
                  novaLista.add(rec);
                }
              }
              await ctx.pdvProvider!.atualizarListasLoja(
                lojaAtualizada.id,
                pedidos: novaLista,
              );
            }

            final idsEncontrados = reconciliados.map((p) => p.id).toSet();
            enviarParaCura =
                idsAusentes.any((id) => !idsEncontrados.contains(id));
          }

          if (enviarParaCura) {
            debugPrint(
              '[ClienteRedeLocal] Novidades operacionais ativas detectadas neste aparelho. Transmitindo ao balcão para cura mútua...',
            );
            final lojaFinal =
                ctx.pdvProvider?.buscarPorId(lojaConsolidada.id) ??
                    lojaConsolidada;
            unawaited(ctx.enviarLojaCuradaParaServidor(lojaFinal));
          }
        }
      } finally {
        ctx.definirAplicandoAtualizacaoRemota(false);
      }
    }

    // Processa contas excluídas vindas do servidor antes de mesclar lojaNousColetiva
    if (dados['contasExcluidas'] is List) {
      for (final item in (dados['contasExcluidas'] as List)) {
        if (item is Map<String, dynamic>) {
          final reg = ContaExcluidaNous.fromMap(item);
          if (reg.cpf.isNotEmpty) {
            await ContasExcluidasService.salvarRegistro(reg);
            await ContasNousService.excluir(reg.cpf);
          }
        }
      }
    }

    if (dados['lojaNousColetiva'] != null && ctx.pdvProvider != null) {
      ctx.definirAplicandoAtualizacaoRemota(true);
      try {
        final excluidas = await ContasExcluidasService.carregarTodas();
        final cpfsExcluidos = excluidas
            .map((e) => e.cpf.replaceAll(RegExp(r'\D'), ''))
            .where((c) => c.isNotEmpty)
            .toSet();
        final lojaNousBruta =
            Loja.fromJson(dados['lojaNousColetiva'] as Map<String, dynamic>);
        final lojaNousAtual =
            ctx.pdvProvider!.buscarPorId(PdvProvider.idLojaColetivaNous);
        if (lojaNousAtual != null) {
          final membrosCombinados = <String, MembroLoja>{};
          for (final m in lojaNousAtual.membros) {
            final cpfNorm = m.cpf.replaceAll(RegExp(r'\D'), '');
            if (!cpfsExcluidos.contains(cpfNorm)) {
              membrosCombinados[cpfNorm] = m;
            }
          }
          for (final m in lojaNousBruta.membros) {
            final cpfNorm = m.cpf.replaceAll(RegExp(r'\D'), '');
            if (!cpfsExcluidos.contains(cpfNorm)) {
              membrosCombinados[cpfNorm] = m;
            }
          }
          final mesclada = lojaNousAtual.copyWith(
            membros: membrosCombinados.values.toList(),
          );
          await ctx.pdvProvider!.adicionarOuAtualizarLoja(mesclada);
        } else {
          final membrosLimpos = lojaNousBruta.membros
              .where(
                (m) => !cpfsExcluidos
                    .contains(m.cpf.replaceAll(RegExp(r'\D'), '')),
              )
              .toList();
          await ctx.pdvProvider!.adicionarOuAtualizarLoja(
            lojaNousBruta.copyWith(membros: membrosLimpos),
          );
        }
      } catch (e) {
        debugPrint('[ClienteRedeLocal] Erro ao sincronizar lojaNousColetiva: $e');
      } finally {
        ctx.definirAplicandoAtualizacaoRemota(false);
      }
    }

    if (dados['presencas'] != null) {
      final lista = dados['presencas'] as List<dynamic>? ?? [];
      ctx.presencasAtivas.value = lista
          .map((e) => TerminalConectadoInfo.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    if (dados['fotosUsuariosAusentes'] != null) {
      final ausentes = (dados['fotosUsuariosAusentes'] as List<dynamic>)
          .map((e) => e.toString())
          .toList();
      ctx.curarFotosUsuariosAusentesNoServidor(ausentes);
    }

    if (dados['contasSincronizadas'] is List) {
      await _mesclarContasSincronizadas(
        dados['contasSincronizadas'] as List<dynamic>,
        ctx,
      );
    }
  }

  static Future<void> _mesclarContasSincronizadas(
    List<dynamic> contasJson,
    ClienteWsContext ctx,
  ) async {
    var houveMudanca = false;
    for (final item in contasJson) {
      if (item is! Map<String, dynamic>) continue;
      try {
        var remota = UsuarioNous.fromJson(item);
        if (remota.cpf.trim().isEmpty) continue;
        if (await ContasExcluidasService.estaExcluido(remota.cpf)) continue;

        final local = await ContasNousService.buscarPorCpf(remota.cpf);
        if (local == null) {
          if (remota.foto.isNotEmpty) {
            final novaFoto = await ctx.baixarImagemRemota(remota.foto);
            remota = remota.copyWith(foto: novaFoto);
          }
          if (remota.fotoPublica.isNotEmpty) {
            final novaFotoPub =
                await ctx.baixarImagemRemota(remota.fotoPublica);
            remota = remota.copyWith(fotoPublica: novaFotoPub);
          }
          await ContasNousService.salvar(remota);
          ctx.authProvider?.atualizarContaNoCache(remota);
          houveMudanca = true;
          continue;
        }

        final remotoMaisRecente =
            SincronizadorUsuariosMesclagemHelper.remotoEhMaisRecente(
          remota.atualizadoEm,
          local.atualizadoEm,
        );

        String fotoFinal;
        String fotoPubFinal;

        if (remotoMaisRecente) {
          fotoFinal = remota.foto.isNotEmpty
              ? await ctx.baixarImagemRemota(remota.foto)
              : (ImagemService.existe(local.foto) ? local.foto : '');
          fotoPubFinal = remota.fotoPublica.isNotEmpty
              ? await ctx.baixarImagemRemota(remota.fotoPublica)
              : (ImagemService.existe(local.fotoPublica)
                  ? local.fotoPublica
                  : '');
        } else {
          fotoFinal = (local.foto.isNotEmpty && ImagemService.existe(local.foto))
              ? local.foto
              : (remota.foto.isNotEmpty
                  ? await ctx.baixarImagemRemota(remota.foto)
                  : '');
          fotoPubFinal = (local.fotoPublica.isNotEmpty &&
                  ImagemService.existe(local.fotoPublica))
              ? local.fotoPublica
              : (remota.fotoPublica.isNotEmpty
                  ? await ctx.baixarImagemRemota(remota.fotoPublica)
                  : '');
        }

        final mesclada = local
            .mesclarCom(remota, priorizarOutro: remotoMaisRecente)
            .copyWith(
              foto: fotoFinal,
              fotoPublica: fotoPubFinal,
            );

        await ContasNousService.salvar(mesclada);
        ctx.authProvider?.atualizarContaNoCache(mesclada);
        houveMudanca = true;
      } catch (e) {
        debugPrint('[ClienteRedeLocal] Erro ao mesclar conta sincronizada: $e');
      }
    }
    if (houveMudanca) {
      await ctx.authProvider?.carregarCacheContas();
      ctx.pdvProvider?.notificarMudanca();
    }
  }

  static Future<void> _processarPedido(
    Map<String, dynamic> dados,
    ClienteWsContext ctx,
  ) async {
    if (dados['pedido'] != null && ctx.pdvProvider != null) {
      final pedido = PedidoLoja.fromJson(dados['pedido'] as Map<String, dynamic>);
      final lojaSinc = ctx.obterLojaSincronizada();
      final lojaIdAlvo = pedido.lojaId.isNotEmpty
          ? pedido.lojaId
          : (dados['lojaId'] as String? ?? lojaSinc?.id ?? '');
      if (lojaIdAlvo.isEmpty) return;

      final lojaAtual = ctx.pdvProvider!.buscarPorId(lojaIdAlvo);
      if (lojaAtual != null) {
        final pedidos = List<PedidoLoja>.from(lojaAtual.pedidosLoja);
        final idx = pedidos.indexWhere((p) => p.id == pedido.id);
        PedidoLoja? pedidoBanco;
        if (idx == -1 && !pedido.excluido) {
          pedidoBanco = await LojasService.buscarPedidoPorId(
            lojaAtual.id,
            pedido.id,
          );
        }
        ctx.definirAplicandoAtualizacaoRemota(true);
        try {
          if (pedido.excluido) {
            pedidos.removeWhere((p) => p.id == pedido.id);
            await LojasService.gravarTombstonePedido(lojaAtual.id, pedido);
          } else if (idx != -1) {
            final mesclado =
                ConsolidadorLojaLocal.mesclarDoisPedidos(pedidos[idx], pedido);
            if (mesclado.excluido) {
              pedidos.removeAt(idx);
              await LojasService.gravarTombstonePedido(lojaAtual.id, mesclado);
            } else {
              pedidos[idx] = mesclado;
            }
          } else if (pedidoBanco != null) {
            final mesclado =
                ConsolidadorLojaLocal.mesclarDoisPedidos(pedidoBanco, pedido);
            if (mesclado.excluido) {
              await LojasService.gravarTombstonePedido(lojaAtual.id, mesclado);
            } else {
              pedidos.insert(0, mesclado);
            }
          } else {
            pedidos.insert(0, pedido);
          }
          await ctx.pdvProvider!.atualizarListasLoja(
            lojaAtual.id,
            pedidos: pedidos,
          );
        } finally {
          ctx.definirAplicandoAtualizacaoRemota(false);
        }
      }
    }
  }

  static Future<void> _processarCliente(
    Map<String, dynamic> dados,
    ClienteWsContext ctx,
  ) async {
    if (dados['cliente'] != null && ctx.pdvProvider != null) {
      final cliente = Cliente.fromJson(dados['cliente'] as Map<String, dynamic>);
      final lojaSinc = ctx.obterLojaSincronizada();
      final lojaIdAlvo = (dados['lojaId'] as String?)?.trim().isNotEmpty == true
          ? (dados['lojaId'] as String).trim()
          : (lojaSinc?.id ?? '');
      if (lojaIdAlvo.isEmpty) return;

      final lojaAtual = ctx.pdvProvider!.buscarPorId(lojaIdAlvo);
      if (lojaAtual != null) {
        ctx.definirAplicandoAtualizacaoRemota(true);
        try {
          final clientes = List<Cliente>.from(lojaAtual.clientesLoja);
          final idx = clientes.indexWhere((c) => c.id == cliente.id);
          if (idx != -1) {
            clientes[idx] = ConsolidadorLwwEMidias.mesclarDoisClientes(
              clientes[idx],
              cliente,
            );
          } else {
            clientes.add(cliente);
          }
          await ctx.pdvProvider!.atualizarListasLoja(
            lojaAtual.id,
            clientes: clientes,
          );
        } finally {
          ctx.definirAplicandoAtualizacaoRemota(false);
        }
      }
    }
  }

  static Future<void> _processarEstoque(
    Map<String, dynamic> dados,
    ClienteWsContext ctx,
  ) async {
    if (dados['movimento'] != null && ctx.pdvProvider != null) {
      final movMap = dados['movimento'] as Map<String, dynamic>;
      final mov = MovimentoEstoque.fromJson(movMap);
      final lojaSinc = ctx.obterLojaSincronizada();
      final lojaIdDireto = (dados['lojaId'] as String?)?.trim() ?? '';
      final lojaIdMov = (movMap['lojaId'] as String?)?.trim() ?? '';
      final lojaIdAlvo = lojaIdDireto.isNotEmpty
          ? lojaIdDireto
          : (lojaIdMov.isNotEmpty ? lojaIdMov : (lojaSinc?.id ?? ''));
      if (lojaIdAlvo.isEmpty) return;

      final lojaAtual = ctx.pdvProvider!.buscarPorId(lojaIdAlvo);
      if (lojaAtual != null) {
        final movs = List<MovimentoEstoque>.from(lojaAtual.movimentosEstoque);
        final idx = movs.indexWhere((m) => m.id == mov.id);
        MovimentoEstoque? movBanco;
        if (idx == -1) {
          movBanco = await MovimentosRepositorioLoja.buscarPorId(
            lojaAtual.id,
            mov.id,
          );
        }
        ctx.definirAplicandoAtualizacaoRemota(true);
        try {
          if (idx != -1) {
            final mesclado = ConsolidadorLojaLocal.mesclarDoisMovimentosEstoque(
              movs[idx],
              mov,
            );
            if (mesclado.excluido) {
              movs.removeAt(idx);
            } else {
              movs[idx] = mesclado;
            }
          } else if (movBanco != null) {
            final mesclado = ConsolidadorLojaLocal.mesclarDoisMovimentosEstoque(
              movBanco,
              mov,
            );
            if (!mesclado.excluido) {
              movs.insert(0, mesclado);
            }
          } else if (!mov.excluido) {
            movs.insert(0, mov);
          }
          await ctx.pdvProvider!.atualizarListasLoja(
            lojaAtual.id,
            movimentosEstoque: movs,
          );
        } finally {
          ctx.definirAplicandoAtualizacaoRemota(false);
        }
      }
    }
  }

  static Future<void> _processarMesa(
    Map<String, dynamic> dados,
    ClienteWsContext ctx,
  ) async {
    if (dados['mesa'] != null && ctx.pdvProvider != null) {
      final mesaMap = dados['mesa'] as Map<String, dynamic>;
      final mesa = MesaLoja.fromJson(mesaMap);
      final lojaSinc = ctx.obterLojaSincronizada();
      final lojaIdDireto = (dados['lojaId'] as String?)?.trim() ?? '';
      final lojaIdMesa = (mesaMap['lojaId'] as String?)?.trim() ?? '';
      final lojaIdAlvo = lojaIdDireto.isNotEmpty
          ? lojaIdDireto
          : (lojaIdMesa.isNotEmpty ? lojaIdMesa : (lojaSinc?.id ?? ''));
      if (lojaIdAlvo.isEmpty) return;

      final lojaAtual = ctx.pdvProvider!.buscarPorId(lojaIdAlvo);
      if (lojaAtual != null) {
        final mesas = List<MesaLoja>.from(lojaAtual.mesas);
        final idx = mesas.indexWhere((m) => m.id == mesa.id);
        if (idx != -1) {
          mesas[idx] = ConsolidadorLojaLocal.mesclarDuasMesas(mesas[idx], mesa);
        } else {
          mesas.add(mesa);
        }
        ctx.definirAplicandoAtualizacaoRemota(true);
        try {
          await ctx.pdvProvider!.atualizarListasLoja(lojaAtual.id, mesas: mesas);
        } finally {
          ctx.definirAplicandoAtualizacaoRemota(false);
        }
      }
    }
  }
}
