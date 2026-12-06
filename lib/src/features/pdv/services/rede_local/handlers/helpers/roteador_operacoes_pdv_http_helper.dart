import 'dart:convert';
import 'dart:io';

import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/som_service.dart';
import 'package:nous/src/core/utils/json_isolate_utils.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/loja/movimentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/autorizador_loja_balcao.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/roteador_loja_pedidos.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Atende rotas HTTP de operações do PDV no servidor local:
/// `/api/pedidos/reconciliar`, `/api/pedido`, `/api/movimento_estoque` e `/api/mesa`.
class RoteadorOperacoesPdvHttpHelper {
  RoteadorOperacoesPdvHttpHelper._();

  static Future<bool> atenderReconciliarPedidos(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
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
      final autorizado =
          await RoteadorLojaPedidos.verificarAutorizacaoEAssinatura(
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

  static Future<bool> atenderPedido(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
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
            'erro':
                'Pedido rejeitado: loja "$lojaIdAlvo" não pertence a este balcão.',
          },
          statusCode: HttpStatus.forbidden,
        );
        return true;
      }
      final autorizado =
          await RoteadorLojaPedidos.verificarAutorizacaoEAssinatura(
        request,
        lojaAtual,
        dados,
        permitirNaoMembroSePedidoNovo: true,
        pedido: pedido,
      );
      if (!autorizado) return true;

      if (servidor.pdvProvider != null) {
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
            final pedidoMesclado = ConsolidadorLojaLocal.mesclarDoisPedidos(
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
            var pedidoEfetivo = pedido;
            final existeNumero =
                pedidos.any((p) => p.numero == pedidoEfetivo.numero);
            if (existeNumero || pedidoEfetivo.numero <= 0) {
              var maiorNumero = 0;
              for (final p in pedidos) {
                if (p.numero > maiorNumero) maiorNumero = p.numero;
              }
              pedidoEfetivo = pedidoEfetivo.copyWith(numero: maiorNumero + 1);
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

  static Future<bool> atenderMovimentoEstoque(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
    try {
      final body = await utf8.decodeStream(request);
      final dados = await decodificarJsonMapaSeguro(body);
      final mov = MovimentoEstoque.fromJson(dados);
      final lojaIdParam = (dados['lojaId'] as String?)?.trim() ?? '';
      final lojaIdAlvo =
          lojaIdParam.isNotEmpty ? lojaIdParam : (servidor.lojaAtiva?.id ?? '');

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
      final autorizado =
          await RoteadorLojaPedidos.verificarAutorizacaoEAssinatura(
        request,
        lojaAtual,
        dados,
      );
      if (!autorizado) return true;

      if (servidor.pdvProvider != null) {
        final movs = List<MovimentoEstoque>.from(lojaAtual.movimentosEstoque);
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

  static Future<bool> atenderMesa(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
    try {
      final body = await utf8.decodeStream(request);
      final dados = await decodificarJsonMapaSeguro(body);
      final mesa = MesaLoja.fromJson(dados);
      final lojaIdParam = (dados['lojaId'] as String?)?.trim() ?? '';
      final lojaIdAlvo =
          lojaIdParam.isNotEmpty ? lojaIdParam : (servidor.lojaAtiva?.id ?? '');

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
      final autorizado =
          await RoteadorLojaPedidos.verificarAutorizacaoEAssinatura(
        request,
        lojaAtual,
        dados,
      );
      if (!autorizado) return true;

      if (servidor.pdvProvider != null) {
        final mesas = List<MesaLoja>.from(lojaAtual.mesas);
        final idx = mesas.indexWhere((m) => m.id == mesa.id);
        MesaLoja mesaEfetiva = mesa;
        if (idx != -1) {
          final existente = mesas[idx];
          if (mesa.excluido || existente.excluido) {
            mesaEfetiva =
                ConsolidadorLojaLocal.mesclarDuasMesas(existente, mesa);
          } else if (mesa.status == StatusMesa.livre && mesa.itens.isEmpty) {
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
}
