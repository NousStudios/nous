import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/assinatura_rede_service.dart';
import 'package:nous/src/core/services/som_service.dart';
import 'package:nous/src/features/notificacoes/models/convite_loja.dart';
import 'package:nous/src/features/notificacoes/providers/notificacoes_provider.dart';
import 'package:nous/src/features/notificacoes/services/convites_service.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_lww_e_midias.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/loja/lojas_excluidas_service.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/autorizador_loja_balcao.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/helpers/roteador_operacoes_pdv_http_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/servidor_ws_message_handler.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/validador_integridade_pdv.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Helper para processamento de eventos de pedidos, clientes, lojas e convites no servidor WS.
class ServidorWsPdvConvitesHelper {
  /// Tenta processar eventos de PDV e convites de loja. Retorna `true` se tratado.
  static Future<bool> tentarProcessar(
    String? tipo,
    WebSocket ws,
    Map<String, dynamic> dados,
    ServidorWsContext ctx,
  ) async {
    if (tipo == 'pedido_atualizado' || tipo == 'pedido_adicionado') {
      await processarPedidoAtualizado(ws, dados, ctx);
      return true;
    }

    if (tipo == 'cliente_atualizado') {
      await processarClienteAtualizado(ws, dados, ctx);
      return true;
    }

    if (tipo == 'loja_excluida') {
      await processarLojaExcluida(ws, dados, ctx);
      return true;
    }

    if (tipo == 'novo_convite_loja') {
      await processarNovoConviteLoja(ws, dados, ctx);
      return true;
    }

    if (tipo == 'convite_loja_removido') {
      await processarConviteLojaRemovido(ws, dados, ctx);
      return true;
    }

    return false;
  }

