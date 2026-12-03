import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/utils/json_isolate_utils.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador_loja_local.dart';
import 'package:nous/src/features/pdv/services/loja/gastos_diarios_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/movimentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pagamentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/turnos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/resolvedor_url_rede.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

class ResultadoPeriodoFinanceiroRede {
  final List<PedidoLoja> pedidos;
  final List<MovimentoEstoque> movimentos;
  final List<PagamentoFuncionario> pagamentos;
  final List<GastoDiario> gastosDiarios;
  final List<TurnoCaixa> turnosCaixa;

  const ResultadoPeriodoFinanceiroRede({
    required this.pedidos,
    required this.movimentos,
    required this.pagamentos,
    required this.gastosDiarios,
    required this.turnosCaixa,
  });
}

/// Busca o histórico financeiro completo de um período diretamente no servidor balcão
/// e consolida no SQLite local do dispositivo móvel para garantir paridade absoluta.
class SincronizadorFinanceiroRede {
  SincronizadorFinanceiroRede._();

  static Future<ResultadoPeriodoFinanceiroRede?> buscarEMesclarPeriodoDoBalcao({
    required String lojaId,
    required String cpfRemetente,
    DateTime? desde,
    DateTime? ate,
  }) async {
    final clienteRede = ClienteRedeLocal();
    final ip = clienteRede.ipServidor;
    final porta = clienteRede.portaServidor;
    if (!clienteRede.conectado ||
        ip == null ||
        porta == null ||
        ServidorRedeLocal().ativo) {
      return null;
    }

    try {
      final ehNuvem = ResolvedorUrlRede.ehHostNuvem(ip);
      final timeout = Duration(seconds: ehNuvem ? 12 : 5);
      final httpClient = HttpClient()..connectionTimeout = timeout;
      final uri = ResolvedorUrlRede.montarUriHttp(
        hostOuIp: ip,
        porta: porta,
        caminho: '/api/loja/financeiro_periodo',
        parametros: {
          'lojaId': lojaId,
          if (desde != null) 'desde': desde.toIso8601String(),
          if (ate != null) 'ate': ate.toIso8601String(),
        },
      );
      final req = await httpClient.getUrl(uri).timeout(timeout);
      final cpfLimpo = cpfRemetente.replaceAll(RegExp(r'\D'), '');
      if (cpfLimpo.isNotEmpty) {
        req.headers.set('x-cpf-remetente', cpfLimpo);
      }
      final resp = await req.close().timeout(timeout);
      if (resp.statusCode != HttpStatus.ok) return null;

      final body = await utf8.decodeStream(resp);
      final dados = await decodificarJsonMapaSeguro(body);
      if (dados['sucesso'] != true) return null;

      final pedidosRemotos = (dados['pedidos'] as List<dynamic>? ?? [])
          .map((e) => PedidoLoja.fromJson(e as Map<String, dynamic>))
          .toList();
      final movsRemotos = (dados['movimentos'] as List<dynamic>? ?? [])
          .map((e) => MovimentoEstoque.fromJson(e as Map<String, dynamic>))
          .toList();
      final pagsRemotos = (dados['pagamentos'] as List<dynamic>? ?? [])
          .map((e) => PagamentoFuncionario.fromJson(e as Map<String, dynamic>))
          .toList();
      final gastosRemotos = (dados['gastosDiarios'] as List<dynamic>? ?? [])
          .map((e) => GastoDiario.fromJson(e as Map<String, dynamic>))
          .toList();
      final turnosRemotos = (dados['turnosCaixa'] as List<dynamic>? ?? [])
          .map((e) => TurnoCaixa.fromJson(e as Map<String, dynamic>))
          .toList();

      // Mescla com eventuais registros locais antes de persistir no SQLite do celular
      final pedidosLocais = await PedidosRepositorioLoja.buscarPorIds(
        lojaId,
        pedidosRemotos.map((p) => p.id),
      );
      final pedidosParaSalvar = <PedidoLoja>[];
      for (final pr in pedidosRemotos) {
        final pl = pedidosLocais[pr.id];
        pedidosParaSalvar.add(
          pl != null ? ConsolidadorLojaLocal.mesclarDoisPedidos(pl, pr) : pr,
        );
      }

      final db = await BancoDadosService.db;
      await db.transaction((txn) async {
        await PedidosRepositorioLoja.salvarLote(
          txn,
          lojaId,
          pedidosParaSalvar,
        );
        await MovimentosRepositorioLoja.salvarLote(txn, lojaId, movsRemotos);
        await PagamentosRepositorioLoja.salvarLote(txn, lojaId, pagsRemotos);
        await GastosDiariosRepositorioLoja.salvarLote(
          txn,
          lojaId,
          gastosRemotos,
        );
        await TurnosRepositorioLoja.salvarLote(txn, lojaId, turnosRemotos);
      });

      return ResultadoPeriodoFinanceiroRede(
        pedidos: pedidosParaSalvar.where((p) => !p.excluido).toList(),
        movimentos: movsRemotos.where((m) => !m.excluido).toList(),
        pagamentos: pagsRemotos.where((p) => !p.excluido).toList(),
        gastosDiarios: gastosRemotos.where((g) => !g.excluido).toList(),
        turnosCaixa: turnosRemotos.where((t) => !t.excluido).toList(),
      );
    } catch (e) {
      debugPrint(
        '[SincronizadorFinanceiroRede] Falha ao buscar período financeiro do balcão: $e',
      );
      return null;
    }
  }
}
