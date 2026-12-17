import 'dart:convert';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/utils/texto_utils.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';

/// Repositório SQLite especializado em consultas e persistência de pedidos de loja,
/// com suporte nativo a paginação, lazy-loading e retenção inteligente em memória RAM.
class PedidosRepositorioLoja {
  PedidosRepositorioLoja._();

  /// Carrega os pedidos ativos (em aberto/andamento) e os últimos [limiteHistorico]
  /// pedidos concluídos/cancelados para consumo em memória sem sobrecarregar o Heap.
  static Future<List<PedidoLoja>> carregarParaMemoria(
    String lojaId, {
    int? limiteHistorico = 80,
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;

    if (limiteHistorico == null || limiteHistorico <= 0) {
      final pedRows = await db.query(
        'pedidos',
        where: 'loja_id = ?',
        whereArgs: [lojaId],
        orderBy: 'data_hora DESC',
      );
      return pedRows
          .map((r) => PedidoLoja.fromJson(jsonDecode(r['dados_json'] as String)))
          .where((p) => !p.excluido)
          .toList();
    }

    // 1. Sempre carrega todos os pedidos ativos (novo e aceito) para nenhuma operação ficar oculta
    final ativosRows = await db.query(
      'pedidos',
      where: 'loja_id = ? AND status IN (?, ?)',
      whereArgs: [lojaId, StatusPedido.novo.name, StatusPedido.aceito.name],
      orderBy: 'data_hora DESC',
    );
    final pedidosAtivos = ativosRows
        .map((r) => PedidoLoja.fromJson(jsonDecode(r['dados_json'] as String)))
        .where((p) => !p.excluido)
        .toList();

    // 2. Sempre carrega todos os pedidos finalizados que ainda possuem dívida a prazo em aberto,
    // garantindo que nenhuma pendência financeira antiga fique oculta da memória.
    final aPrazoCandidatosRows = await db.query(
      'pedidos',
      where:
          'loja_id = ? AND status NOT IN (?, ?) AND (dados_json LIKE ? OR dados_json LIKE ? OR dados_json LIKE ?)',
      whereArgs: [
        lojaId,
        StatusPedido.novo.name,
        StatusPedido.aceito.name,
        '%"quitado":false%',
        '%Prazo%',
        '%prazo%',
      ],
      orderBy: 'data_hora DESC',
    );
    final pedidosAPrazoEmAberto = aPrazoCandidatosRows
        .map((r) => PedidoLoja.fromJson(jsonDecode(r['dados_json'] as String)))
        .where((p) => !p.excluido && p.aPrazoEmAberto)
        .toList();

    // 3. Carrega a janela mais recente de pedidos finalizados
    final historicoRows = await db.query(
      'pedidos',
      where: 'loja_id = ? AND status NOT IN (?, ?)',
      whereArgs: [lojaId, StatusPedido.novo.name, StatusPedido.aceito.name],
      orderBy: 'data_hora DESC',
      limit: limiteHistorico,
    );
    final pedidosHistorico = historicoRows
        .map((r) => PedidoLoja.fromJson(jsonDecode(r['dados_json'] as String)))
        .where((p) => !p.excluido)
        .toList();

    final mapaUnificado = <String, PedidoLoja>{
      for (final p in pedidosAtivos) p.id: p,
      for (final p in pedidosAPrazoEmAberto) p.id: p,
      for (final p in pedidosHistorico) p.id: p,
    };
    final todos = mapaUnificado.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
    return todos;
  }

  /// Consulta paginada sob demanda diretamente no banco SQLite para relatórios,
  /// históricos de períodos extensos e telas de auditoria.
  static Future<List<PedidoLoja>> carregarPaginado({
    required String lojaId,
    int? limite = 100,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
    StatusPedido? status,
    bool incluirExcluidos = false,
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    final whereClauses = <String>['loja_id = ?'];
    final whereArgs = <dynamic>[lojaId];

    if (dataInicio != null) {
      whereClauses.add('data_hora >= ?');
      whereArgs.add(dataInicio.toIso8601String());
    }
    if (dataFim != null) {
      whereClauses.add('data_hora <= ?');
      whereArgs.add(dataFim.toIso8601String());
    }
    if (status != null) {
      whereClauses.add('status = ?');
      whereArgs.add(status.name);
    }

    final usarLimite = limite != null && limite > 0;
    final rows = await db.query(
      'pedidos',
      where: whereClauses.join(' AND '),
      whereArgs: whereArgs,
      orderBy: 'data_hora DESC',
      limit: usarLimite ? limite : null,
      offset: usarLimite ? offset : null,
    );

    final lista = rows
        .map((r) => PedidoLoja.fromJson(jsonDecode(r['dados_json'] as String)));
    return (incluirExcluidos ? lista : lista.where((p) => !p.excluido))
        .toList();
  }

  /// Carrega pedidos antigos que possuem recebimentos de fiado (`pagamentosFiado`)
  /// registrados dentro do período [dataInicio..dataFim], garantindo que
  /// quitações de vendas antigas continuem aparecendo no Financeiro após reiniciar o app.
  static Future<List<PedidoLoja>> carregarComPagamentosFiado({
    required String lojaId,
    DateTime? dataInicio,
    DateTime? dataFim,
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    final rows = await db.query(
      'pedidos',
      where: 'loja_id = ? AND dados_json LIKE ?',
      whereArgs: [lojaId, '%pagamentosFiado%'],
    );
    if (rows.isEmpty) return [];

    final resultado = <PedidoLoja>[];
    for (final r in rows) {
      final p = PedidoLoja.fromJson(jsonDecode(r['dados_json'] as String));
      if (p.excluido || p.pagamentosFiado.isEmpty) continue;
      final temNoPeriodo = p.pagamentosFiado.any((pg) {
        if (dataInicio != null && pg.dataHora.isBefore(dataInicio)) {
          return false;
        }
        if (dataFim != null && pg.dataHora.isAfter(dataFim)) return false;
        return true;
      });
      if (temNoPeriodo) resultado.add(p);
    }
    return resultado;
  }

  /// Expressão SQLite que remove acentos comuns do português para buscas humanas
  /// (ex.: buscar "joao" encontra "João", buscar "acai" encontra "Açaí").
  static String _sqlSemAcento(String coluna) {
    const mapa = [
      ['á', 'a'], ['à', 'a'], ['â', 'a'], ['ã', 'a'],
      ['Á', 'a'], ['À', 'a'], ['Â', 'a'], ['Ã', 'a'],
      ['é', 'e'], ['è', 'e'], ['ê', 'e'],
      ['É', 'e'], ['È', 'e'], ['Ê', 'e'],
      ['í', 'i'], ['ì', 'i'], ['î', 'i'],
      ['Í', 'i'], ['Ì', 'i'], ['Î', 'i'],
      ['ó', 'o'], ['ò', 'o'], ['ô', 'o'], ['õ', 'o'],
      ['Ó', 'o'], ['Ò', 'o'], ['Ô', 'o'], ['Õ', 'o'],
      ['ú', 'u'], ['ù', 'u'], ['û', 'u'],
      ['Ú', 'u'], ['Ù', 'u'], ['Û', 'u'],
      ['ç', 'c'], ['Ç', 'c'],
    ];
    var expr = 'LOWER(COALESCE($coluna, \'\'))';
    for (final par in mapa) {
      expr = "REPLACE($expr, '${par[0]}', '${par[1]}')";
    }
    return expr;
  }

  /// Carrega todo o histórico de pedidos de um cliente específico diretamente do SQLite,
  /// combinando correspondência por [clienteId] (no JSON) ou por [clienteNome] normalizado
  /// (insensível a maiúsculas e acentos).
  static Future<List<PedidoLoja>> carregarPorCliente({
    required String lojaId,
    required String clienteId,
    String clienteNome = '',
    DatabaseExecutor? executor,
  }) async {
    final idLimpo = clienteId.trim();
    final nomeAlvo = clienteNome.trim().toLowerCase();
    final nomeNormalizado = TextoUtils.normalizarParaBusca(clienteNome);
    if (idLimpo.isEmpty && nomeAlvo.isEmpty) return [];

    final db = executor ?? await BancoDadosService.db;
    final filtrosCliente = <String>[];
    final whereArgs = <dynamic>[lojaId];

    if (idLimpo.isNotEmpty) {
      filtrosCliente.add('dados_json LIKE ?');
      whereArgs.add('%"clienteId":"$idLimpo"%');
    }
    if (nomeNormalizado.isNotEmpty) {
      filtrosCliente.add('TRIM(${_sqlSemAcento('cliente_nome')}) = ?');
      whereArgs.add(nomeNormalizado);
    }

    final rows = await db.query(
      'pedidos',
      where: 'loja_id = ? AND (${filtrosCliente.join(' OR ')})',
      whereArgs: whereArgs,
      orderBy: 'data_hora DESC',
    );

    final pedidos = <PedidoLoja>[];
    for (final row in rows) {
      final pedido =
          PedidoLoja.fromJson(jsonDecode(row['dados_json'] as String));
      if (pedido.excluido) continue;
      if (pedido.pertenceAoCliente(idLimpo, clienteNomeAlvo: nomeAlvo)) {
        pedidos.add(pedido);
      }
    }
    return pedidos;
  }

  /// Busca pedidos diretamente no SQLite por termo livre (número com ou sem zeros à esquerda,
  /// data humana, cliente ou conteúdo do JSON, insensível a acentos), garantindo que pesquisas
  /// em lojas com dezenas de milhares de vendas encontrem registros antigos.
  static Future<List<PedidoLoja>> buscarPorTermo({
    required String lojaId,
    required String termo,
    int limite = 120,
    DateTime? dataInicio,
    DatabaseExecutor? executor,
  }) async {
    final limpo = termo.trim().toLowerCase().replaceAll('#', '');
    final normalizado = TextoUtils.normalizarParaBusca(limpo);
    if (limpo.isEmpty) return [];

    final db = executor ?? await BancoDadosService.db;
    final filtroData = TextoUtils.extrairFiltroDataHumana(termo);
    final whereClauses = <String>['loja_id = ?'];
    final whereArgs = <dynamic>[lojaId];

    if (filtroData != null) {
      final mm = filtroData.mes.toString().padLeft(2, '0');
      final dd = filtroData.dia.toString().padLeft(2, '0');
      if (filtroData.ano != null) {
        final yyyy = filtroData.ano!.toString().padLeft(4, '0');
        whereClauses.add('data_hora LIKE ?');
        whereArgs.add('$yyyy-$mm-$dd%');
      } else {
        whereClauses.add('data_hora LIKE ?');
        whereArgs.add('%-$mm-$dd%');
      }
    } else {
      final numeroExato = int.tryParse(limpo);
      final condicoesTermo = <String>[
        'CAST(numero AS TEXT) LIKE ?',
        '${_sqlSemAcento('cliente_nome')} LIKE ?',
        '${_sqlSemAcento('dados_json')} LIKE ?',
      ];
      final likeNorm = '%$normalizado%';
      whereArgs.addAll(['%$limpo%', likeNorm, likeNorm]);
      if (numeroExato != null) {
        condicoesTermo.add('numero = ?');
        whereArgs.add(numeroExato);
      }
      whereClauses.add('(${condicoesTermo.join(' OR ')})');
    }

    if (dataInicio != null) {
      whereClauses.add('data_hora >= ?');
      whereArgs.add(dataInicio.toIso8601String());
    }

    final rows = await db.query(
      'pedidos',
      where: whereClauses.join(' AND '),
      whereArgs: whereArgs,
      orderBy: 'data_hora DESC',
      limit: limite,
    );

    final lista = rows
        .map((r) => PedidoLoja.fromJson(jsonDecode(r['dados_json'] as String)))
        .where((p) => !p.excluido);
    if (filtroData != null) {
      return lista
          .where((p) => TextoUtils.correspondeDataHumana(p.dataHora, filtroData))
          .toList();
    }
    return lista.toList();
  }

  /// Conta o total de pedidos que correspondem aos filtros sem decodificar objetos na memória.
  static Future<int> contarTotal({
    required String lojaId,
    DateTime? dataInicio,
    DateTime? dataFim,
    StatusPedido? status,
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    final whereClauses = <String>['loja_id = ?'];
    final whereArgs = <dynamic>[lojaId];

    if (dataInicio != null) {
      whereClauses.add('data_hora >= ?');
      whereArgs.add(dataInicio.toIso8601String());
    }
    if (dataFim != null) {
      whereClauses.add('data_hora <= ?');
      whereArgs.add(dataFim.toIso8601String());
    }
    if (status != null) {
      whereClauses.add('status = ?');
      whereArgs.add(status.name);
    }

    final result = await db.rawQuery(
      'SELECT COUNT(*) as total FROM pedidos WHERE ${whereClauses.join(' AND ')}',
      whereArgs,
    );
    if (result.isNotEmpty && result.first.containsKey('total')) {
      final val = result.first['total'];
      if (val is int) return val;
      if (val is num) return val.toInt();
    }
    return 0;
  }

  /// Insere ou atualiza um pedido individualmente de forma rápida no SQLite sem reescrever a loja inteira.
  static Future<void> salvarIndividual(
    PedidoLoja pedido, {
    String? lojaIdFallback,
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    final lId = pedido.lojaId.isNotEmpty ? pedido.lojaId : (lojaIdFallback ?? '');
    await db.insert(
      'pedidos',
      {
        'id': pedido.id,
        'loja_id': lId,
        'numero': pedido.numero,
        'data_hora': pedido.dataHora.toIso8601String(),
        'status': pedido.status.name,
        'valor': pedido.valor,
        'cliente_nome': pedido.clienteNome,
        'dados_json': jsonEncode(pedido.toJson()),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Insere ou atualiza pedidos em lote de forma transacional e não-destrutiva.
  static Future<void> salvarLote(
    DatabaseExecutor txn,
    String lojaId,
    List<PedidoLoja> pedidos,
  ) async {
    if (pedidos.isEmpty) return;
    final batch = txn.batch();
    for (final p in pedidos) {
      batch.insert(
        'pedidos',
        {
          'id': p.id,
          'loja_id': p.lojaId.isNotEmpty ? p.lojaId : lojaId,
          'numero': p.numero,
          'data_hora': p.dataHora.toIso8601String(),
          'status': p.status.name,
          'valor': p.valor,
          'cliente_nome': p.clienteNome,
          'dados_json': jsonEncode(p.toJson()),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// Busca um pedido específico no SQLite pelo [pedidoId], incluindo
  /// pedidos históricos ou tombstones (`excluido == true`), para impedir
  /// que um terminal desatualizado ressuscite dívidas já quitadas ou excluídas.
  static Future<PedidoLoja?> buscarPorId(
    String lojaId,
    String pedidoId, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    final rows = await db.query(
      'pedidos',
      where: 'loja_id = ? AND id = ?',
      whereArgs: [lojaId, pedidoId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return PedidoLoja.fromJson(
      jsonDecode(rows.first['dados_json'] as String) as Map<String, dynamic>,
    );
  }

  /// Busca múltiplos pedidos no SQLite pelos seus [ids] (incluindo históricos
  /// e tombstones) em lotes seguros.
  static Future<Map<String, PedidoLoja>> buscarPorIds(
    String lojaId,
    Iterable<String> ids, {
    DatabaseExecutor? executor,
  }) async {
    final listaIds = ids.where((e) => e.isNotEmpty).toSet().toList();
    if (listaIds.isEmpty) return const {};
    final db = executor ?? await BancoDadosService.db;
    final resultado = <String, PedidoLoja>{};
    const tamanhoLote = 200;
    for (var i = 0; i < listaIds.length; i += tamanhoLote) {
      final fim = (i + tamanhoLote > listaIds.length)
          ? listaIds.length
          : i + tamanhoLote;
      final lote = listaIds.sublist(i, fim);
      final placeholders = List.filled(lote.length, '?').join(', ');
      final rows = await db.query(
        'pedidos',
        where: 'loja_id = ? AND id IN ($placeholders)',
        whereArgs: [lojaId, ...lote],
      );
      for (final r in rows) {
        final p = PedidoLoja.fromJson(
          jsonDecode(r['dados_json'] as String) as Map<String, dynamic>,
        );
        resultado[p.id] = p;
      }
    }
    return resultado;
  }

  /// Carrega pedidos que tiveram `atualizadaEm` ou recebimentos de fiado
  /// recentes (a partir de [desde]), garantindo que quitações de dívidas
  /// antigas sejam propagadas para dispositivos que reconectam na rede.
  static Future<List<PedidoLoja>> carregarAtualizadosRecentemente(
    String lojaId, {
    required DateTime desde,
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    // Margem de 14h para cobrir comparações entre timestamps gravados em hora local e UTC.
    final desdeSqlMargem =
        desde.subtract(const Duration(hours: 14)).toIso8601String();
    List<Map<String, Object?>> rows;
    try {
      rows = await db.query(
        'pedidos',
        where:
            "loja_id = ? AND (data_hora >= ? OR json_extract(dados_json, '\$.atualizadaEm') >= ? OR dados_json LIKE ?)",
        whereArgs: [lojaId, desdeSqlMargem, desdeSqlMargem, '%pagamentosFiado%'],
        orderBy:
            "COALESCE(json_extract(dados_json, '\$.atualizadaEm'), data_hora) DESC",
        limit: 500,
      );
    } catch (_) {
      rows = await db.query(
        'pedidos',
        where: 'loja_id = ? AND (data_hora >= ? OR dados_json LIKE ?)',
        whereArgs: [lojaId, desdeSqlMargem, '%pagamentosFiado%'],
        orderBy: 'data_hora DESC',
        limit: 500,
      );
    }
    if (rows.isEmpty) return const [];
    final resultado = <PedidoLoja>[];
    for (final r in rows) {
      final p = PedidoLoja.fromJson(
        jsonDecode(r['dados_json'] as String) as Map<String, dynamic>,
      );
      final atualizadoRecente =
          p.atualizadaEm != null && !p.atualizadaEm!.toLocal().isBefore(desde);
      final fiadoRecente = p.pagamentosFiado.any(
        (pg) => !pg.dataHora.toLocal().isBefore(desde),
      );
      if (atualizadoRecente || fiadoRecente) {
        resultado.add(p);
      }
    }
    return resultado;
  }

  static Future<void> excluirPorId(
    String lojaId,
    String pedidoId, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    await db.delete(
      'pedidos',
      where: 'loja_id = ? AND id = ?',
      whereArgs: [lojaId, pedidoId],
    );
  }

  static Future<void> excluirTodosDaLoja(
    String lojaId, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    await db.delete(
      'pedidos',
      where: 'loja_id = ?',
      whereArgs: [lojaId],
    );
  }
}
