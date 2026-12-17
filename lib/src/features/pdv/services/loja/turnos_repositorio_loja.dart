import 'dart:convert';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class TurnosRepositorioLoja {
  static const int limitePadraoMemoria = 40;

  static Future<List<TurnoCaixa>> carregarParaMemoria(
    String lojaId, {
    DatabaseExecutor? executor,
    int? limite = limitePadraoMemoria,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    final rowsAbertos = await db.query(
      'turnos_caixa',
      where: 'loja_id = ? AND aberto = 1',
      whereArgs: [lojaId],
      orderBy: 'data_abertura DESC',
    );
    final usarLimite = limite != null && limite > 0;
    final rowsFechados = await db.query(
      'turnos_caixa',
      where: 'loja_id = ? AND aberto = 0',
      whereArgs: [lojaId],
      orderBy: 'data_abertura DESC',
      limit: usarLimite ? limite : null,
    );

    final turnos = <TurnoCaixa>[
      ...rowsAbertos
          .map((r) => TurnoCaixa.fromJson(jsonDecode(r['dados_json'] as String)))
          .where((t) => !t.excluido),
      ...rowsFechados
          .map((r) => TurnoCaixa.fromJson(jsonDecode(r['dados_json'] as String)))
          .where((t) => !t.excluido),
    ];
    turnos.sort((a, b) => b.dataAbertura.compareTo(a.dataAbertura));
    return turnos;
  }

  static Future<void> salvarLote(
    DatabaseExecutor executor,
    String lojaId,
    List<TurnoCaixa> turnos,
  ) async {
    if (turnos.isEmpty) return;

    final batch = executor.batch();
    for (final turno in turnos) {
      final dadosJson = jsonEncode(turno.toJson());
      batch.insert(
        'turnos_caixa',
        {
          'id': turno.id,
          'loja_id': lojaId,
          'aberto': turno.aberto ? 1 : 0,
          'data_abertura': turno.dataAbertura.toIso8601String(),
          'dados_json': dadosJson,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  static Future<void> excluirPorId(
    String lojaId,
    String turnoId, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    await db.delete(
      'turnos_caixa',
      where: 'loja_id = ? AND id = ?',
      whereArgs: [lojaId, turnoId],
    );
  }

  static Future<void> excluirTodosDaLoja(
    String lojaId, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    await db.delete(
      'turnos_caixa',
      where: 'loja_id = ?',
      whereArgs: [lojaId],
    );
  }

  static Future<Map<String, TurnoCaixa>> buscarPorIds(
    String lojaId,
    Iterable<String> ids, {
    DatabaseExecutor? executor,
  }) async {
    final listaIds = ids.where((id) => id.isNotEmpty).toSet().toList();
    if (listaIds.isEmpty) return const {};
    final db = executor ?? await BancoDadosService.db;
    final mapa = <String, TurnoCaixa>{};
    for (var i = 0; i < listaIds.length; i += 400) {
      final lote = listaIds.sublist(i, i + 400 > listaIds.length ? listaIds.length : i + 400);
      final placeholders = List.filled(lote.length, '?').join(',');
      final rows = await db.query(
        'turnos_caixa',
        where: 'loja_id = ? AND id IN ($placeholders)',
        whereArgs: [lojaId, ...lote],
      );
      for (final row in rows) {
        final t = TurnoCaixa.fromJson(
          jsonDecode(row['dados_json'] as String) as Map<String, dynamic>,
        );
        mapa[t.id] = t;
      }
    }
    return mapa;
  }

  static Future<List<TurnoCaixa>> carregarPaginado({
    required String lojaId,
    int? limite = 50,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) async {
    final db = await BancoDadosService.db;
    final condicoes = <String>['loja_id = ?'];
    final args = <dynamic>[lojaId];

    if (dataInicio != null) {
      condicoes.add('data_abertura >= ?');
      args.add(dataInicio.toIso8601String());
    }
    if (dataFim != null) {
      condicoes.add('data_abertura <= ?');
      args.add(dataFim.toIso8601String());
    }

    final usarLimite = limite != null && limite > 0;
    final rows = await db.query(
      'turnos_caixa',
      where: condicoes.join(' AND '),
      whereArgs: args,
      orderBy: 'data_abertura DESC',
      limit: usarLimite ? limite : null,
      offset: usarLimite ? offset : null,
    );

    return rows
        .map((r) => TurnoCaixa.fromJson(jsonDecode(r['dados_json'] as String)))
        .where((t) => !t.excluido)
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
      condicoes.add('data_abertura >= ?');
      args.add(dataInicio.toIso8601String());
    }
    if (dataFim != null) {
      condicoes.add('data_abertura <= ?');
      args.add(dataFim.toIso8601String());
    }

    final resultado = await db.rawQuery(
      'SELECT COUNT(*) as total FROM turnos_caixa WHERE ${condicoes.join(' AND ')}',
      args,
    );

    if (resultado.isEmpty) return 0;
    final valor = resultado.first['total'];
    if (valor is int) return valor;
    if (valor is num) return valor.toInt();
    return 0;
  }
}
