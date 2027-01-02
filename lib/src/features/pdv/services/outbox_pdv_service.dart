import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nous/src/core/services/banco_dados_service.dart';
import 'package:nous/src/core/services/log_diagnostico_service.dart';

/// Exceção lançada quando o servidor rejeita definitivamente um evento da Outbox
/// (ex.: HTTP 400/403/422), evitando que um *poison pill* trave a fila para sempre.
class OutboxErroDefinitivoException implements Exception {
  final int statusCode;
  final String mensagem;

  const OutboxErroDefinitivoException(this.statusCode, this.mensagem);

  @override
  String toString() => 'HTTP $statusCode: $mensagem';
}

/// Fila Outbox persistida em SQLite para garantir entrega confiável de eventos
/// do PDV (`pedido`, `movimento_estoque`, `mesa`, `loja`) criados offline ou
/// quando o envio ao servidor balcão falha.
class OutboxPdvService {
  OutboxPdvService._();

  static bool _tabelaCriada = false;
  static bool _drenando = false;

  static Future<void> _garantirTabela(DatabaseExecutor executor) async {
    if (_tabelaCriada) return;
    await executor.execute('''
      CREATE TABLE IF NOT EXISTS outbox_eventos (
        id TEXT PRIMARY KEY,
        entidade_tipo TEXT NOT NULL,
        entidade_id TEXT NOT NULL,
        loja_id TEXT NOT NULL,
        tipo_evento TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        criado_em TEXT NOT NULL,
        tentativas INTEGER NOT NULL DEFAULT 0,
        ultimo_erro TEXT,
        cpf_origem TEXT NOT NULL DEFAULT ''
      );
    ''');
    try {
      await executor.execute(
        "ALTER TABLE outbox_eventos ADD COLUMN cpf_origem TEXT NOT NULL DEFAULT '';",
      );
    } catch (_) {}
    await executor.execute(
      'CREATE INDEX IF NOT EXISTS idx_outbox_eventos_loja_criado '
      'ON outbox_eventos (loja_id, criado_em);',
    );
    await executor.execute(
      'CREATE INDEX IF NOT EXISTS idx_outbox_eventos_cpf_criado '
      'ON outbox_eventos (cpf_origem, criado_em);',
    );
    _tabelaCriada = true;
  }

  static Future<Database> _obterDb() async {
    final db = await BancoDadosService.db;
    await _garantirTabela(db);
    return db;
  }

