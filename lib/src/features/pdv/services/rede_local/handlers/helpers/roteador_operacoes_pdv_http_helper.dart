import 'dart:io';

import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/som_service.dart';
import 'package:nous/src/core/utils/json_isolate_utils.dart';
import 'package:nous/src/features/pdv/models/cargo_loja.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_pedidos_e_turnos.dart';
import 'package:nous/src/features/pdv/services/loja/movimentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/autorizador_loja_balcao.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/roteador_loja_pedidos.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/delta_loja_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/validador_integridade_pdv.dart';
import 'package:nous/src/features/pdv/services/rede_local/seguranca_servidor_relay.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Atende rotas HTTP de operações do PDV no servidor local:
/// `/api/pedidos/reconciliar`, `/api/pedido`, `/api/movimento_estoque` e `/api/mesa`.
class RoteadorOperacoesPdvHttpHelper {
  RoteadorOperacoesPdvHttpHelper._();

  static final Map<String, Future<void>> _filasMesaPorLoja = {};

  static Future<void> _enfileirarMesaPorLoja(
    String lojaId,
    Future<void> Function() acao,
  ) {
    final anterior = _filasMesaPorLoja[lojaId] ?? Future<void>.value();
    final proxima = anterior.catchError((_) {}).then((_) => acao());
    _filasMesaPorLoja[lojaId] = proxima;
    proxima.whenComplete(() {
      if (identical(_filasMesaPorLoja[lojaId], proxima)) {
        _filasMesaPorLoja.remove(lojaId);
      }
    });
    return proxima;
  }