  static Future<void> processarPedidoAtualizado(
    WebSocket ws,
    Map<String, dynamic> dados,
    ServidorWsContext ctx,
  ) async {
    if (dados['pedido'] == null || ctx.pdvProvider == null) return;
    final temAssinatura =
        (dados['assinaturaEd25519'] as String? ?? '').trim().isNotEmpty ||
            AssinaturaRedeService.temAssinaturaParcial(dados);
    final terminal = ctx.terminaisWs[ws];
    if (temAssinatura) {
      if (!AssinaturaRedeService.assinanteConfereComRemetente(
            dados,
            terminal?.cpf,
          ) ||
          !(await AssinaturaRedeService.verificarPayload(dados))) {
        return;
      }
    }
    final pedido = PedidoLoja.fromJson(
      dados['pedido'] as Map<String, dynamic>,
    );
    final lojaAtiva = ctx.obterLojaAtiva();
    final lojaIdExplicito = pedido.lojaId.isNotEmpty
        ? pedido.lojaId
        : (dados['lojaId'] as String? ?? '');
    final lojaIdAlvo = lojaIdExplicito.isNotEmpty
        ? lojaIdExplicito
        : (lojaAtiva?.id ?? '');

    final lojaAtual = AutorizadorLojaBalcao.obterLojaHospedada(
      lojaIdBruto: lojaIdAlvo,
      lojaAtiva: lojaAtiva,
      pdvProvider: ctx.pdvProvider,
      cpfOperadorBalcao: ctx.authProvider?.contaAtual?.cpf,
    );
    if (lojaAtual != null) {
      final pedidos = List<PedidoLoja>.from(lojaAtual.pedidosLoja);
      final idx = pedidos.indexWhere((p) => p.id == pedido.id);
      final ehMembroWs = terminal?.tipoConexao == 'membro';
      final ehClienteWs = !ehMembroWs;
      if (ehClienteWs && idx != -1) {
        return;
      }
      final pedidoBancoPre = idx == -1
          ? await LojasService.buscarPedidoPorId(lojaAtual.id, pedido.id)
          : null;
      if (ehClienteWs && pedidoBancoPre != null) {
        return;
      }
      if (ehClienteWs &&
          (pedido.status != StatusPedido.novo ||
              pedido.quitado ||
              pedido.valorPago > 0.0 ||
              pedido.excluido)) {
        return;
      }
      final validacao = ValidadorIntegridadePdv.validarPedido(
        pedido,
        lojaAtual,
        ehAutoatendimento: ehClienteWs,
      );
      if (!validacao.valido) {
        debugPrint(
          '[ServidorRedeLocal] Pedido WS rejeitado (${validacao.motivo}).',
        );
        return;
      }
      var ehNovo = !pedido.excluido && idx == -1 && pedidoBancoPre == null;
      PedidoLoja pedidoFinal = pedido;
      if (idx != -1) {
        pedidoFinal =
            ConsolidadorLojaLocal.mesclarDoisPedidos(pedidos[idx], pedido);
        if (pedidoFinal.excluido) {
          pedidos.removeAt(idx);
          await LojasService.gravarTombstonePedido(lojaAtual.id, pedidoFinal);
        } else {
          pedidos[idx] = pedidoFinal;
        }
      } else {
        if (pedidoBancoPre != null) {
          ehNovo = false;
          pedidoFinal = ConsolidadorLojaLocal.mesclarDoisPedidos(
            pedidoBancoPre,
            pedido,
          );
          if (pedidoFinal.excluido) {
            await LojasService.gravarTombstonePedido(lojaAtual.id, pedidoFinal);
          } else {
            pedidos.insert(0, pedidoFinal);
          }
        } else if (pedido.excluido) {
          ehNovo = false;
          await LojasService.gravarTombstonePedido(lojaAtual.id, pedido);
        } else {
          pedidos.insert(0, pedido);
        }
      }
      await ctx.pdvProvider!.atualizarListasLoja(lojaAtual.id, pedidos: pedidos);
      await RoteadorOperacoesPdvHttpHelper.reconciliarTurnosFechadosSeNecessario(
        servidor: ServidorRedeLocal(),
        lojaId: lojaAtual.id,
        pedido: pedidoFinal,
      );

      if (ehNovo) {
        SomService.tocarEvento(
          SomService.eventoNovoPedido,
          loja: lojaAtual,
        );
      }

      final payload = jsonEncode({
        'tipo': ehNovo ? 'pedido_adicionado' : 'pedido_atualizado',
        'lojaId': lojaAtual.id,
        'pedido': pedidoFinal.toJson(),
      });
      ctx.retransmitirParaOutros(payload, exceto: ws);
    } else {
      debugPrint(
        '[ServidorRedeLocal] Pedido ignorado: loja "$lojaIdAlvo" não é hospedada por este balcão.',
      );
    }
  }

  static Future<void> processarClienteAtualizado(
    WebSocket ws,
    Map<String, dynamic> dados,
    ServidorWsContext ctx,
  ) async {
    if (dados['cliente'] == null || ctx.pdvProvider == null) return;
    final temAssinaturaCliente =
        (dados['assinaturaEd25519'] as String? ?? '').trim().isNotEmpty ||
            AssinaturaRedeService.temAssinaturaParcial(dados);
    final terminal = ctx.terminaisWs[ws];
    if (temAssinaturaCliente) {
      if (!AssinaturaRedeService.assinanteConfereComRemetente(
            dados,
            terminal?.cpf,
          ) ||
          !(await AssinaturaRedeService.verificarPayload(dados))) {
        return;
      }
    }
    final cliente = Cliente.fromJson(
      dados['cliente'] as Map<String, dynamic>,
    );
    if (terminal?.tipoConexao != 'membro') {
      final cpfTerminal = (terminal?.cpf ?? '').replaceAll(RegExp(r'\D'), '');
      final cpfCliente = cliente.cnpj.replaceAll(RegExp(r'\D'), '');
      if (cpfTerminal.isEmpty || cpfTerminal != cpfCliente) {
        return;
      }
    }
    final lojaAtiva = ctx.obterLojaAtiva();
    final lojaIdExplicito = (dados['lojaId'] as String?)?.trim() ?? '';
    final lojaIdAlvo = lojaIdExplicito.isNotEmpty
        ? lojaIdExplicito
        : (lojaAtiva?.id ?? '');

    final lojaAtual = AutorizadorLojaBalcao.obterLojaHospedada(
      lojaIdBruto: lojaIdAlvo,
      lojaAtiva: lojaAtiva,
      pdvProvider: ctx.pdvProvider,
      cpfOperadorBalcao: ctx.authProvider?.contaAtual?.cpf,
    );
    if (lojaAtual != null) {
      final clientes = List<Cliente>.from(lojaAtual.clientesLoja);
      final idx = clientes.indexWhere((c) => c.id == cliente.id);
      Cliente clienteEfetivo = cliente;
      if (idx != -1) {
        clienteEfetivo =
            ConsolidadorLwwEMidias.mesclarDoisClientes(clientes[idx], cliente);
        clientes[idx] = clienteEfetivo;
      } else {
        clientes.add(clienteEfetivo);
      }
      await ctx.pdvProvider!
          .atualizarListasLoja(lojaAtual.id, clientes: clientes);

      final payload = jsonEncode({
        'tipo': 'cliente_atualizado',
        'lojaId': lojaAtual.id,
        'cliente': clienteEfetivo.toJson(),
      });
      ctx.retransmitirParaOutros(payload, exceto: ws);
    }
  }

