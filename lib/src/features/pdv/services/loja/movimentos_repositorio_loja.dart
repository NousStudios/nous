import 'dart:async';
import 'dart:convert';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/log_diagnostico_service.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class MovimentosRepositorioLoja {
  static const int limitePadraoMemoria = 120;
  static bool _colunasVerificadas = false;

  static Future<void> _garantirColunasMigradas(DatabaseExecutor executor) async {
    if (_colunasVerificadas) return;
    try {
      final colunas = await executor.rawQuery(
        'PRAGMA table_info(movimentos_estoque);',
      );
      final nomes = colunas.map((c) => c['name']?.toString() ?? '').toSet();
      if (!nomes.contains('quantidade_assinada')) {
        await executor.execute(
          'ALTER TABLE movimentos_estoque ADD COLUMN quantidade_assinada REAL;',
        );
      }
      if (!nomes.contains('excluido')) {
        await executor.execute(
          'ALTER TABLE movimentos_estoque ADD COLUMN excluido INTEGER NOT NULL DEFAULT 0;',
        );
      }
      _colunasVerificadas = true;
    } catch (e, st) {
      unawaited(
        LogDiagnosticoService.registrar(
          'DB_MIGRACAO',
          'Falha ao garantir colunas de movimentos_estoque: $e | $st',
        ),
      );
    }
  }

  static Future<List<MovimentoEstoque>> carregarParaMemoria(
    String lojaId, {
    DatabaseExecutor? executor,
    int? limite = limitePadraoMemoria,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    final usarLimite = limite != null && limite > 0;
    final rows = await db.query(
      'movimentos_estoque',
      where: 'loja_id = ?',
      whereArgs: [lojaId],
      orderBy: 'data_hora DESC',
      limit: usarLimite ? limite : null,
    );

    final mapa = <String, MovimentoEstoque>{};
    for (final r in rows) {
      final mov =
          MovimentoEstoque.fromJson(jsonDecode(r['dados_json'] as String));
      if (!mov.excluido) mapa[mov.id] = mov;
    }

    if (usarLimite) {
      final naoPagosRows = await db.query(
        'movimentos_estoque',
        where: 'loja_id = ? AND dados_json LIKE ?',
        whereArgs: [lojaId, '%"pago":false%'],
        orderBy: 'data_hora DESC',
      );
      for (final r in naoPagosRows) {
        final mov =
            MovimentoEstoque.fromJson(jsonDecode(r['dados_json'] as String));
        if (!mov.excluido && !mov.pago) {
          mapa.putIfAbsent(mov.id, () => mov);
        }
      }
    }

    return mapa.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
  }

  /// Calcula o mapa completo de saldos (`itemId -> saldo`) diretamente no SQLite
  /// via `SUM ... GROUP BY` (instantâneo mesmo com centenas de milhares de linhas).
  static Future<Map<String, double>> calcularMapaSaldosPorLoja(
    String lojaId, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    try {
      final semBackfill = await db.rawQuery(
        'SELECT COUNT(*) as total FROM movimentos_estoque '
        'WHERE loja_id = ? AND quantidade_assinada IS NULL',
        [lojaId],
      );
      final pendentes = semBackfill.isNotEmpty
          ? ((semBackfill.first['total'] as num?)?.toInt() ?? 0)
          : 0;
      if (pendentes == 0) {
        final rows = await db.rawQuery(
          'SELECT item_id, SUM(quantidade_assinada) AS saldo '
          'FROM movimentos_estoque '
          'WHERE loja_id = ? AND excluido = 0 '
          'GROUP BY item_id',
          [lojaId],
        );
        final saldos = <String, double>{};
        for (final r in rows) {
          final itemId = r['item_id'] as String? ?? '';
          if (itemId.isEmpty) continue;
          final saldo = (r['saldo'] as num?)?.toDouble() ?? 0.0;
          saldos[itemId] = (saldo * 10000).round() / 10000;
        }
        return saldos;
      }
    } catch (_) {}

    final movimentos = await carregarParaMemoria(
      lojaId,
      executor: executor,
      limite: null,
    );
    final saldos = <String, double>{};
    for (final m in movimentos) {
      saldos[m.itemId] = (saldos[m.itemId] ?? 0.0) + m.quantidadeComSinal;
    }
    return saldos;
  }

  static Future<void> salvarLote(
    DatabaseExecutor executor,
    String lojaId,
    List<MovimentoEstoque> movimentos,
  ) async {
    if (movimentos.isEmpty) return;

    await _garantirColunasMigradas(executor);
    final batch = executor.batch();
    for (final mov in movimentos) {
      final dadosJson = jsonEncode(mov.toJson());
      batch.insert(
        'movimentos_estoque',
        {
          'id': mov.id,
          'loja_id': lojaId,
          'item_id': mov.itemId,
          'tipo': mov.tipo.name,
          'data_hora': mov.dataHora.toIso8601String(),
          'custo_total': mov.custoTotal,
          'quantidade_assinada': mov.quantidadeComSinal,
          'excluido': mov.excluido ? 1 : 0,
          'dados_json': dadosJson,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  static Future<MovimentoEstoque?> buscarPorId(
    String lojaId,
    String movimentoId, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    final rows = await db.query(
      'movimentos_estoque',
      where: 'loja_id = ? AND id = ?',
      whereArgs: [lojaId, movimentoId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return MovimentoEstoque.fromJson(
      jsonDecode(rows.first['dados_json'] as String) as Map<String, dynamic>,
    );
  }

  static Future<Map<String, MovimentoEstoque>> buscarPorIds(
    String lojaId,
    Iterable<String> ids, {
    DatabaseExecutor? executor,
  }) async {
    final listaIds = ids.where((id) => id.isNotEmpty).toSet().toList();
    if (listaIds.isEmpty) return const {};
    final db = executor ?? await BancoDadosService.db;
    final mapa = <String, MovimentoEstoque>{};
    for (var i = 0; i < listaIds.length; i += 400) {
      final lote = listaIds.sublist(i, i + 400 > listaIds.length ? listaIds.length : i + 400);
      final placeholders = List.filled(lote.length, '?').join(',');
      final rows = await db.query(
        'movimentos_estoque',
        where: 'loja_id = ? AND id IN ($placeholders)',
        whereArgs: [lojaId, ...lote],
      );
      for (final row in rows) {
        final m = MovimentoEstoque.fromJson(
          jsonDecode(row['dados_json'] as String) as Map<String, dynamic>,
        );
        mapa[m.id] = m;
      }
    }
    return mapa;
  }

  static Future<void> excluirPorId(
    String lojaId,
    String movimentoId, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    await db.delete(
      'movimentos_estoque',
      where: 'loja_id = ? AND id = ?',
      whereArgs: [lojaId, movimentoId],
    );
  }

  static Future<void> excluirTodosDaLoja(
    String lojaId, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    await db.delete(
      'movimentos_estoque',
      where: 'loja_id = ?',
      whereArgs: [lojaId],
    );
  }

  static Future<List<MovimentoEstoque>> carregarPaginado({
    required String lojaId,
    int? limite = 50,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
    String? itemId,
  }) async {
    final db = await BancoDadosService.db;
    final condicoes = <String>['loja_id = ?'];
    final args = <dynamic>[lojaId];

    if (dataInicio != null) {
      condicoes.add('data_hora >= ?');
      args.add(dataInicio.toIso8601String());
    }
    if (dataFim != null) {
      condicoes.add('data_hora <= ?');
      args.add(dataFim.toIso8601String());
    }
    if (itemId != null && itemId.isNotEmpty) {
      condicoes.add('item_id = ?');
      args.add(itemId);
    }

    final usarLimite = limite != null && limite > 0;
    final rows = await db.query(
      'movimentos_estoque',
      where: condicoes.join(' AND '),
      whereArgs: args,
      orderBy: 'data_hora DESC',
      limit: usarLimite ? limite : null,
      offset: usarLimite ? offset : null,
    );

    return rows
        .map((r) =>
            MovimentoEstoque.fromJson(jsonDecode(r['dados_json'] as String)))
        .where((m) => !m.excluido)
        .toList();
  }

  static Future<int> contarTotal({
    required String lojaId,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) async {
    final db = await BancoDadosService.db;
    final condicoes = <String>['loja_id = ?'];
    final args = <dynamic>[lojaId];

    if (dataInicio != null) {
      condicoes.add('data_hora >= ?');
      args.add(dataInicio.toIso8601String());
    }
    if (dataFim != null) {
      condicoes.add('data_hora <= ?');
      args.add(dataFim.toIso8601String());
    }

    final resultado = await db.rawQuery(
      'SELECT COUNT(*) as total FROM movimentos_estoque WHERE ${condicoes.join(' AND ')}',
      args,
    );

    if (resultado.isNotEmpty && resultado.first.containsKey('total')) {
      final val = resultado.first['total'];
      if (val is int) return val;
      if (val is num) return val.toInt();
    }
    return 0;
  }
}
