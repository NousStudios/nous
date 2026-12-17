import 'dart:convert';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/pdv/models/registro_ponto_membro.dart';

/// Repositório SQLite para registros de ponto ([RegistroPontoMembro]) da loja,
/// retirando o histórico crescente de ponto do JSON principal em `lojas.dados_json`.
class RegistrosPontoRepositorioLoja {
  RegistrosPontoRepositorioLoja._();

  static const int limitePadraoMemoria = 150;

  static Future<List<RegistroPontoMembro>> carregarParaMemoria(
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

    // Garante que qualquer registro de ponto ainda em aberto (sem dataHoraSaida)
    // permaneça carregado na memória mesmo que ultrapasse a janela recente.
    final db = executor ?? await BancoDadosService.db;
    final abertosRows = await db.query(
      'registros_ponto_loja',
      where: 'loja_id = ? AND dados_json NOT LIKE ?',
      whereArgs: [lojaId, '%"dataHoraSaida":%'],
      orderBy: 'data_hora_entrada DESC',
    );
    if (abertosRows.isEmpty) return recentes;

    final mapa = <String, RegistroPontoMembro>{
      for (final r in recentes) r.id: r,
    };
    for (final row in abertosRows) {
      final reg = RegistroPontoMembro.fromJson(
        jsonDecode(row['dados_json'] as String),
      );
      if (!reg.excluido && reg.estaEmAberto) {
        mapa.putIfAbsent(reg.id, () => reg);
      }
    }
    return mapa.values.toList()
      ..sort((a, b) => b.dataHoraEntrada.compareTo(a.dataHoraEntrada));
  }

  static Future<List<RegistroPontoMembro>> carregarPaginado({
    required String lojaId,
    int? limite = 150,
    int offset = 0,
    String? cpf,
    DateTime? dataInicio,
    DateTime? dataFim,
    bool incluirExcluidos = false,
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    final whereClauses = <String>['loja_id = ?'];
    final whereArgs = <dynamic>[lojaId];

    if (cpf != null && cpf.isNotEmpty) {
      whereClauses.add('cpf = ?');
      whereArgs.add(cpf);
    }
    if (dataInicio != null) {
      whereClauses.add('data_hora_entrada >= ?');
      whereArgs.add(dataInicio.toIso8601String());
    }
    if (dataFim != null) {
      whereClauses.add('data_hora_entrada <= ?');
      whereArgs.add(dataFim.toIso8601String());
    }

    final usarLimite = limite != null && limite > 0;
    final rows = await db.query(
      'registros_ponto_loja',
      where: whereClauses.join(' AND '),
      whereArgs: whereArgs,
      orderBy: 'data_hora_entrada DESC',
      limit: usarLimite ? limite : null,
      offset: usarLimite ? offset : null,
    );

    final lista = rows
        .map((r) =>
            RegistroPontoMembro.fromJson(jsonDecode(r['dados_json'] as String)))
        .toList();
    if (incluirExcluidos) return lista;
    return lista.where((r) => !r.excluido).toList();
  }

  static Future<void> salvarLote(
    DatabaseExecutor txn,
    String lojaId,
    List<RegistroPontoMembro> registros,
  ) async {
    if (registros.isEmpty) return;
    final batch = txn.batch();
    for (final reg in registros) {
      if (reg.id.isEmpty) continue;
      batch.insert(
        'registros_ponto_loja',
        {
          'id': reg.id,
          'loja_id': lojaId,
          'cpf': reg.cpf,
          'data_hora_entrada': reg.dataHoraEntrada.toIso8601String(),
          'dados_json': jsonEncode(reg.toJson()),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  static Future<Map<String, RegistroPontoMembro>> buscarPorIds(
    String lojaId,
    Iterable<String> ids, {
    DatabaseExecutor? executor,
  }) async {
    final listaIds = ids.where((id) => id.isNotEmpty).toSet().toList();
    if (listaIds.isEmpty) return const {};
    final db = executor ?? await BancoDadosService.db;
    final mapa = <String, RegistroPontoMembro>{};

    const tamanhoLote = 400;
    for (var i = 0; i < listaIds.length; i += tamanhoLote) {
      final fim =
          i + tamanhoLote > listaIds.length ? listaIds.length : i + tamanhoLote;
      final lote = listaIds.sublist(i, fim);
      final placeholders = List.filled(lote.length, '?').join(',');
      final rows = await db.query(
        'registros_ponto_loja',
        where: 'loja_id = ? AND id IN ($placeholders)',
        whereArgs: [lojaId, ...lote],
      );
      for (final r in rows) {
        try {
          final reg = RegistroPontoMembro.fromJson(
            jsonDecode(r['dados_json'] as String),
          );
          mapa[reg.id] = reg;
        } catch (_) {}
      }
    }
    return mapa;
  }

  static Future<void> excluirPorId(
    String lojaId,
    String registroId, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    await db.delete(
      'registros_ponto_loja',
      where: 'loja_id = ? AND id = ?',
      whereArgs: [lojaId, registroId],
    );
  }

  static Future<void> excluirTodosDaLoja(
    String lojaId, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    await db.delete(
      'registros_ponto_loja',
      where: 'loja_id = ?',
      whereArgs: [lojaId],
    );
  }
}
