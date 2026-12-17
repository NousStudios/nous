import 'dart:convert';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';

/// Repositório SQLite para registros de gastos diários ([GastoDiario]) da loja,
/// evitando o crescimento ilimitado do JSON principal em `lojas.dados_json`.
class GastosDiariosRepositorioLoja {
  GastosDiariosRepositorioLoja._();

  static const int limitePadraoMemoria = 150;

  static Future<List<GastoDiario>> carregarParaMemoria(
    String lojaId, {
    int? limite = limitePadraoMemoria,
    DatabaseExecutor? executor,
  }) async {
    final recentes = await carregarPaginado(
      lojaId: lojaId,
      limite: limite,
      offset: 0,
      executor: executor,
    );
    if (limite == null || limite <= 0) return recentes;

    final db = executor ?? await BancoDadosService.db;
    final naoPagosRows = await db.query(
      'gastos_diarios_loja',
      where: 'loja_id = ? AND dados_json LIKE ?',
      whereArgs: [lojaId, '%"pago":false%'],
      orderBy: 'data_hora DESC',
    );
    if (naoPagosRows.isEmpty) return recentes;

    final mapa = <String, GastoDiario>{for (final g in recentes) g.id: g};
    for (final r in naoPagosRows) {
      final gasto =
          GastoDiario.fromJson(jsonDecode(r['dados_json'] as String));
      if (!gasto.excluido && !gasto.pago) {
        mapa.putIfAbsent(gasto.id, () => gasto);
      }
    }
    return mapa.values.toList()
      ..sort((a, b) => b.dataHora.compareTo(a.dataHora));
  }

  static Future<List<GastoDiario>> carregarPaginado({
    required String lojaId,
    int? limite = 150,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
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

    final usarLimite = limite != null && limite > 0;
    final rows = await db.query(
      'gastos_diarios_loja',
      where: whereClauses.join(' AND '),
      whereArgs: whereArgs,
      orderBy: 'data_hora DESC',
      limit: usarLimite ? limite : null,
      offset: usarLimite ? offset : null,
    );

    final lista = rows
        .map((r) => GastoDiario.fromJson(jsonDecode(r['dados_json'] as String)))
        .toList();
    if (incluirExcluidos) return lista;
    return lista.where((g) => !g.excluido).toList();
  }

  static Future<void> salvarLote(
    DatabaseExecutor txn,
    String lojaId,
    List<GastoDiario> gastos,
  ) async {
    if (gastos.isEmpty) return;
    final batch = txn.batch();
    for (final gasto in gastos) {
      batch.insert(
        'gastos_diarios_loja',
        {
          'id': gasto.id,
          'loja_id': lojaId,
          'data_hora': gasto.dataHora.toIso8601String(),
          'dados_json': jsonEncode(gasto.toJson()),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  static Future<Map<String, GastoDiario>> buscarPorIds(
    String lojaId,
    Iterable<String> ids, {
    DatabaseExecutor? executor,
  }) async {
    final listaIds = ids.where((id) => id.isNotEmpty).toSet().toList();
    if (listaIds.isEmpty) return const {};
    final db = executor ?? await BancoDadosService.db;
    final mapa = <String, GastoDiario>{};
    for (var i = 0; i < listaIds.length; i += 400) {
      final lote = listaIds.sublist(i, i + 400 > listaIds.length ? listaIds.length : i + 400);
      final placeholders = List.filled(lote.length, '?').join(',');
      final rows = await db.query(
        'gastos_diarios_loja',
        where: 'loja_id = ? AND id IN ($placeholders)',
        whereArgs: [lojaId, ...lote],
      );
      for (final row in rows) {
        final g = GastoDiario.fromJson(
          jsonDecode(row['dados_json'] as String) as Map<String, dynamic>,
        );
        mapa[g.id] = g;
      }
    }
    return mapa;
  }

  static Future<void> excluirTodosDaLoja(
    String lojaId, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    await db.delete(
      'gastos_diarios_loja',
      where: 'loja_id = ?',
      whereArgs: [lojaId],
    );
  }

  static Future<void> excluirIndividual(
    String lojaId,
    String gastoId, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    await db.delete(
      'gastos_diarios_loja',
      where: 'id = ? AND loja_id = ?',
      whereArgs: [gastoId, lojaId],
    );
  }
}
