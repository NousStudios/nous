import 'dart:convert';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';

/// Repositório SQLite para registros de auditoria ([RegistroAcao]) da loja,
/// evitando o crescimento ilimitado do JSON principal em `lojas.dados_json`.
class AcoesRepositorioLoja {
  AcoesRepositorioLoja._();

  static const int limitePadraoMemoria = 100;

  static Future<List<RegistroAcao>> carregarParaMemoria(
    String lojaId, {
    int? limite = limitePadraoMemoria,
    DatabaseExecutor? executor,
  }) async {
    return carregarPaginado(
      lojaId: lojaId,
      limite: limite,
      offset: 0,
      executor: executor,
    );
  }

  static Future<List<RegistroAcao>> carregarPaginado({
    required String lojaId,
    int? limite = 100,
    int offset = 0,
    DateTime? dataInicio,
    DateTime? dataFim,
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
      'acoes_loja',
      where: whereClauses.join(' AND '),
      whereArgs: whereArgs,
      orderBy: 'data_hora DESC',
      limit: usarLimite ? limite : null,
      offset: usarLimite ? offset : null,
    );

    return rows
        .map((r) => RegistroAcao.fromJson(jsonDecode(r['dados_json'] as String)))
        .toList();
  }

  static Future<void> salvarLote(
    DatabaseExecutor txn,
    String lojaId,
    List<RegistroAcao> acoes,
  ) async {
    if (acoes.isEmpty) return;
    final batch = txn.batch();
    for (final acao in acoes) {
      batch.insert(
        'acoes_loja',
        {
          'id': acao.id,
          'loja_id': lojaId,
          'data_hora': acao.dataHora.toIso8601String(),
          'dados_json': jsonEncode(acao.toJson()),
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  static Future<void> excluirTodasDaLoja(
    String lojaId, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    await db.delete(
      'acoes_loja',
      where: 'loja_id = ?',
      whereArgs: [lojaId],
    );
  }
}