  static Future<void> processarLojaExcluida(
    WebSocket ws,
    Map<String, dynamic> dados,
    ServidorWsContext ctx,
  ) async {
    final lojaId = (dados['lojaId'] as String? ?? '').trim();
    if (lojaId.isEmpty) return;

    final temAssinaturaExclusao =
        (dados['assinaturaEd25519'] as String? ?? '').trim().isNotEmpty ||
            AssinaturaRedeService.temAssinaturaParcial(dados);
    if (temAssinaturaExclusao &&
        !(await AssinaturaRedeService.verificarPayload(dados))) {
      return;
    }

    final lojaAtual = AutorizadorLojaBalcao.obterLojaHospedada(
      lojaIdBruto: lojaId,
      lojaAtiva: ctx.obterLojaAtiva(),
      pdvProvider: ctx.pdvProvider,
      cpfOperadorBalcao: ctx.authProvider?.contaAtual?.cpf,
    );

    final terminal = ctx.terminaisWs[ws];
    final cpfTerm = (terminal?.cpf ?? '').replaceAll(RegExp(r'\D'), '');
    final cpfDono =
        (lojaAtual?.cpfDonoOriginal ?? '').replaceAll(RegExp(r'\D'), '');
    if (terminal == null ||
        terminal.tipoConexao == 'cliente' ||
        cpfTerm.isEmpty ||
        (cpfDono.isNotEmpty && cpfTerm != cpfDono) ||
        (cpfDono.isEmpty && !temAssinaturaExclusao)) {
      return;
    }

    final idEfetivo = lojaAtual?.id ?? lojaId;

    await LojasExcluidasService.registrarExclusao(
      lojaId: idEfetivo,
      cpfDono: dados['cpfDono']?.toString() ?? lojaAtual?.cpfDonoOriginal ?? '',
      nome: dados['nome']?.toString() ?? lojaAtual?.nome ?? '',
    );

    if (ctx.pdvProvider != null) {
      await ctx.pdvProvider!.excluirLoja(idEfetivo, originadaDaRede: true);
    } else {
      await LojasService.excluirLojaFisicamenteDoBanco(idEfetivo);
    }

    final payload = jsonEncode({
      'tipo': 'loja_excluida',
      'lojaId': idEfetivo,
      if (dados['cpfDono'] != null) 'cpfDono': dados['cpfDono'],
      if (dados['nome'] != null) 'nome': dados['nome'],
    });
    ctx.retransmitirParaOutros(payload, exceto: ws);
  }

