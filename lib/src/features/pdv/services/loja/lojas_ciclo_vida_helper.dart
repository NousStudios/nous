import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/features/pdv/services/loja/gastos_diarios_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/movimentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pagamentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/turnos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/outbox_pdv_service.dart';

/// Helper responsável pelo ciclo de vida destrutivo, expurgo e fila serializada
/// de mutações por loja no SQLite.
class LojasCicloVidaHelper {
  LojasCicloVidaHelper._();

  static final Map<String, Future<void>> filasSalvamentoPorLoja = {};

  static Future<void> enfileirarPorLoja(
    String lojaId,
    Future<void> Function() tarefa,
  ) {
    final anterior = filasSalvamentoPorLoja[lojaId] ?? Future<void>.value();
    final atual = anterior.catchError((_) {}).then((_) => tarefa());
    filasSalvamentoPorLoja[lojaId] = atual;
    return atual.whenComplete(() {
      if (identical(filasSalvamentoPorLoja[lojaId], atual)) {
        filasSalvamentoPorLoja.remove(lojaId);
      }
    });
  }

  static Future<void> deletarDependenciasLoja(
    DatabaseExecutor executor,
    String lojaId,
  ) async {
    await executor.delete('pedidos', where: 'loja_id = ?', whereArgs: [lojaId]);
    await executor.delete(
      'movimentos_estoque',
      where: 'loja_id = ?',
      whereArgs: [lojaId],
    );
    await executor.delete(
      'pagamentos_funcionarios',
      where: 'loja_id = ?',
      whereArgs: [lojaId],
    );
    await executor.delete(
      'turnos_caixa',
      where: 'loja_id = ?',
      whereArgs: [lojaId],
    );
    await executor.delete(
      'acoes_loja',
      where: 'loja_id = ?',
      whereArgs: [lojaId],
    );
    await executor.delete(
      'gastos_diarios_loja',
      where: 'loja_id = ?',
      whereArgs: [lojaId],
    );
    await executor.delete(
      'clientes_loja',
      where: 'loja_id = ?',
      whereArgs: [lojaId],
    );
    await executor.delete(
      'registros_ponto_loja',
      where: 'loja_id = ?',
      whereArgs: [lojaId],
    );
  }

  /// Remove quaisquer lojas artificiais ou resquícios de host pessoal criados acidentalmente.
  static Future<void> expurgarLojasHostFalsas() async {
    try {
      final db = await BancoDadosService.db;
      final lojasFalsas = await db.query(
        'lojas',
        where:
            "id LIKE 'host_%' OR dados_json LIKE '%host_pessoal%' OR nome LIKE 'Host:%'",
      );
      for (final row in lojasFalsas) {
        final id = row['id'] as String;
        await deletarDependenciasLoja(db, id);
        await db.delete('lojas', where: 'id = ?', whereArgs: [id]);
        await db.delete('referencias_loja', where: 'loja_id = ?', whereArgs: [id]);
      }
      await db.delete('referencias_loja', where: "loja_id LIKE 'host_%'");
    } catch (e) {
      debugPrint('[LojasService] Erro ao expurgar lojas host falsas: $e');
    }
  }

  /// Remove fisicamente uma loja e todas as suas coleções/referências/convites do SQLite local.
  static Future<void> excluirLojaFisicamenteDoBanco(String lojaId) async {
    await enfileirarPorLoja(lojaId, () async {
      final db = await BancoDadosService.db;
      await db.transaction((txn) async {
        await deletarDependenciasLoja(txn, lojaId);
        await txn.delete('lojas', where: 'id = ?', whereArgs: [lojaId]);
        await txn.delete(
          'referencias_loja',
          where: 'loja_id = ?',
          whereArgs: [lojaId],
        );
        await txn.delete(
          'outbox_eventos',
          where: 'loja_id = ?',
          whereArgs: [lojaId],
        );
        final convitesRows = await txn.query('convites');
        for (final row in convitesRows) {
          final raw = row['dados_json'] as String? ?? '';
          if (raw.contains(lojaId)) {
            try {
              final mapa = jsonDecode(raw) as Map<String, dynamic>;
              if (mapa['lojaId'] == lojaId) {
                await txn.delete(
                  'convites',
                  where: 'id = ?',
                  whereArgs: [row['id']],
                );
              }
            } catch (_) {}
          }
        }
      });
      await OutboxPdvService.limparPorLoja(lojaId);
    });
  }

  /// Remove fisicamente pedidos, movimentos de estoque, pagamentos e turnos
  /// de uma loja específica durante o reset de transações financeiras.
  static Future<void> limparTransacoesBancoLoja(String lojaId) async {
    final db = await BancoDadosService.db;
    await db.transaction((txn) async {
      await PedidosRepositorioLoja.excluirTodosDaLoja(lojaId, executor: txn);
      await MovimentosRepositorioLoja.excluirTodosDaLoja(lojaId, executor: txn);
      await PagamentosRepositorioLoja.excluirTodosDaLoja(lojaId, executor: txn);
      await TurnosRepositorioLoja.excluirTodosDaLoja(lojaId, executor: txn);
      await GastosDiariosRepositorioLoja.excluirTodosDaLoja(lojaId, executor: txn);
    });
  }
}