  static Future<bool> atenderReconciliarPedidos(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
    try {
      final body = await SegurancaServidorRelay.lerBodyTextoComLimite(request);
      if (body == null) return true;
      final dados = await decodificarJsonMapaSeguro(body);
      final lojaIdAlvo = (dados['lojaId'] as String? ?? '').trim();
      final idsBrutos = (dados['ids'] as List<dynamic>? ?? const [])
          .map((e) => e.toString().trim())
          .where((id) => id.isNotEmpty)
          .toSet();
      final pedidosCliente = <PedidoLoja>[];
      final pedidosBrutos = dados['pedidos'] as List<dynamic>? ?? const [];
      for (final raw in pedidosBrutos) {
        if (raw is Map<String, dynamic>) {
          try {
            final p = PedidoLoja.fromJson(raw);
            if (p.id.isNotEmpty) {
              pedidosCliente.add(p);
              idsBrutos.add(p.id);
            }
          } catch (_) {}
        }
      }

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

      if (pedidosCliente.isNotEmpty) {
        final pedidosParaPersistir = <PedidoLoja>[];
        for (final pedCliente in pedidosCliente) {
          final existente = encontrados[pedCliente.id];
          if (existente == null) {
            if (!pedCliente.excluido) {
              encontrados[pedCliente.id] = pedCliente;
              pedidosParaPersistir.add(pedCliente);
            }
            continue;
          }
          final mesclado =
              ConsolidadorLojaLocal.mesclarDoisPedidos(existente, pedCliente);
          final mudou = mesclado.status != existente.status ||
              mesclado.quitado != existente.quitado ||
              (mesclado.valorPago - existente.valorPago).abs() > 0.009 ||
              mesclado.pagamentosFiado.length !=
                  existente.pagamentosFiado.length ||
              mesclado.excluido != existente.excluido ||
              (mesclado.atualizadaEm != null &&
                  (existente.atualizadaEm == null ||
                      mesclado.atualizadaEm!
                          .isAfter(existente.atualizadaEm!)));
          if (mudou) {
            encontrados[pedCliente.id] = mesclado;
            pedidosParaPersistir.add(mesclado);
          }
        }

        if (pedidosParaPersistir.isNotEmpty) {
          final mapaNovos = {for (final p in pedidosParaPersistir) p.id: p};
          final listaAtualizada = <PedidoLoja>[];
          final idsProcessados = <String>{};
          for (final p in lojaAtual.pedidosLoja) {
            final novo = mapaNovos[p.id];
            if (novo != null) {
              idsProcessados.add(p.id);
              if (!novo.excluido) {
                listaAtualizada.add(novo);
              } else {
                await LojasService.gravarTombstonePedido(lojaAtual.id, novo);
              }
            } else {
              listaAtualizada.add(p);
            }
          }
          for (final novo in pedidosParaPersistir) {
            if (idsProcessados.add(novo.id)) {
              if (!novo.excluido) {
                listaAtualizada.add(novo);
              } else {
                await LojasService.gravarTombstonePedido(lojaAtual.id, novo);
              }
            }
          }

          if (servidor.pdvProvider != null) {
            await servidor.pdvProvider!.atualizarListasLoja(
              lojaAtual.id,
              pedidos: listaAtualizada,
            );
            final lojaRecente =
                servidor.pdvProvider!.buscarPorId(lojaAtual.id) ??
                    lojaAtual.copyWith(pedidosLoja: listaAtualizada);
            if (servidor.lojaAtiva?.id == lojaRecente.id) {
              servidor.lojaAtiva = lojaRecente;
            }
            servidor.notificarLojaAtualizada(
              DeltaLojaHelper.compactarParaRede(lojaRecente),
            );
          } else {
            final lojaNova = lojaAtual.copyWith(pedidosLoja: listaAtualizada);
            await LojasService.salvarLojaIndividual(lojaNova);
            if (servidor.lojaAtiva?.id == lojaNova.id) {
              servidor.lojaAtiva = lojaNova;
            }
            servidor.notificarLojaAtualizada(
              DeltaLojaHelper.compactarParaRede(lojaNova),
            );
          }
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
      final body = await SegurancaServidorRelay.lerBodyTextoComLimite(request);
      if (body == null) return true;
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
      final pedidoEmMemoria = lojaAtual.pedidosLoja.any((p) => p.id == pedido.id);
      final pedidoBancoPrecheck = pedidoEmMemoria
          ? null
          : await LojasService.buscarPedidoPorId(lojaAtual.id, pedido.id);
      final pedidoExistente = pedidoEmMemoria || pedidoBancoPrecheck != null;
      final autorizado =
          await RoteadorLojaPedidos.verificarAutorizacaoEAssinatura(
        request,
        lojaAtual,
        dados,
        permitirNaoMembroSePedidoNovo: !pedidoExistente,
        pedido: pedido,
      );
      if (!autorizado) return true;

      final ehMembroAutenticado =
          AutorizadorLojaBalcao.remetenteHttpAutorizado(request, lojaAtual) &&
              AutorizadorLojaBalcao.extrairCpfRemetente(request) != null;
      final validacao = ValidadorIntegridadePdv.validarPedido(
        pedido,
        lojaAtual,
        ehAutoatendimento: !ehMembroAutenticado && !pedidoExistente,
      );
      if (!validacao.valido) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'erro': validacao.motivo},
          statusCode: HttpStatus.badRequest,
        );
        return true;
      }

      if (servidor.pdvProvider != null) {
        await _enfileirarMesaPorLoja(lojaAtual.id, () async {
          final lojaMaisRecente = AutorizadorLojaBalcao.obterLojaHospedada(
                lojaIdBruto: lojaAtual.id,
                lojaAtiva: servidor.lojaAtiva,
                pdvProvider: servidor.pdvProvider,
                cpfOperadorBalcao: servidor.authProvider?.contaAtual?.cpf,
              ) ??
              lojaAtual;
          final pedidos = List<PedidoLoja>.from(lojaMaisRecente.pedidosLoja);
          final idx = pedidos.indexWhere((p) => p.id == pedido.id);
          var pedidoParaAcao = pedido;
          var ehNovoReal = false;
          if (idx != -1) {
            final pedidoMesclado = ConsolidadorLojaLocal.mesclarDoisPedidos(
              pedidos[idx],
              pedido,
            );
            pedidoParaAcao = pedidoMesclado;
            if (pedidoMesclado.excluido) {
              pedidos.removeAt(idx);
              await LojasService.gravarTombstonePedido(
                lojaMaisRecente.id,
                pedidoMesclado,
              );
            } else {
              pedidos[idx] = pedidoMesclado;
            }
            await servidor.pdvProvider!.atualizarListasLoja(
              lojaMaisRecente.id,
              pedidos: pedidos,
            );

            servidor.notificarTodos({
              'tipo': 'pedido_atualizado',
              'lojaId': lojaMaisRecente.id,
              'pedido': pedidoMesclado.toJson(),
            });
          } else {
            final pedidoBanco = pedidoBancoPrecheck ??
                await LojasService.buscarPedidoPorId(
                  lojaMaisRecente.id,
                  pedido.id,
                );
            if (pedidoBanco != null) {
              final pedidoMesclado = ConsolidadorLojaLocal.mesclarDoisPedidos(
                pedidoBanco,
                pedido,
              );
              pedidoParaAcao = pedidoMesclado;
              if (pedidoMesclado.excluido) {
                await LojasService.gravarTombstonePedido(
                  lojaMaisRecente.id,
                  pedidoMesclado,
                );
              } else {
                pedidos.insert(0, pedidoMesclado);
                await servidor.pdvProvider!.atualizarListasLoja(
                  lojaMaisRecente.id,
                  pedidos: pedidos,
                );
              }
              servidor.notificarTodos({
                'tipo': 'pedido_atualizado',
                'lojaId': lojaMaisRecente.id,
                'pedido': pedidoMesclado.toJson(),
              });
            } else if (pedido.excluido) {
              await LojasService.gravarTombstonePedido(
                lojaMaisRecente.id,
                pedido,
              );
              servidor.notificarTodos({
                'tipo': 'pedido_atualizado',
                'lojaId': lojaMaisRecente.id,
                'pedido': pedido.toJson(),
              });
            } else {
              ehNovoReal = true;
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
              pedidoParaAcao = pedidoEfetivo;
              pedidos.insert(0, pedidoEfetivo);
              await servidor.pdvProvider!.atualizarListasLoja(
                lojaMaisRecente.id,
                pedidos: pedidos,
              );

              SomService.tocarEvento(
                SomService.eventoNovoPedido,
                loja: lojaMaisRecente,
              );

              servidor.notificarTodos({
                'tipo': 'pedido_adicionado',
                'lojaId': lojaMaisRecente.id,
                'pedido': pedidoEfetivo.toJson(),
              });
            }
          }
          await _registrarAcaoPedidoRede(
            servidor: servidor,
            request: request,
            lojaId: lojaMaisRecente.id,
            pedido: pedidoParaAcao,
            ehNovo: ehNovoReal,
          );
          await reconciliarTurnosFechadosSeNecessario(
            servidor: servidor,
            lojaId: lojaMaisRecente.id,
            pedido: pedidoParaAcao,
          );
        });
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
      final body = await SegurancaServidorRelay.lerBodyTextoComLimite(request);
      if (body == null) return true;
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
        permissaoExigida: PermissaoLojaConst.editarAbaLoja,
      );
      if (!autorizado) return true;

      final validacaoMov =
          ValidadorIntegridadePdv.validarMovimentoEstoque(mov);
      if (!validacaoMov.valido) {
        ServidorRedeLocal.responderJson(
          request,
          {'sucesso': false, 'erro': validacaoMov.motivo},
          statusCode: HttpStatus.badRequest,
        );
        return true;
      }

      if (servidor.pdvProvider != null) {
        await _enfileirarMesaPorLoja(lojaAtual.id, () async {
          final lojaMaisRecente = AutorizadorLojaBalcao.obterLojaHospedada(
                lojaIdBruto: lojaAtual.id,
                lojaAtiva: servidor.lojaAtiva,
                pdvProvider: servidor.pdvProvider,
                cpfOperadorBalcao: servidor.authProvider?.contaAtual?.cpf,
              ) ??
              lojaAtual;
          final movs =
              List<MovimentoEstoque>.from(lojaMaisRecente.movimentosEstoque);
          final idx = movs.indexWhere((m) => m.id == mov.id);
          MovimentoEstoque movFinal = mov;
          if (idx != -1) {
            movFinal = ConsolidadorLojaLocal.mesclarDoisMovimentosEstoque(
              movs[idx],
              mov,
            );
            if (movFinal.excluido) {
              movs.removeAt(idx);
              await LojasService.gravarTombstoneMovimentoEstoque(
                lojaMaisRecente.id,
                movFinal,
              );
            } else {
              movs[idx] = movFinal;
            }
            await servidor.pdvProvider!.atualizarListasLoja(
              lojaMaisRecente.id,
              movimentosEstoque: movs,
            );
          } else {
            final movBanco = await MovimentosRepositorioLoja.buscarPorId(
              lojaMaisRecente.id,
              mov.id,
            );
            if (movBanco != null) {
              movFinal = ConsolidadorLojaLocal.mesclarDoisMovimentosEstoque(
                movBanco,
                mov,
              );
            }
            if (movFinal.excluido) {
              await LojasService.gravarTombstoneMovimentoEstoque(
                lojaMaisRecente.id,
                movFinal,
              );
            } else {
              movs.insert(0, movFinal);
              await servidor.pdvProvider!.atualizarListasLoja(
                lojaMaisRecente.id,
                movimentosEstoque: movs,
              );
            }
          }
          servidor.notificarTodos({
            'tipo': 'estoque_atualizado',
            'lojaId': lojaMaisRecente.id,
            'movimento': movFinal.toJson(),
          });
          await _registrarAcaoMovimentoRede(
            servidor: servidor,
            request: request,
            lojaId: lojaMaisRecente.id,
            mov: movFinal,
          );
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
      final body = await SegurancaServidorRelay.lerBodyTextoComLimite(request);
      if (body == null) return true;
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
        await _enfileirarMesaPorLoja(lojaAtual.id, () async {
          final lojaMaisRecente = AutorizadorLojaBalcao.obterLojaHospedada(
                lojaIdBruto: lojaAtual.id,
                lojaAtiva: servidor.lojaAtiva,
                pdvProvider: servidor.pdvProvider,
                cpfOperadorBalcao: servidor.authProvider?.contaAtual?.cpf,
              ) ??
              lojaAtual;
          final mesas = List<MesaLoja>.from(lojaMaisRecente.mesas);
          final idx = mesas.indexWhere((m) => m.id == mesa.id);
          MesaLoja mesaEfetiva = mesa;
          if (idx != -1) {
            mesaEfetiva =
                ConsolidadorLojaLocal.mesclarDuasMesas(mesas[idx], mesa);
            mesas[idx] = mesaEfetiva;
          } else {
            mesas.add(mesaEfetiva);
          }
          await servidor.pdvProvider!.atualizarListasLoja(
            lojaMaisRecente.id,
            mesas: mesas,
          );
          servidor.notificarTodos({
            'tipo': 'mesa_atualizada',
            'lojaId': lojaMaisRecente.id,
            'mesa': mesaEfetiva.toJson(),
          });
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

  static Future<void> reconciliarTurnosFechadosSeNecessario({
    required ServidorRedeLocal servidor,
    required String lojaId,
    required PedidoLoja pedido,
  }) async {
    final pdv = servidor.pdvProvider;
    if (pdv == null) return;
    if (pedido.status == StatusPedido.novo) {
      return;
    }
    final loja = pdv.buscarPorId(lojaId);
    if (loja == null || loja.turnosCaixa.isEmpty) return;

    final afetados = loja.turnosCaixa.where((t) {
      if (t.excluido || t.aberto || t.dataFechamento == null) return false;
      return !pedido.dataHora.isBefore(t.dataAbertura) &&
          !pedido.dataHora.isAfter(t.dataFechamento!);
    }).toList();
    if (afetados.isEmpty) return;

    var minAbertura = afetados.first.dataAbertura;
    var maxFechamento = afetados.first.dataFechamento!;
    for (final t in afetados.skip(1)) {
      if (t.dataAbertura.isBefore(minAbertura)) minAbertura = t.dataAbertura;
      if (t.dataFechamento!.isAfter(maxFechamento)) {
        maxFechamento = t.dataFechamento!;
      }
    }
    final pedidosBancoPeriodo = await LojasService.carregarPedidosPaginados(
      lojaId: lojaId,
      limite: null,
      dataInicio: minAbertura,
      dataFim: maxFechamento,
    );

    var houveAlteracao = false;
    await pdv.mutarLojaAsyncInterno(lojaId, (l) {
      final mapaPedidos = <String, PedidoLoja>{
        for (final p in pedidosBancoPeriodo) p.id: p,
      };
      for (final p in l.pedidosLoja) {
        final ant = mapaPedidos[p.id];
        mapaPedidos[p.id] = ant == null
            ? p
            : ConsolidadorPedidosETurnos.mesclarDoisPedidos(ant, p);
      }
      final antAtual = mapaPedidos[pedido.id];
      mapaPedidos[pedido.id] = antAtual == null
          ? pedido
          : ConsolidadorPedidosETurnos.mesclarDoisPedidos(antAtual, pedido);

      final todosPedidosJanela = mapaPedidos.values.toList();
      var mudou = false;
      final novosTurnos = l.turnosCaixa.map((t) {
        if (t.excluido || t.aberto || t.dataFechamento == null) return t;
        if (pedido.dataHora.isBefore(t.dataAbertura) ||
            pedido.dataHora.isAfter(t.dataFechamento!)) {
          return t;
        }
        final rec = ConsolidadorPedidosETurnos.reconciliarTurnoComPedidos(
          t,
          todosPedidosJanela,
        );
        if (!identical(rec, t)) {
          mudou = true;
          return rec;
        }
        return t;
      }).toList();
      houveAlteracao = mudou;
      return mudou ? l.copyWith(turnosCaixa: novosTurnos) : null;
    });
    if (!houveAlteracao) return;
    final lojaAtualizada = pdv.buscarPorId(lojaId);
    if (lojaAtualizada != null) {
      servidor.notificarTodos({
        'tipo': 'loja_atualizada',
        'loja': DeltaLojaHelper.compactarParaRede(lojaAtualizada).toJson(),
        'ehLojaAtivaServidor': servidor.lojaAtiva?.id == lojaAtualizada.id,
      });
    }
  }

  static Future<void> _registrarAcaoPedidoRede({
    required ServidorRedeLocal servidor,
    required HttpRequest request,
    required String lojaId,
    required PedidoLoja pedido,
    required bool ehNovo,
  }) async {
    final pdv = servidor.pdvProvider;
    if (pdv == null) return;
    final loja = pdv.buscarPorId(lojaId);
    if (loja == null) return;
    final tsPedido = pedido.atualizadaEm?.millisecondsSinceEpoch ?? 0;
    final idAcao =
        'acao_rede_ped_${pedido.id}_${pedido.status.name}_${pedido.excluido}_$tsPedido';
    if (loja.acoes.any((a) => a.id == idAcao)) return;
    final cpfAutor = AutorizadorLojaBalcao.extrairCpfRemetente(request) ?? '';
    final membroAutor = cpfAutor.isNotEmpty
        ? loja.membros
            .where((m) => m.cpf.replaceAll(RegExp(r'\D'), '') == cpfAutor)
            .firstOrNull
        : null;
    final nomeAutor = membroAutor != null && membroAutor.nome.isNotEmpty
        ? membroAutor.nome
        : (cpfAutor.isNotEmpty ? 'Terminal $cpfAutor' : 'Terminal Rede');
    final tipo = pedido.excluido
        ? TipoAcao.pedidoExcluido
        : (ehNovo
            ? TipoAcao.novaVenda
            : switch (pedido.status) {
                StatusPedido.aceito => TipoAcao.pedidoAceito,
                StatusPedido.concluido => TipoAcao.pedidoConcluido,
                StatusPedido.cancelado => TipoAcao.pedidoCancelado,
                _ => TipoAcao.dadosLojaAtualizados,
              });
    await pdv.mutarLojaAsyncInterno(lojaId, (l) {
      if (l.acoes.any((a) => a.id == idAcao)) return null;
      final acao = RegistroAcao.criarEncadeada(
        id: idAcao,
        tipo: tipo,
        descricao:
            'Rede: pedido #${pedido.numero} (${pedido.status.name}) - ${pedido.clienteNome}',
        cpfAutor: cpfAutor,
        nomeAutor: nomeAutor,
        emailAutor: '',
        acoesExistentes: l.acoes,
      );
      return l.copyWith(acoes: [acao, ...l.acoes]);
    });
  }

  static Future<void> _registrarAcaoMovimentoRede({
    required ServidorRedeLocal servidor,
    required HttpRequest request,
    required String lojaId,
    required MovimentoEstoque mov,
  }) async {
    final pdv = servidor.pdvProvider;
    if (pdv == null) return;
    final loja = pdv.buscarPorId(lojaId);
    if (loja == null) return;
    final idAcao = 'acao_rede_mov_${mov.id}';
    if (loja.acoes.any((a) => a.id == idAcao)) return;
    final cpfAutor = AutorizadorLojaBalcao.extrairCpfRemetente(request) ?? '';
    await pdv.mutarLojaAsyncInterno(lojaId, (l) {
      if (l.acoes.any((a) => a.id == idAcao)) return null;
      final acao = RegistroAcao.criarEncadeada(
        id: idAcao,
        tipo: TipoAcao.movimentoEstoqueRegistrado,
        descricao:
            'Rede: movimento de estoque (${mov.tipo.name}, qtd ${mov.quantidade})',
        cpfAutor: cpfAutor,
        nomeAutor: cpfAutor.isNotEmpty ? 'Terminal $cpfAutor' : 'Terminal Rede',
        emailAutor: '',
        acoesExistentes: l.acoes,
      );
      return l.copyWith(acoes: [acao, ...l.acoes]);
    });
  }
}