  /// Enfileira um evento do PDV na tabela `outbox_eventos` para envio posterior.
  static Future<void> enfileirarEvento({
    required String id,
    required String entidadeTipo,
    required String entidadeId,
    required String lojaId,
    required String tipoEvento,
    required Map<String, dynamic> payload,
    String cpfOrigem = '',
    DatabaseExecutor? executor,
  }) async {
    if (id.isEmpty || entidadeTipo.isEmpty || tipoEvento.isEmpty) return;
    try {
      final db = executor ?? await _obterDb();
      if (executor != null) {
        await _garantirTabela(executor);
      }
      final cpfLimpo = cpfOrigem.replaceAll(RegExp(r'\D'), '');
      await db.insert(
        'outbox_eventos',
        {
          'id': id,
          'entidade_tipo': entidadeTipo,
          'entidade_id': entidadeId,
          'loja_id': lojaId,
          'tipo_evento': tipoEvento,
          'payload_json': jsonEncode(payload),
          'criado_em': DateTime.now().toIso8601String(),
          'tentativas': 0,
          'ultimo_erro': null,
          'cpf_origem': cpfLimpo.length == 11 ? cpfLimpo : '',
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('[OutboxPdvService] Erro ao enfileirar evento ($id): $e');
    }
  }

  /// Lista eventos pendentes ordenados do mais antigo para o mais recente.
  static Future<List<Map<String, dynamic>>> listarPendentes({
    String? lojaId,
    String? cpfOrigem,
    int limite = 100,
    int maxTentativas = 100,
  }) async {
    try {
      final db = await _obterDb();
      final temLoja = lojaId != null && lojaId.trim().isNotEmpty;
      final cpfLimpo = (cpfOrigem ?? '').replaceAll(RegExp(r'\D'), '');
      final clausulas = <String>['tentativas < ?'];
      final args = <Object?>[maxTentativas];
      if (temLoja) {
        clausulas.add('loja_id = ?');
        args.add(lojaId.trim());
      }
      if (cpfLimpo.length == 11) {
        clausulas.add('cpf_origem = ?');
        args.add(cpfLimpo);
      }
      final rows = await db.query(
        'outbox_eventos',
        where: clausulas.join(' AND '),
        whereArgs: args,
        orderBy: 'criado_em ASC',
        limit: limite,
      );
      return rows.map((row) {
        final item = Map<String, dynamic>.from(row);
        final raw = row['payload_json']?.toString() ?? '';
        try {
          item['payload'] = raw.isNotEmpty
              ? Map<String, dynamic>.from(jsonDecode(raw) as Map)
              : <String, dynamic>{};
        } catch (_) {
          item['payload'] = <String, dynamic>{};
        }
        return item;
      }).toList();
    } catch (e) {
      debugPrint('[OutboxPdvService] Erro ao listar pendentes: $e');
      return const [];
    }
  }

  /// Conta quantos eventos estão pendentes no Outbox (opcionalmente filtrado por loja).
  static Future<int> contarPendentes({String? lojaId}) async {
    try {
      final db = await _obterDb();
      final temLoja = lojaId != null && lojaId.trim().isNotEmpty;
      final res = await db.rawQuery(
        temLoja
            ? 'SELECT COUNT(*) AS total FROM outbox_eventos WHERE loja_id = ?'
            : 'SELECT COUNT(*) AS total FROM outbox_eventos',
        temLoja ? [lojaId.trim()] : null,
      );
      return (res.firstOrNull?['total'] as num?)?.toInt() ?? 0;
    } catch (e) {
      debugPrint('[OutboxPdvService] Erro ao contar pendentes: $e');
      return 0;
    }
  }

  /// Remove o evento da fila após entrega confirmada pelo servidor.
  static Future<void> marcarEntregue(String id) async {
    if (id.isEmpty) return;
    try {
      final db = await _obterDb();
      await db.delete(
        'outbox_eventos',
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (e) {
      debugPrint('[OutboxPdvService] Erro ao marcar entregue ($id): $e');
    }
  }

  /// Incrementa a contagem de tentativas e registra o último erro de despacho.
  static Future<void> registrarFalha(String id, String erro) async {
    if (id.isEmpty) return;
    try {
      final db = await _obterDb();
      await db.rawUpdate(
        'UPDATE outbox_eventos SET tentativas = tentativas + 1, ultimo_erro = ? WHERE id = ?',
        [erro, id],
      );
    } catch (e) {
      debugPrint('[OutboxPdvService] Erro ao registrar falha ($id): $e');
    }
  }

  /// Coloca um evento definitivamente rejeitado em quarentena para não travar
  /// o restante da fila em loops infinitos (*poison pill*).
  static Future<void> quarentenarEvento(String id, String motivo) async {
    if (id.isEmpty) return;
    try {
      final db = await _obterDb();
      await db.rawUpdate(
        'UPDATE outbox_eventos SET tentativas = 9999, ultimo_erro = ? WHERE id = ?',
        ['QUARENTENA: $motivo', id],
      );
      await LogDiagnosticoService.registrar(
        'OutboxPdvService',
        'Evento $id colocado em quarentena: $motivo',
      );
    } catch (e) {
      debugPrint('[OutboxPdvService] Erro ao quarentenar evento ($id): $e');
    }
  }

  /// Drena os eventos pendentes da fila utilizando o [despachante] informado.
  static Future<({int entregues, int falhas})> drenarPendentes({
    required Future<bool> Function(Map<String, dynamic> evento) despachante,
    String? lojaId,
    String? cpfOrigem,
    bool Function()? sessaoAindaValida,
    int maxTentativas = 100,
  }) async {
    if (_drenando) return (entregues: 0, falhas: 0);
    _drenando = true;
    int entregues = 0;
    int falhas = 0;
    try {
      for (int rodada = 0; rodada < 20; rodada++) {
        if (sessaoAindaValida != null && !sessaoAindaValida()) break;
        final pendentes = await listarPendentes(
          lojaId: lojaId,
          cpfOrigem: cpfOrigem,
          maxTentativas: maxTentativas,
        );
        if (pendentes.isEmpty) break;
        int entreguesNaRodada = 0;
        for (final evento in pendentes) {
          if (sessaoAindaValida != null && !sessaoAindaValida()) break;
          final id = evento['id']?.toString() ?? '';
          if (id.isEmpty) continue;
          final tentativas = (evento['tentativas'] as num?)?.toInt() ?? 0;
          if (tentativas >= maxTentativas) continue;

          try {
            final ok = await despachante(evento);
            if (ok) {
              await marcarEntregue(id);
              entregues++;
              entreguesNaRodada++;
            } else {
              await registrarFalha(id, 'Falha no despacho ao servidor');
              falhas++;
            }
          } on OutboxErroDefinitivoException catch (e) {
            await quarentenarEvento(id, e.toString());
            falhas++;
          } catch (e) {
            await registrarFalha(id, e.toString());
            falhas++;
          }
        }
        if (entreguesNaRodada == 0 || pendentes.length < 100) {
          break;
        }
      }
    } catch (e) {
      debugPrint('[OutboxPdvService] Erro ao drenar pendentes: $e');
    } finally {
      _drenando = false;
    }
    return (entregues: entregues, falhas: falhas);
  }

  /// Reativa eventos financeiros/operacionais que esgotaram tentativas em período
  /// offline prolongado, permitindo nova tentativa segura após reconexão da rede.
  static Future<int> reativarEsgotados({
    String? lojaId,
    int maxTentativas = 100,
  }) async {
    try {
      final db = await _obterDb();
      final temLoja = lojaId != null && lojaId.trim().isNotEmpty;
      return await db.update(
        'outbox_eventos',
        {'tentativas': 0},
        where: temLoja
            ? "loja_id = ? AND tentativas >= ? AND (ultimo_erro IS NULL OR (ultimo_erro NOT LIKE 'QUARENTENA:%' AND ultimo_erro NOT LIKE '%401%' AND ultimo_erro NOT LIKE '%404%'))"
            : "tentativas >= ? AND (ultimo_erro IS NULL OR (ultimo_erro NOT LIKE 'QUARENTENA:%' AND ultimo_erro NOT LIKE '%401%' AND ultimo_erro NOT LIKE '%404%'))",
        whereArgs: temLoja ? [lojaId.trim(), maxTentativas] : [maxTentativas],
      );
    } catch (e) {
      debugPrint('[OutboxPdvService] Erro ao reativar eventos esgotados: $e');
      return 0;
    }
  }

  /// Remove todos os eventos pendentes associados a uma loja específica.
  static Future<void> limparPorLoja(String lojaId) async {
    if (lojaId.trim().isEmpty) return;
    try {
      final db = await _obterDb();
      await db.delete(
        'outbox_eventos',
        where: 'loja_id = ?',
        whereArgs: [lojaId.trim()],
      );
    } catch (e) {
      debugPrint('[OutboxPdvService] Erro ao limpar outbox da loja $lojaId: $e');
    }
  }
}
