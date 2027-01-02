import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';

/// Helper para operações SQLite de tombstones (`conversas_excluidas`) e estado de conversas.
class ChatSqliteTombstonesHelper {
  ChatSqliteTombstonesHelper._();

  static Future<List<String>> obterIdsConversasExcluidas(Database db) async {
    try {
      final rows = await db.query('conversas_excluidas');
      final idsExcluidos = <String>[];
      for (final r in rows) {
        final id = r['id'] as String? ?? '';
        final excluidaEmStr = r['excluida_em'] as String?;
        if (id.isEmpty) continue;
        final excluidaEm =
            excluidaEmStr != null ? DateTime.tryParse(excluidaEmStr) : null;
        if (excluidaEm != null) {
          final msgs = await db.query(
            'mensagens_chat',
            columns: ['data_hora'],
            where: 'conversa_id = ? AND (excluido = 0 OR excluido IS NULL)',
            whereArgs: [id],
            orderBy: 'data_hora DESC',
            limit: 1,
          );
          if (msgs.isNotEmpty) {
            final ultDt =
                DateTime.tryParse(msgs.first['data_hora'] as String? ?? '');
            if (ultDt != null && ultDt.isAfter(excluidaEm)) {
              await db.delete(
                'conversas_excluidas',
                where: 'id = ?',
                whereArgs: [id],
              );
              continue;
            }
          }
        }
        idsExcluidos.add(id);
      }
      return idsExcluidos;
    } catch (_) {
      return [];
    }
  }

  static Future<DateTime?> obterDataExclusaoConversa(
    Database db,
    String conversaId,
  ) async {
    try {
      final rows = await db.query(
        'conversas_excluidas',
        columns: ['excluida_em'],
        where: 'id = ?',
        whereArgs: [conversaId],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      final raw = rows.first['excluida_em'] as String?;
      return raw != null ? DateTime.tryParse(raw) : DateTime.fromMillisecondsSinceEpoch(0);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> isConversaExcluida(
    Database db,
    String conversaId,
  ) async {
    try {
      final rows = await db.query(
        'conversas_excluidas',
        where: 'id = ?',
        whereArgs: [conversaId],
        limit: 1,
      );
      return rows.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<void> desmarcarConversaExcluida(
    Database db,
    String conversaId,
  ) async {
    try {
      await db.delete(
        'conversas_excluidas',
        where: 'id = ?',
        whereArgs: [conversaId],
      );
    } catch (_) {}
  }

  static Future<void> excluirConversaLocal(
    Database db,
    String conversaId,
  ) async {
    await excluirConversasLocalEmLote(db, [conversaId]);
  }

  static Future<void> excluirConversasLocalEmLote(
    Database db,
    List<String> conversaIds,
  ) async {
    final idsLimpos =
        conversaIds.map((id) => id.trim()).where((id) => id.isNotEmpty).toSet();
    if (idsLimpos.isEmpty) return;
    final agoraIso = RelogioRedeService.agora().toIso8601String();
    await db.transaction((txn) async {
      for (final conversaId in idsLimpos) {
        await txn.insert(
          'conversas_excluidas',
          {
            'id': conversaId,
            'excluida_em': agoraIso,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await txn.delete(
          'mensagens_chat',
          where: 'conversa_id = ?',
          whereArgs: [conversaId],
        );
        await txn.delete(
          'conversas_chat',
          where: 'id = ?',
          whereArgs: [conversaId],
        );
      }
    });
  }

  static Future<bool> alternarSilenciarConversa(
    Database db,
    String conversaId,
  ) async {
    try {
      final rows = await db.query(
        'conversas_chat',
        columns: ['silenciada'],
        where: 'id = ?',
        whereArgs: [conversaId],
        limit: 1,
      );
      if (rows.isEmpty) return false;
      final atual = (rows.first['silenciada'] as int? ?? 0) == 1;
      final novoValor = atual ? 0 : 1;
      await db.update(
        'conversas_chat',
        {'silenciada': novoValor},
        where: 'id = ?',
        whereArgs: [conversaId],
      );
      return novoValor == 1;
    } catch (_) {
      return false;
    }
  }
}