  static Future<void> processarNovoConviteLoja(
    WebSocket ws,
    Map<String, dynamic> dados,
    ServidorWsContext ctx,
  ) async {
    if (dados['convite'] == null) return;
    final terminal = ctx.terminaisWs[ws];
    final cpfTerm = (terminal?.cpf ?? '').replaceAll(RegExp(r'\D'), '');
    if (cpfTerm.length != 11) return;
    final temAssinaturaConvite =
        (dados['assinaturaEd25519'] as String? ?? '').trim().isNotEmpty ||
            AssinaturaRedeService.temAssinaturaParcial(dados);
    if (temAssinaturaConvite &&
        (!AssinaturaRedeService.assinanteConfereComRemetente(dados, cpfTerm) ||
            !(await AssinaturaRedeService.verificarPayload(dados)))) {
      return;
    }
    try {
      final convite = ConviteLoja.fromJson(
        dados['convite'] as Map<String, dynamic>,
      );
      if (await LojasExcluidasService.estaExcluida(convite.lojaId)) {
        return;
      }
      final lojaHospedada = ctx.pdvProvider?.buscarPorId(convite.lojaId);
      if (lojaHospedada != null) {
        final ehDono = lojaHospedada.cpfDonoOriginal
                .replaceAll(RegExp(r'\D'), '') ==
            cpfTerm;
        final ehMembro = lojaHospedada.membros.any(
          (m) => m.cpf.replaceAll(RegExp(r'\D'), '') == cpfTerm,
        );
        if (!ehDono && !ehMembro) return;
      }
      Loja? lojaAnexa;
      if (dados['loja'] != null) {
        lojaAnexa = Loja.fromJson(dados['loja'] as Map<String, dynamic>);
        if (lojaAnexa.excluido ||
            await LojasExcluidasService.estaExcluida(lojaAnexa.id)) {
          return;
        }
        await LojasService.salvarLojaIndividual(lojaAnexa);
      }
      await ConvitesService.adicionar(
        convite.cpfConvidado,
        convite,
        originadoDaRede: true,
      );
      NotificacoesProvider.instanciaAtiva?.recarregarSeuCpf();

      final payload = jsonEncode({
        'tipo': 'novo_convite_loja',
        'convite': convite.toJson(),
        if (lojaAnexa != null) 'loja': lojaAnexa.toVisaoPublica().toJson(),
      });
      ctx.retransmitirParaOutros(payload, exceto: ws);
      debugPrint(
        '[ServidorRedeLocal] Convite da loja "${convite.nomeLoja}" para ${convite.cpfConvidado} retransmitido na rede local.',
      );
    } catch (e) {
      debugPrint(
        '[ServidorRedeLocal] Erro ao processar novo_convite_loja via WS: $e',
      );
    }
  }

  static Future<void> processarConviteLojaRemovido(
    WebSocket ws,
    Map<String, dynamic> dados,
    ServidorWsContext ctx,
  ) async {
    final terminal = ctx.terminaisWs[ws];
    final cpfTerm = (terminal?.cpf ?? '').replaceAll(RegExp(r'\D'), '');
    if (cpfTerm.length != 11) return;
    final temAssinaturaRem =
        (dados['assinaturaEd25519'] as String? ?? '').trim().isNotEmpty ||
            AssinaturaRedeService.temAssinaturaParcial(dados);
    if (temAssinaturaRem &&
        (!AssinaturaRedeService.assinanteConfereComRemetente(dados, cpfTerm) ||
            !(await AssinaturaRedeService.verificarPayload(dados)))) {
      return;
    }
    final cpf = dados['cpf'] as String?;
    final conviteId = dados['conviteId'] as String?;
    final cpfAlvo = (cpf ?? '').replaceAll(RegExp(r'\D'), '');
    if (cpfAlvo.isEmpty || (cpfAlvo != cpfTerm && terminal?.tipoConexao != 'membro')) {
      return;
    }
    if (cpf != null && conviteId != null) {
      await ConvitesService.remover(cpf, conviteId, originadoDaRede: true);
      NotificacoesProvider.instanciaAtiva?.recarregarSeuCpf();
      final payload = jsonEncode({
        'tipo': 'convite_loja_removido',
        'cpf': cpf,
        'conviteId': conviteId,
      });
      ctx.retransmitirParaOutros(payload, exceto: ws);
    }
  }
}
