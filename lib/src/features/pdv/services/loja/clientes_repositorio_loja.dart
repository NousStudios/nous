import 'dart:convert';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';

/// Repositório SQLite para clientes cadastrados ([Cliente]) da loja,
/// retirando o cadastro de clientes do JSON principal em `lojas.dados_json`.
class ClientesRepositorioLoja {
  ClientesRepositorioLoja._();

  static Future<List<Cliente>> carregarParaMemoria(
    String lojaId, {
    int? limite,
    bool incluirExcluidos = false,
    DatabaseExecutor? executor,
  }) {
    return carregarPaginado(
      lojaId: lojaId,
      limite: limite,
      offset: 0,
      incluirExcluidos: incluirExcluidos,
      executor: executor,
    );
  }

  static Future<List<Cliente>> carregarPaginado({
    required String lojaId,
    int? limite,
    int offset = 0,
    bool incluirExcluidos = false,
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    final usarLimite = limite != null && limite > 0;
    final rows = await db.query(
      'clientes_loja',
      where: 'loja_id = ?',
      whereArgs: [lojaId],
      orderBy: 'LOWER(nome) ASC',
      limit: usarLimite ? limite : null,
      offset: usarLimite ? offset : null,
    );

    final lista = rows
        .map((r) => Cliente.fromJson(jsonDecode(r['dados_json'] as String)))
        .toList();
    if (incluirExcluidos) return lista;
    return lista.where((c) => !c.excluido).toList();
  }

  static Future<void> salvarLote(
    DatabaseExecutor txn,
    String lojaId,
    List<Cliente> clientes,
  ) async {
    if (clientes.isEmpty) return;
    final batch = txn.batch();
    for (final cliente in clientes) {
      if (cliente.id.isEmpty) continue;
      batch.insert(
        'clientes_loja',
        {
          'id': cliente.id,
          'loja_id': lojaId,
          'nome': cliente.nome,
          'cnpj': cliente.cnpj,
          'dados_json': jsonEncode(cliente.toJson()),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  static Future<Map<String, Cliente>> buscarPorIds(
    String lojaId,
    Iterable<String> ids, {
    DatabaseExecutor? executor,
  }) async {
    final listaIds = ids.where((id) => id.isNotEmpty).toSet().toList();
    if (listaIds.isEmpty) return const {};
    final db = executor ?? await BancoDadosService.db;
    final mapa = <String, Cliente>{};

    const tamanhoLote = 400;
    for (var i = 0; i < listaIds.length; i += tamanhoLote) {
      final fim =
          i + tamanhoLote > listaIds.length ? listaIds.length : i + tamanhoLote;
      final lote = listaIds.sublist(i, fim);
      final placeholders = List.filled(lote.length, '?').join(',');
      final rows = await db.query(
        'clientes_loja',
        where: 'loja_id = ? AND id IN ($placeholders)',
        whereArgs: [lojaId, ...lote],
      );
      for (final r in rows) {
        try {
          final c = Cliente.fromJson(jsonDecode(r['dados_json'] as String));
          mapa[c.id] = c;
        } catch (_) {}
      }
    }
    return mapa;
  }

  static Future<void> excluirPorId(
    String lojaId,
    String clienteId, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    await db.delete(
      'clientes_loja',
      where: 'loja_id = ? AND id = ?',
      whereArgs: [lojaId, clienteId],
    );
  }

  static Future<void> excluirTodosDaLoja(
    String lojaId, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await BancoDadosService.db;
    await db.delete(
      'clientes_loja',
      where: 'loja_id = ?',
      whereArgs: [lojaId],
    );
  }
}
